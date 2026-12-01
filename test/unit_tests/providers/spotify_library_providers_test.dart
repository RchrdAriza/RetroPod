import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retropod/core/models/spotify_models.dart';
import 'package:retropod/core/providers/shared_preferences_with_cache_provider.dart';
import 'package:retropod/core/providers/spotify_library_providers.dart';
import 'package:retropod/core/providers/spotify_providers.dart';
import 'package:retropod/core/services/audio_player_service.dart';
import 'package:retropod/core/services/spotify_library_service.dart';
import 'package:retropod/core/services/spotify_service.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

class _StubSpotifyService extends SpotifyService {
  String? token;
  bool forceRefreshCalled = false;

  _StubSpotifyService({this.token});

  @override
  Future<String?> ensureAccessToken({
    required String clientId,
    required String redirectUri,
    bool forceRefresh = false,
  }) async {
    if (forceRefresh) {
      forceRefreshCalled = true;
    }
    return token;
  }
}

class _StubAudioPlayerServiceNotifier extends AudioPlayerServiceNotifier {
  @override
  Future<void> build() async {}

  @override
  Future<void> pause() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SpotifyLibraryProviders', () {
    setUp(() {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
    });

    test(
      'caches fetched playlists and falls back to offline cache without token',
      () async {
        final stubSpotify = _StubSpotifyService(token: 'valid-token');
        final stubLibrary = _FakeLibraryService(
          onFetchPlaylists: (String accessToken) async => [
            SpotifyPlaylist.likedSongs(),
            const SpotifyPlaylist(
              id: 'pl-cache',
              name: 'Offline Commute',
              uri: 'spotify:playlist:pl-cache',
              trackCount: 8,
            ),
          ],
        );

        final onlineContainer = ProviderContainer(
          overrides: [
            spotifyServiceProvider.overrideWithValue(stubSpotify),
            spotifyLibraryServiceProvider.overrideWithValue(stubLibrary),
          ],
        );
        addTearDown(onlineContainer.dispose);

        final onlineState = await onlineContainer.read(
          spotifyPlaylistsProvider.future,
        );
        expect(onlineState.isFromCache, isFalse);
        expect(onlineState.playlists.length, 2);
        expect(onlineState.playlists[1].name, 'Offline Commute');

        final offlineSpotify = _StubSpotifyService();
        final offlineContainer = ProviderContainer(
          overrides: [
            spotifyServiceProvider.overrideWithValue(offlineSpotify),
            spotifyLibraryServiceProvider.overrideWithValue(stubLibrary),
          ],
        );
        addTearDown(offlineContainer.dispose);

        final cachedState = await offlineContainer.read(
          spotifyPlaylistsProvider.future,
        );
        expect(cachedState.isFromCache, isTrue);
        expect(cachedState.playlists.length, 2);
        expect(cachedState.playlists[1].name, 'Offline Commute');
      },
    );

    test('retries with forceRefresh when Spotify returns 401', () async {
      final stubSpotify = _StubSpotifyService(token: 'stale-token');
      int callCount = 0;
      final stubLibrary = _FakeLibraryService(
        onFetchPlaylists: (String accessToken) async {
          callCount++;
          if (callCount == 1) {
            throw const SpotifyAuthExpiredException();
          }
          return [SpotifyPlaylist.likedSongs()];
        },
      );

      final container = ProviderContainer(
        overrides: [
          spotifyServiceProvider.overrideWithValue(stubSpotify),
          spotifyLibraryServiceProvider.overrideWithValue(stubLibrary),
        ],
      );
      addTearDown(container.dispose);

      final state = await container.read(spotifyPlaylistsProvider.future);
      expect(stubSpotify.forceRefreshCalled, isTrue);
      expect(callCount, 2);
      expect(state.playlists.length, 1);
    });

    test('persists offline marked ids and clears cache on disconnect', () async {
      final stubSpotify = _StubSpotifyService(token: 'valid-token');
      final stubLibrary = _FakeLibraryService(
        onFetchPlaylists: (String accessToken) async => [
          const SpotifyPlaylist(
            id: 'pl-1',
            name: 'Favorites',
            uri: 'spotify:playlist:pl-1',
            trackCount: 3,
          ),
        ],
      );

      final container = ProviderContainer(
        overrides: [
          spotifyServiceProvider.overrideWithValue(stubSpotify),
          spotifyLibraryServiceProvider.overrideWithValue(stubLibrary),
          audioPlayerServiceProvider.overrideWith(
            _StubAudioPlayerServiceNotifier.new,
          ),
        ],
      );
      addTearDown(container.dispose);

      await container.read(sharedPreferencesWithCacheProvider.future);
      await container.read(spotifyPlaylistsProvider.future);
      await container
          .read(spotifyOfflineMarkedIdsProvider.notifier)
          .toggleMarked('pl-1');

      expect(
        container.read(spotifyOfflineMarkedIdsProvider).contains('pl-1'),
        isTrue,
      );

      stubSpotify.token = null;
      await container
          .read(spotifyConnectionStateProvider.notifier)
          .disconnect();

      expect(container.read(spotifyOfflineMarkedIdsProvider), isEmpty);
      final afterDisconnect = await container.read(
        spotifyPlaylistsProvider.future,
      );
      expect(afterDisconnect.playlists, isEmpty);
    });
  });
}

class _FakeLibraryService extends SpotifyLibraryService {
  final Future<List<SpotifyPlaylist>> Function(String accessToken)
  onFetchPlaylists;

  _FakeLibraryService({required this.onFetchPlaylists});

  @override
  Future<List<SpotifyPlaylist>> fetchUserPlaylists({
    required String accessToken,
  }) => onFetchPlaylists(accessToken);
}
