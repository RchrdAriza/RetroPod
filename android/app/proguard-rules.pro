# Keep Spotify App Remote SDK classes and constructors intact under R8 full mode
-keep class com.spotify.android.appremote.** { *; }
-keep interface com.spotify.android.appremote.** { *; }
-keep class com.spotify.protocol.** { *; }
-keep interface com.spotify.protocol.** { *; }
-keep class com.spotify.sdk.android.** { *; }
-keep class de.minimalme.spotify_sdk.** { *; }
