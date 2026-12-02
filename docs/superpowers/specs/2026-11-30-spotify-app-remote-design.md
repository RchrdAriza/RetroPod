# Design Document: Spotify App Remote Integration for RetroPod

Date: 2026-12-01
Author: RetroPod Contributors
Status: Implemented

## 1. Intent and Why

RetroPod emulates the tactile and nostalgic experience of the Apple iPod Classic, featuring the iconic Click Wheel interface. Currently, RetroPod plays local audio files stored on the device.

The goal of this feature is to add bi-directional Spotify connectivity using the Spotify App Remote architecture. By connecting RetroPod directly to the Spotify application installed on the user device, users can control their music through the iPod interface while:
- Retaining full playback synchronization with official Spotify user history, algorithms, and annual Spotify Wrapped metrics.
- Functioning smoothly even when listening to downloaded tracks offline (e.g. airplane mode, commuting without signal), which cloud-only APIs cannot support.
- Experiencing authentic iPod physical wheel feedback (play, pause, next, previous, scrub, volume) on active Spotify music.

---

## 2. Goals, Non-Goals, and Anti-Goals

### 2.1 Goals
- Integrate Spotify App Remote communication via the `spotify_sdk` Flutter plugin.
- Create a dedicated `SpotifyService` and Riverpod providers to manage connection lifecycle, track state, and player controls.
- Provide a dedicated Spotify section on RetroPod's main menu with:
  - "Now Playing": direct view of currently streaming or offline-downloaded Spotify track.
  - "Playlists": browse user playlists and Liked Songs with local offline cache and `[Offline]` marks.
  - "Connect to Spotify / Disconnect": explicit connection status toggle.
- Map Click Wheel inputs dynamically preserving iPod authenticity:
  - Bottom Button: Play / Pause toggle (routes to Spotify when Spotify is active).
  - Next Button: Skip to next track.
  - Previous Button: Skip to previous track / restart track.
  - Touch / SeekBar tap: Seek directly within the active Spotify track.
- Render Spotify album art, track title, artist name, duration, and elapsed time accurately on the RetroPod iPod Classic LCD screen.
- Synchronize audio playback preemption: starting Spotify pauses local audio, and starting local audio pauses Spotify.
- Route the top-level "Now Playing" main menu item dynamically to Spotify Now Playing whenever Spotify is actively streaming or paused with active queue.
- Provide clear, graceful fallbacks for desktop and web environments where the mobile Spotify App Remote is not present.

### 2.2 Non-Goals
- Extracting or downloading DRM-protected Spotify audio streams directly to disk as raw MP3/FLAC files.
- Re-implementing Spotify account registration, subscription upgrades, or payment flows inside RetroPod.
- Replacing the core local audio player engine (`just_audio`) for users who do not use Spotify.
- Browsing full remote cloud libraries or search when offline (Spotify App Remote is strictly an inter-process playback controller for active playback queues).

### 2.3 Anti-Goals
- Disrupting or regressing existing local playback, playlist management, or device audio scanning.
- Crashing or freezing when Spotify is not installed, not running, or when permissions are missing.
- Violating repository conventions: no emojis in code, comments, documentation, or commit messages; adhere strictly to `analysis_options.yaml` (<= 80 columns, explicit return types, absolute package imports).

---

## 3. Approaches Considered and Decision

### Approach A: Spotify Web API (Cloud REST + Spotify Connect)
- Description: Direct HTTP communication with `api.spotify.com/v1/me/player`.
- Tradeoffs: Cross-platform by default, but completely fails when playing downloaded offline tracks or in airplane mode. Also incurs network latency and requires ongoing internet connectivity.

### Approach B: Spotify App Remote SDK (Local Device Inter-Process Communication) [Selected]
- Description: Native IPC connection via `spotify_sdk` to the Spotify application running on the same mobile device.
- Tradeoffs: Directly fulfills the critical requirement of controlling downloaded offline tracks and counting towards Spotify Wrapped without extra latency. Requires platform awareness to prevent desktop crashes, which is cleanly managed through platform checks.

### Decision
Approach B is chosen because it directly addresses the user's primary requirement: uninterrupted playback control of both streamed and downloaded offline music with full Spotify Wrapped stats persistence.

---

## 4. Architectural Anatomy: The Dual-Spindle Mechanical Clutch

To illustrate how RetroPod coordinates two independent audio sources (Local Device Audio vs. Spotify App Remote) without cross-contamination, we apply the Anatomy mechanical metaphor.

### 4.1 Real-World Metaphor: The Dual-Spindle Clutch Coupler
Think of RetroPod as a precision dual-spindle lathe or antique gramophone mechanism. The operator turns a single cast-iron Handwheel (the Click Wheel). Below the handwheel sits a Selector Clutch Fork. When engaged in the "Local" position, the clutch meshes with the internal brass gear train (`just_audio` local player). When shifted to the "Spotify Remote" position, the internal gears disengage, and the drive dog couples directly to the external Drive Shaft (Spotify IPC). The Telemetry Dial Gauge simultaneously reads the rotational speed and spindle position of whichever shaft is actively engaged.

```
+-----------------------------------------------------------------------------+
| Fig 1: Dual-Spindle Mechanical Clutch Architecture                          |
| Live Readout: [Clutch: Spotify IPC] [RPM: Active] [Telemetry: Synced]       |
+-----------------------------------------------------------------------------+
|                                                                             |
|            [ Click Wheel Input Unit ]  (Handwheel & Center Button)          |
|                         |                                                   |
|                         v                                                   |
|             [ Selector Clutch Fork ] (Playback Mode Switcher)               |
|                   /          \                                              |
|                  /            \                                             |
|        (Local Gear)          (Remote Coupling)                              |
|              v                       v                                      |
|    [ Internal Spindle ]      [ External Shaft ]                             |
|      (just_audio)             (Spotify App Remote)                          |
|              |                       |                                      |
|              +-----------+-----------+                                      |
|                          |                                                  |
|                          v                                                  |
|              [ Telemetry Dial Gauge ] (Now Playing Details)                 |
|                          |                                                  |
|                          v                                                  |
|               [ RetroPod LCD Screen ] (Mono/Color iPod Display)             |
|                                                                             |
+-----------------------------------------------------------------------------+
```

### 4.2 Mechanical Parts List
1. **Handwheel Input Shaft**: Captures rotary impulses and tactile push events from the Click Wheel widget (`ClickWheelWidget`).
2. **Selector Clutch Fork (`PlaybackSourceNotifier`)**: Determines whether inputs are directed to local audio or the Spotify bridge.
3. **Internal Spindle (`AudioPlayerService`)**: The existing `just_audio` pipeline for on-device files.
4. **External Drive Shaft (`SpotifyService`)**: Bridges Flutter to the native Spotify App Remote client.
5. **Telemetry Dial Gauge (`SpotifyPlayerStateNotifier`)**: Emits track duration, playback progress, track name, artist, and paused/resumed status.
6. **Optical Drum Indicator (`NowPlayingScreen`)**: Renders album art and track metadata inside the iPod screen frame.
7. **Safety Interlock Pin (`PlatformGuard`)**: Ensures remote coupling is only attempted on supported platforms (Android, iOS), presenting a bypass notice on desktop.

---

## 5. Detailed Component Specifications

### 5.1 Service Layer: `lib/core/services/spotify_service.dart`
- Class `SpotifyService`:
  - `Future<bool> connect({required String clientId, required String redirectUri})`: Initiates connection to Spotify App Remote.
  - `Future<void> disconnect()`: Safely terminates the IPC connection.
  - `Stream<PlayerState> get playerStateStream`: Real-time stream of playback events from Spotify.
  - `Future<void> resume()`: Sends playback resume command.
  - `Future<void> pause()`: Sends playback pause command.
  - `Future<void> skipNext()`: Skips to the next track.
  - `Future<void> skipPrevious()`: Skips to previous track or restarts current.
  - `Future<void> seekTo({required int positionMs})`: Seeks to position.
  - `Future<void> toggleShuffle()`: Toggles shuffle state on Spotify.
  - `Future<void> setRepeatMode(SpotifyRepeatMode repeatMode)`: Sets repeat mode on Spotify.
  - `Future<bool> playFromPlaylist({required String playlistUri, required int trackIndex, required String fallbackTrackUri})`: Starts playlist playback at an exact index or falls back to track URI.
  - `Future<Uint8List?> getImage({required ImageUri imageUri})`: Fetches album artwork thumbnail.

### 5.2 State Management & Library Caching
- `lib/core/providers/spotify_providers.dart`:
  - `spotifyServiceProvider`: Provider for `SpotifyService`.
  - `spotifyConnectionStateProvider`: Notifier tracking connection status (`disconnected`, `connecting`, `connected`, `error`) and clearing cached library state on disconnect.
  - `spotifyPlayerStateProvider`: StreamProvider consuming `playerStateStream`.
  - `spotifyTrackMetadataProvider`: Computes normalized `MusicMetadata` from Spotify's `Track` object.
  - `playbackSourceProvider` (`lib/core/providers/playback_source_provider.dart`): Tracks active source (`local` vs `spotify`) ensuring mutual audio preemption.
- `lib/core/services/spotify_library_service.dart` & `lib/core/providers/spotify_library_providers.dart`:
  - Fetches paginated user playlists, Liked Songs (`/v1/me/tracks`), and playlist tracks (`/v1/playlists/{id}/items` with `/tracks` 404 fallback and original `playlistIndex` tracking).
  - Caches playlists, tracks, and user `[Offline]` playlist markers in `SharedPreferencesWithCache`.

### 5.3 UI Flow and Navigation
1. **Main Menu**: Add "Spotify" entry in `MainMenuScreen`.
2. **Spotify Menu Screen (`SpotifyMenuScreen`)**:
   - Status header: Connected, Connecting, Disconnected, or Error Connecting with error detail.
   - List options:
     - "Now Playing": Pushes to `SpotifyNowPlayingScreen`.
     - "Playlists": Pushes to `SpotifyPlaylistsScreen` and `SpotifyPlaylistTracksScreen`.
     - "Connect to Spotify": Triggers authentication and connection.
     - "Disconnect": Releases remote connection and clears cached Spotify lists.
3. **Now Playing Screen (`SpotifyNowPlayingScreen`)**:
   - Reuses iPod Classic layout: album cover on the left, track title, artist name, album name on the right, interactive `SeekBar` at the bottom calling `SpotifyService.seekTo`.
   - Click Wheel handlers routed via `device_buttons_service_provider.dart` and `CustomScreen`.
4. **Top-Level "Now Playing" Integration**:
   - When Spotify is the active source, clicking "Now Playing" on the main menu opens `SpotifyNowPlayingScreen`.

### 5.4 Configuration and Credentials
- Client ID and Redirect URI:
  - Configured via compile-time `--dart-define=SPOTIFY_CLIENT_ID=...` and `--dart-define=SPOTIFY_REDIRECT_URI=retropod://spotify-callback`.
- Platform checks: On desktop and web environments where Spotify App Remote native SDK is not present, the UI informs the user via a notice dialog instead of invoking native channel calls.

---

## 6. What is Left to the Builder

The builder implementation will:
1. Add `spotify_sdk` to `pubspec.yaml` and configure Android `AndroidManifest.xml` intent-filters.
2. Implement `SpotifyService` with comprehensive null safety and error catching.
3. Wire the Riverpod providers following RetroPod's exact architectural patterns.
4. Construct `SpotifyMenuScreen` and `SpotifyNowPlayingScreen` matching RetroPod's LCD skin system.
5. Create unit tests under `test/unit_tests/services/spotify_service_test.dart` verifying service methods and fallback handling.
6. Verify clean linting with `flutter analyze` and format with `flutter format`.
