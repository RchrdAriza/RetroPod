import java.util.Properties
import java.io.File
import java.io.FileInputStream
import java.io.FileNotFoundException
import java.net.HttpURLConnection
import java.net.URI

plugins {
    id("com.android.application")
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
}

val keystoreProperties = Properties()
try {
    val keystorePropertiesFile = rootProject.file("key.properties")
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
} catch (e: FileNotFoundException) {
    println("Warning: key.properties file not found. Ensure the file is present before building the release version.")
}

android {
    namespace = "com.rchrdariza.retropod"
    compileSdk = 37
    ndkVersion = "28.2.13676358"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.rchrdariza.retropod"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        ndk.abiFilters.addAll(arrayOf("armeabi-v7a", "arm64-v8a", "x86_64"))
    }

    buildFeatures {
        resValues = true
    }

    signingConfigs {
        create("release") {
            keyAlias = keystoreProperties["keyAlias"] as? String
            keyPassword = keystoreProperties["keyPassword"] as? String
            storePassword = keystoreProperties["storePassword"] as? String
            val storeFilePath = keystoreProperties["storeFile"] as? String
            if (storeFilePath != null) {
                storeFile = file(keystoreProperties["storeFile"] as String)
            }
        }
    }

    buildTypes {
        getByName("debug") {
            signingConfig = signingConfigs.getByName("debug")
        }
        getByName("release") {
            // Fallback to debug signing if the release keystore isn't configured
            val storeFilePath = keystoreProperties["storeFile"] as? String
            signingConfig = if (storeFilePath != null) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
        }
    }

    flavorDimensions += "default"
    productFlavors {
        create("production") {
            dimension = "default"
            resValue("string", "app_name", "RetroPod")
            applicationIdSuffix = ""
        }
        create("dev") {
            dimension = "default"
            resValue("string", "app_name", "RetroPod Dev")
            applicationIdSuffix = ".dev"
            versionNameSuffix = "-dev"
        }
        create("spotify") {
            dimension = "default"
            resValue("string", "app_name", "RetroPod")
            applicationIdSuffix = ""
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules-spotify.pro",
            )
        }
    }
}

val spotifyAarVersion = "0.8.0"
val spotifyAarTag = "v0.8.0-appremote_v2.1.0-auth"
val spotifyRepoDir = layout.buildDirectory.dir("spotify-m2").get().asFile
val spotifyArtifactDir = File(
    spotifyRepoDir,
    "com/spotify/android/spotify-app-remote/$spotifyAarVersion",
)
val spotifyAarDestFile = File(
    spotifyArtifactDir,
    "spotify-app-remote-$spotifyAarVersion.aar",
)
val spotifyPomDestFile = File(
    spotifyArtifactDir,
    "spotify-app-remote-$spotifyAarVersion.pom",
)

val downloadSpotifyAppRemoteAar by tasks.registering {
    val aarUrl = "https://github.com/spotify/android-sdk/releases/download/$spotifyAarTag/spotify-app-remote-release-$spotifyAarVersion.aar"
    val targetDir = spotifyArtifactDir
    val targetAar = spotifyAarDestFile
    val targetPom = spotifyPomDestFile
    val version = spotifyAarVersion

    outputs.files(targetAar, targetPom)
    onlyIf { !targetAar.exists() || !targetPom.exists() }

    doLast {
        targetDir.mkdirs()
        var currentUrl = URI.create(aarUrl).toURL()
        var connection = currentUrl.openConnection() as HttpURLConnection
        connection.connectTimeout = 15000
        connection.readTimeout = 30000
        var status = connection.responseCode
        var redirectCount = 0
        while (status == HttpURLConnection.HTTP_MOVED_TEMP ||
            status == HttpURLConnection.HTTP_MOVED_PERM ||
            status == HttpURLConnection.HTTP_SEE_OTHER ||
            status == 307 ||
            status == 308
        ) {
            if (redirectCount > 5) {
                throw GradleException(
                    "Too many redirects while downloading Spotify App Remote SDK",
                )
            }
            val nextUrl = connection.getHeaderField("Location")
            currentUrl = URI.create(nextUrl).toURL()
            connection = currentUrl.openConnection() as HttpURLConnection
            connection.connectTimeout = 15000
            connection.readTimeout = 30000
            status = connection.responseCode
            redirectCount++
        }
        if (status != HttpURLConnection.HTTP_OK) {
            throw GradleException(
                "Failed to download Spotify App Remote SDK (HTTP $status)",
            )
        }
        connection.inputStream.use { input ->
            targetAar.outputStream().use { output ->
                input.copyTo(output)
            }
        }
        targetPom.writeText(
            """
            <?xml version="1.0" encoding="UTF-8"?>
            <project xmlns="http://maven.apache.org/POM/4.0.0">
              <modelVersion>4.0.0</modelVersion>
              <groupId>com.spotify.android</groupId>
              <artifactId>spotify-app-remote</artifactId>
              <version>$version</version>
              <packaging>aar</packaging>
            </project>
            """.trimIndent(),
        )
    }
}

repositories {
    maven {
        url = uri(spotifyRepoDir)
        content {
            includeModule("com.spotify.android", "spotify-app-remote")
        }
    }
}

dependencies {
    add("spotifyImplementation", "com.spotify.android:auth:5.0.0")
    add("spotifyImplementation", "com.spotify.android:spotify-app-remote:$spotifyAarVersion")
    add("spotifyImplementation", "com.google.code.gson:gson:2.14.0")
}

tasks.matching {
    it.name.startsWith("preSpotify")
}.configureEach {
    dependsOn(downloadSpotifyAppRemoteAar)
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
