# Spotify App Remote Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Integrate Spotify App Remote connectivity into RetroPod so users can control Spotify playback (streamed and downloaded offline music) using the iPod Click Wheel and screen, maintaining official Spotify listening statistics and Wrapped synchronization.

**Architecture:** A dual-spindle playback architecture where a shared `PlaybackSourceNotifier` coordinates between the internal `just_audio` engine and the external `SpotifyService` (wrapping `spotify_sdk`). Mutual preemption ensures only one source plays at a time. Click Wheel hardware button actions and LCD Now Playing screens route dynamically according to the active source.

**Tech Stack:** Flutter, Dart, Riverpod (`flutter_riverpod`), `spotify_sdk`, `go_router`, `hive_ce`.

**Spec:** `docs/superpowers/specs/2026-11-30-spotify-app-remote-design.md`

## Global Constraints

- Respect `analysis_options.yaml`: declare return types, prefer `const`, absolute package imports (`package:retropod/...`), stay <= 80 columns.
- Strictly no emojis anywhere (code, comments, documentation, commit messages, or chat).
- Use `snake_case.dart` filenames, `UpperCamelCase` for classes, and suffix Riverpod notifiers with `Notifier` or `Controller`.
- All tests mirror production layout under `test/unit_tests/` or `test/widget_tests/`.
- Platform guard: graceful degradation on desktop (Windows, Linux, macOS) and web where mobile IPC is not supported.

## Review Focus

- Disconnected Spotify state: clicking play/pause or next on Click Wheel when Spotify is disconnected must not throw uncaught exceptions.
- Missing Spotify application: attempting connection when Spotify is not installed on the device must emit an informative error state instead of hanging.
- Dual-playback conflict: resuming Spotify while local audio is playing must immediately pause `just_audio`.
- Album art retrieval failure: when Spotify returns null image URI or image download fails, the LCD screen must display the default iPod music placeholder art.
- Offline playback with downloaded songs: player state streams and track progression must update smoothly without active internet connectivity.

---

### Task 1: Add Spotify SDK Dependency and Platform Configuration

**Files:**
- Modify: `pubspec.yaml`
- Modify: `android/app/src/main/AndroidManifest.xml`

**Interfaces:**
- Produces: `spotify_sdk` package available across the project; Android manifest registered for Spotify callback intents and package visibility queries.

- [ ] **Step 1: Update `pubspec.yaml` with `spotify_sdk`**

Add `spotify_sdk: ^4.3.3` to `dependencies` in `pubspec.yaml`.

- [ ] **Step 2: Configure Android Manifest for Spotify Auth and Package Queries**

In `android/app/src/main/AndroidManifest.xml`:
1. Add `<queries>` for `com.spotify.music` so Android 11+ package visibility allows communicating with the installed Spotify application.
2. Add the Spotify `RedirectUriReceiverActivity` with intent filters for scheme `retropod` and host `spotify-callback`.

- [ ] **Step 3: Run dependency installation**

Run: `flutter pub get --suppress-analytics`
Expected: Resolution succeeds with exit code 0.

- [ ] **Step 4: Commit**

```bash
git add pubspec.yaml pubspec.lock android/app/src/main/AndroidManifest.xml
git commit -m "Add spotify_sdk dependency and Android intent configuration"
```

---

### Task 2: Implement Core Spotify Service

**Files:**
- Create: `lib/core/services/spotify_service.dart`
- Create: `test/unit_tests/services/spotify_service_test.dart`

**Interfaces:**
- Consumes: `spotify_sdk` APIs (`SpotifySdk.connectToSpotifyRemote`, `SpotifySdk.subscribePlayerState`, `SpotifySdk.pause`, `SpotifySdk.resume`, `SpotifySdk.skipNext`, `SpotifySdk.skipPrevious`, `SpotifySdk.seekTo`, `SpotifySdk.getImage`).
- Produces: `SpotifyService` class with methods:
  - `Future<bool> connect({required String clientId, required String redirectUri})`
  - `Future<bool> disconnect()`
  - `Stream<PlayerState>? get playerStateStream`
  - `Future<void> resume()`
  - `Future<void> pause()`
  - `Future<void> skipNext()`
  - `Future<void> skipPrevious()`
  - `Future<void> seekTo({required int positionMs})`
  - `Future<void> toggleShuffle()`
  - `Future<void> toggleRepeat()`
  - `Future<Uint8List?> getImage({required ImageUri imageUri})`
  - `bool get isSupportedPlatform`

- [ ] **Step 1: Write the failing unit test for `SpotifyService`**

Write `test/unit_tests/services/spotify_service_test.dart` asserting that `SpotifyService` initializes cleanly, checks platform support, and handles connection failures gracefully without throwing unhandled exceptions.

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/unit_tests/services/spotify_service_test.dart`
Expected: FAIL (file or class not found).

- [ ] **Step 3: Implement `SpotifyService` in `lib/core/services/spotify_service.dart`**

Implement `SpotifyService` with comprehensive error guards (`PlatformException`, unsupported platform detection, null safety).

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/unit_tests/services/spotify_service_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/core/services/spotify_service.dart test/unit_tests/services/spotify_service_test.dart
git commit -m "Implement SpotifyService with error handling and platform guards"
```

---

### Task 3: Implement Playback Source Coordination and Spotify Riverpod Providers

**Files:**
- Create: `lib/core/providers/spotify_providers.dart`
- Create: `lib/core/providers/playback_source_provider.dart`
- Create: `test/unit_tests/providers/spotify_providers_test.dart`

**Interfaces:**
- Consumes: `SpotifyService`, `audioPlayerServiceProvider` from `lib/core/services/audio_player_service.dart`.
- Produces:
  - `enum PlaybackSource { local, spotify }`
  - `playbackSourceProvider`: Notifier managing active playback source, automatically pausing the other source upon transition.
  - `spotifyServiceProvider`: Provider providing `SpotifyService`.
  - `spotifyConnectionStateProvider`: Notifier managing `SpotifyConnectionStatus` (`disconnected`, `connecting`, `connected`, `error`).
  - `spotifyPlayerStateProvider`: StreamProvider listening to `SpotifyService.playerStateStream`.
  - `spotifyTrackMetadataProvider`: Provider transforming Spotify `Track` into RetroPod's `MusicMetadata`.

- [ ] **Step 1: Write the failing unit test for playback source coordination**

Write `test/unit_tests/providers/spotify_providers_test.dart` verifying that switching active source to `PlaybackSource.spotify` pauses `audioPlayerServiceProvider`, and state mapping converts Spotify tracks into `MusicMetadata`.

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/unit_tests/providers/spotify_providers_test.dart`
Expected: FAIL.

- [ ] **Step 3: Implement `playback_source_provider.dart` and `spotify_providers.dart`**

Implement the notifiers and providers adhering strictly to Riverpod 3 conventions and RetroPod style rules.

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/unit_tests/providers/spotify_providers_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/core/providers/playback_source_provider.dart lib/core/providers/spotify_providers.dart test/unit_tests/providers/spotify_providers_test.dart
git commit -m "Add playback source coordination and Spotify Riverpod providers"
```

---

### Task 4: Integrate Click Wheel Controls with Spotify Playback

**Files:**
- Modify: `lib/features/device/controller/device_buttons_service.dart` (or `device_controls_service.dart`)
- Create: `test/unit_tests/controllers/device_buttons_spotify_test.dart`

**Interfaces:**
- Consumes: `playbackSourceProvider`, `spotifyServiceProvider`, `audioPlayerServiceProvider`.
- Produces: Dynamic dispatch for Click Wheel buttons:
  - Bottom Play/Pause button: calls `spotifyService.pause()` or `spotifyService.resume()` when `playbackSource == PlaybackSource.spotify`, else delegates to local audio.
  - Next button: calls `spotifyService.skipNext()` when Spotify is active.
  - Previous button: calls `spotifyService.skipPrevious()` when Spotify is active.

- [ ] **Step 1: Write the failing test for Click Wheel dynamic button dispatch**

Write test verifying that clicking Play/Pause dispatches to Spotify when Spotify is active.

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/unit_tests/controllers/device_buttons_spotify_test.dart`
Expected: FAIL.

- [ ] **Step 3: Implement dynamic dispatch in device buttons service**

Update the device button handlers to check `ref.read(playbackSourceProvider)` and route commands accordingly.

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/unit_tests/controllers/device_buttons_spotify_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/features/device/controller/ test/unit_tests/controllers/device_buttons_spotify_test.dart
git commit -m "Route Click Wheel playback buttons dynamically based on active audio source"
```

---

### Task 5: Create Spotify Menu Screen, Now Playing Screen, and Navigation Routes

**Files:**
- Create: `lib/features/spotify/screens/spotify_menu_screen.dart`
- Create: `lib/features/spotify/screens/spotify_now_playing_screen.dart`
- Modify: `lib/core/navigation/routes.dart`
- Modify: `lib/features/menu/screens/main_menu_screen.dart`
- Create: `test/widget_tests/spotify/spotify_screens_test.dart`

**Interfaces:**
- Consumes: `Routes`, `spotifyConnectionStateProvider`, `spotifyPlayerStateProvider`, `spotifyTrackMetadataProvider`.
- Produces:
  - `Routes.spotifyMenu` (`/spotify_menu`) and `Routes.spotifyNowPlaying` (`/spotify_now_playing`).
  - "Spotify" entry in main menu.
  - Top-level "Now Playing" route routing to Spotify when Spotify is active source.

- [ ] **Step 1: Write failing widget test for Spotify screens**

Write `test/widget_tests/spotify/spotify_screens_test.dart` verifying that `SpotifyMenuScreen` renders connection status and options.

- [ ] **Step 2: Run test to verify it fails**

Run: `flutter test test/widget_tests/spotify/spotify_screens_test.dart`
Expected: FAIL.

- [ ] **Step 3: Implement Spotify screens and route integration**

Build `SpotifyMenuScreen` and `SpotifyNowPlayingScreen` reusing RetroPod's classic iPod UI components (`SplitScreen`, `ListTile`, LCD styling). Register routes in `routes.dart` and add "Spotify" menu item to `main_menu_screen.dart`.

- [ ] **Step 4: Run test to verify it passes**

Run: `flutter test test/widget_tests/spotify/spotify_screens_test.dart`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/features/spotify/ lib/core/navigation/routes.dart lib/features/menu/ test/widget_tests/spotify/
git commit -m "Add Spotify menu screen, Now Playing screen, and navigation routes"
```

---

### Task 6: Repository Verification, Code Linting, and Formatting

**Files:**
- Whole repository verification across `lib/` and `test/`.

- [ ] **Step 1: Run code format check**

Run: `flutter format --set-exit-if-changed lib/ test/`
Expected: Exit code 0 (all files formatted).

- [ ] **Step 2: Run analyzer check**

Run: `flutter analyze --suppress-analytics`
Expected: No errors or warnings.

- [ ] **Step 3: Run complete test suite**

Run: `flutter test --no-pub --suppress-analytics`
Expected: All tests pass.

- [ ] **Step 4: Commit any formatting adjustments**

```bash
git add .
git commit -m "Ensure clean code formatting and linting for Spotify integration"
```
