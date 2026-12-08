# Keep Spotify App Remote SDK classes and constructors intact under R8 full mode
-keep class com.spotify.android.appremote.** { *; }
-keep interface com.spotify.android.appremote.** { *; }
-keep class com.spotify.protocol.client.** { *; }
-keep interface com.spotify.protocol.client.** { *; }
-keep class com.spotify.protocol.types.** { *; }
-keep interface com.spotify.protocol.types.** { *; }
-keep class com.spotify.protocol.error.** { *; }
-keep class com.spotify.sdk.android.** { *; }
-keep class com.rchrdariza.retropod.SpotifyAudioServiceActivity { *; }
-keep class com.rchrdariza.retropod.SpotifyMethodBridge { *; }

-dontwarn com.fasterxml.jackson.**
-dontwarn com.spotify.protocol.mappers.jackson.**
-dontwarn com.spotify.base.annotations.**
-dontwarn javax.annotation.**
