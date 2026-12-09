import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retropod/core/models/music_metadata.dart';
import 'package:retropod/core/models/spotify_models.dart';
import 'package:retropod/core/providers/shared_preferences_with_cache_provider.dart';
import 'package:retropod/core/providers/spotify_library_providers.dart';
import 'package:retropod/core/providers/spotify_providers.dart';
import 'package:retropod/core/services/spotify_service.dart';
import 'package:retropod/features/menu/screens/main_menu_screen.dart';
import 'package:retropod/features/now_playing/widgets/seek_bar.dart';
import 'package:retropod/features/spotify/screens/spotify_menu_screen.dart';
import 'package:retropod/features/spotify/screens/spotify_now_playing_screen.dart';
import 'package:retropod/features/spotify/screens/spotify_playlist_tracks_screen.dart';
import 'package:retropod/features/spotify/screens/spotify_playlists_screen.dart';
import 'package:retropod/features/tutorial/controller/tutorial_controller.dart';
import 'package:retropod/features/tutorial/models/tutorial_model.dart';
import 'package:retropod/l10n/generated/app_localizations.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Widget buildSpotifyMenuScreen({
    SpotifyConnectionStatus status = SpotifyConnectionStatus.disconnected,
    SpotifyService? spotifyService,
    Locale locale = const Locale('en'),
  }) {
    return ProviderScope(
      overrides: [
        if (spotifyService != null)
          spotifyServiceProvider.overrideWithValue(spotifyService),
        spotifyConnectionStateProvider.overrideWith(
          () => _FakeSpotifyConnectionNotifier(status),
        ),
      ],
      child: CupertinoApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: locale,
        home: const SpotifyMenuScreen(),
      ),
    );
  }

  Widget buildSpotifyNowPlayingScreen({
    MusicMetadata? metadata,
    SpotifyService? spotifyService,
  }) {
    return ProviderScope(
      overrides: [
        if (spotifyService != null)
          spotifyServiceProvider.overrideWithValue(spotifyService),
        spotifyTrackMetadataProvider.overrideWithValue(metadata),
      ],
      child: const CupertinoApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: Locale('en'),
        home: SpotifyNowPlayingScreen(),
      ),
    );
  }

  Widget buildSpotifyPlaylistsScreen({
    required SpotifyPlaylistListState state,
    Set<String> initialMarkedIds = const {},
  }) {
    return ProviderScope(
      overrides: [
        spotifyPlaylistsProvider.overrideWith(
          () => _FakeSpotifyPlaylistsNotifier(state),
        ),
        spotifyOfflineMarkedIdsProvider.overrideWith(
          () => _FakeSpotifyOfflineMarkedIdsNotifier(initialMarkedIds),
        ),
      ],
      child: const CupertinoApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: Locale('en'),
        home: SpotifyPlaylistsScreen(),
      ),
    );
  }

  Widget buildSpotifyPlaylistTracksScreen({
    required SpotifyPlaylist playlist,
    required SpotifyTrackListState state,
  }) {
    return ProviderScope(
      overrides: [
        spotifyPlaylistTracksProvider(playlist.id).overrideWith(
          (ref) async => state,
        ),
      ],
      child: CupertinoApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: SpotifyPlaylistTracksScreen(playlist: playlist),
      ),
    );
  }

  group('SpotifyMenuScreen Widget Tests', () {
    testWidgets('renders menu title, status banner, and options', (
      tester,
    ) async {
      await tester.pumpWidget(
        buildSpotifyMenuScreen(),
      );
      await tester.pumpAndSettle();

      expect(find.text('Spotify'), findsOneWidget);
      expect(find.text('Status: Disconnected'), findsOneWidget);
      expect(find.text('Now Playing'), findsOneWidget);
      expect(find.text('Playlists'), findsOneWidget);
      expect(find.text('Connect to Spotify'), findsOneWidget);
      expect(find.text('Disconnect'), findsOneWidget);
    });

    testWidgets('renders connected status correctly', (tester) async {
      await tester.pumpWidget(
        buildSpotifyMenuScreen(status: SpotifyConnectionStatus.connected),
      );
      await tester.pumpAndSettle();

      expect(find.text('Status: Connected'), findsOneWidget);
    });

    testWidgets('renders error status and details when connection fails', (
      tester,
    ) async {
      final spyService = _StubErrorSpotifyService('CouldNotFindSpotifyApp');
      await tester.pumpWidget(
        buildSpotifyMenuScreen(
          status: SpotifyConnectionStatus.error,
          spotifyService: spyService,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Status: Error Connecting'), findsOneWidget);
      expect(find.text('CouldNotFindSpotifyApp'), findsOneWidget);
    });

    testWidgets('renders Spanish localization when locale is es', (
      tester,
    ) async {
      await tester.pumpWidget(
        buildSpotifyMenuScreen(locale: const Locale('es')),
      );
      await tester.pumpAndSettle();

      expect(find.text('Estado: Desconectado'), findsOneWidget);
      expect(find.text('Conectar a Spotify'), findsOneWidget);
      expect(find.text('Desconectar'), findsOneWidget);
    });

    testWidgets('MainMenuScreen hides Spotify unless enabled', (tester) async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      final container = ProviderContainer(
        overrides: [
          spotifyEnabledProvider.overrideWithValue(false),
          tutorialControllerProvider.overrideWith(
            _NoOpTutorialController.new,
          ),
        ],
      );
      addTearDown(container.dispose);
      await container.read(sharedPreferencesWithCacheProvider.future);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const CupertinoApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: Locale('en'),
            home: MainMenuScreen(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Spotify'), findsNothing);
    });
  });

  group('SpotifyNowPlayingScreen Widget Tests', () {
    testWidgets('renders empty state when no track is playing', (
      tester,
    ) async {
      await tester.pumpWidget(
        buildSpotifyNowPlayingScreen(),
      );
      await tester.pumpAndSettle();

      expect(
        find.textContaining('No active track found'),
        findsOneWidget,
      );
    });

    testWidgets(
      'renders track metadata and dispatches seekTo via SeekBar',
      (tester) async {
        final spySpotify = _StubErrorSpotifyService(null);
        final sampleMetadata = MusicMetadata(
          trackName: 'Starboy',
          trackArtistNames: ['The Weeknd'],
          albumName: 'Starboy (Deluxe)',
          albumArtistName: 'The Weeknd',
          trackDuration: 230000,
          isOnDevice: false,
          filePath: 'spotify:track:sample',
          thumbnailPath: 'https://i.scdn.co/image/sample',
        );

        await tester.pumpWidget(
          buildSpotifyNowPlayingScreen(
            metadata: sampleMetadata,
            spotifyService: spySpotify,
          ),
        );
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.text('Starboy'), findsOneWidget);
        expect(find.text('The Weeknd'), findsOneWidget);
        expect(find.text('0:00'), findsOneWidget);
        expect(find.text('-3:50'), findsOneWidget);

        await tester.tap(find.byType(SeekBar));
        await tester.pump();
        expect(spySpotify.seekToCalled, isTrue);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 3));
      },
    );
  });

  group('SpotifyPlaylistsScreen Widget Tests', () {
    testWidgets('renders playlists and filters marked offline playlists', (
      tester,
    ) async {
      final liked = SpotifyPlaylist.likedSongs();
      const mix = SpotifyPlaylist(
        id: 'pl1',
        name: 'Gym Mix',
        uri: 'spotify:playlist:pl1',
        trackCount: 15,
      );

      await tester.pumpWidget(
        buildSpotifyPlaylistsScreen(
          state: SpotifyPlaylistListState(
            playlists: [liked, mix],
            isFromCache: true,
          ),
          initialMarkedIds: {'pl1'},
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Offline Cache'), findsOneWidget);
      expect(find.text('Liked Songs'), findsOneWidget);
      expect(find.text('[Offline] Gym Mix'), findsOneWidget);

      await tester.tap(find.text('[All]'));
      await tester.pumpAndSettle();

      expect(find.text('[Marked Only]'), findsOneWidget);
      expect(find.text('Liked Songs'), findsNothing);
      expect(find.text('[Offline] Gym Mix'), findsOneWidget);
    });
  });

  group('SpotifyPlaylistTracksScreen Widget Tests', () {
    testWidgets(
      'renders tracks, cache banner, and platform notice on unsupported tap',
      (tester) async {
        const playlist = SpotifyPlaylist(
          id: 'pl1',
          name: 'Chill Mix',
          uri: 'spotify:playlist:pl1',
          trackCount: 1,
        );
        const track = SpotifyTrackItem(
          id: 'tr1',
          name: 'Nightcall',
          artistName: 'Kavinsky',
          albumName: 'OutRun',
          uri: 'spotify:track:tr1',
          durationMs: 258000,
        );

        await tester.pumpWidget(
          buildSpotifyPlaylistTracksScreen(
            playlist: playlist,
            state: const SpotifyTrackListState(
              tracks: [track],
              isFromCache: true,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Chill Mix'), findsOneWidget);
        expect(find.text('Offline Cache'), findsOneWidget);
        expect(find.text('Nightcall - Kavinsky'), findsOneWidget);

        await tester.tap(find.text('Nightcall - Kavinsky'));
        await tester.pumpAndSettle();

        expect(find.text('Platform Notice'), findsOneWidget);
      },
    );
  });
}

class _StubErrorSpotifyService extends SpotifyService {
  final String? _error;
  bool seekToCalled = false;

  _StubErrorSpotifyService(this._error);

  @override
  String? get lastErrorMessage => _error;

  @override
  Future<void> seekTo({required int positionMs}) async {
    seekToCalled = true;
  }
}

class _FakeSpotifyConnectionNotifier extends SpotifyConnectionNotifier {
  final SpotifyConnectionStatus initialStatus;

  _FakeSpotifyConnectionNotifier(this.initialStatus);

  @override
  SpotifyConnectionStatus build() {
    return initialStatus;
  }
}

class _FakeSpotifyPlaylistsNotifier extends SpotifyPlaylistsNotifier {
  final SpotifyPlaylistListState initialState;

  _FakeSpotifyPlaylistsNotifier(this.initialState);

  @override
  Future<SpotifyPlaylistListState> build() async {
    return initialState;
  }
}

class _FakeSpotifyOfflineMarkedIdsNotifier
    extends SpotifyOfflineMarkedIdsNotifier {
  final Set<String> initialIds;

  _FakeSpotifyOfflineMarkedIdsNotifier(this.initialIds);

  @override
  Set<String> build() {
    return initialIds;
  }
}

class _NoOpTutorialController extends TutorialControllerNotifier {
  @override
  TutorialModel build() {
    return TutorialModel(
      isMenuFirstTime: false,
      isNowPlayingFirstTime: false,
      isInputTextBarFirstTime: false,
    );
  }

  @override
  void playMenuTutorial() {}
}
