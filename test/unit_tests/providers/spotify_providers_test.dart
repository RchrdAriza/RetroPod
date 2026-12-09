import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retropod/core/providers/playback_source_provider.dart';
import 'package:retropod/core/providers/spotify_providers.dart';
import 'package:retropod/core/services/audio_player_service.dart';
import 'package:retropod/core/services/spotify_service.dart';

class _SpyAudioPlayerNotifier extends AudioPlayerServiceNotifier {
  int pauseCount = 0;

  @override
  Future<void> build() async {}

  @override
  Future<void> pause() async {
    pauseCount++;
  }
}

class _SpySpotifyService extends SpotifyService {
  int pauseCount = 0;

  @override
  Future<void> pause() async {
    pauseCount++;
  }
}

void main() {
  group('PlaybackSourceProvider & SpotifyProviders', () {
    late ProviderContainer container;
    late _SpyAudioPlayerNotifier spyAudio;
    late _SpySpotifyService spySpotify;

    setUp(() {
      spySpotify = _SpySpotifyService();
      container = ProviderContainer(
        overrides: [
          spotifyServiceProvider.overrideWithValue(spySpotify),
          audioPlayerServiceProvider.overrideWith(() {
            spyAudio = _SpyAudioPlayerNotifier();
            return spyAudio;
          }),
        ],
      );
    });

    tearDown(() {
      container.dispose();
    });

    test('defaultSpotifyClientId is empty and Spotify is hidden by default', () {
      expect(defaultSpotifyClientId, isEmpty);
      expect(kSpotifyCompiledIn, isTrue);
      expect(isSpotifyBuildEnabled(), isFalse);
      expect(container.read(spotifyEnabledProvider), isFalse);
    });

    test('isSpotifyBuildConfigured disables empty IDs and non-spotify flavors',
        () {
      expect(
        isSpotifyBuildConfigured(
          clientId: '',
          flavor: 'spotify',
          isWeb: false,
        ),
        isFalse,
      );
      expect(
        isSpotifyBuildConfigured(
          clientId: '   ',
          flavor: 'spotify',
          isWeb: false,
        ),
        isFalse,
      );
      expect(
        isSpotifyBuildConfigured(
          clientId: 'client-123',
          flavor: 'production',
          isWeb: false,
        ),
        isFalse,
      );
      expect(
        isSpotifyBuildConfigured(
          clientId: 'client-123',
          flavor: 'dev',
          isWeb: false,
        ),
        isFalse,
      );
      expect(
        isSpotifyBuildConfigured(
          clientId: 'client-123',
          flavor: 'spotify',
          isWeb: false,
        ),
        isTrue,
      );
    });

    test('initial playback source is local', () {
      final source = container.read(playbackSourceProvider);
      expect(source, PlaybackSource.local);
    });

    test('initial spotify connection status is disconnected', () {
      final status = container.read(spotifyConnectionStateProvider);
      expect(status, SpotifyConnectionStatus.disconnected);
    });

    test('spotifyServiceProvider provides SpotifyService instance', () {
      final service = container.read(spotifyServiceProvider);
      expect(service, isNotNull);
      expect(service.isConnected, isFalse);
    });

    test('connect sets status to error on unsupported platform in tests', ()
        async {
      final notifier = container.read(spotifyConnectionStateProvider.notifier);
      final bool success = await notifier.connect(
        clientId: 'test-client',
        redirectUri: 'retropod://callback',
      );
      expect(success, isFalse);
      expect(
        container.read(spotifyConnectionStateProvider),
        SpotifyConnectionStatus.error,
      );
    });

    test(
      'switchToSpotify and switchToLocal preempt the opposite player',
      () async {
        final sourceNotifier = container.read(playbackSourceProvider.notifier);
        await sourceNotifier.switchToSpotify();
        expect(container.read(playbackSourceProvider), PlaybackSource.spotify);
        expect(spyAudio.pauseCount, 1);

        await sourceNotifier.switchToLocal();
        expect(container.read(playbackSourceProvider), PlaybackSource.local);
        expect(spySpotify.pauseCount, 1);
      },
    );

    test(
      'disconnect resets status to disconnected and source to local',
      () async {
        final notifier = container.read(
          spotifyConnectionStateProvider.notifier,
        );
        await notifier.disconnect();
        expect(
          container.read(spotifyConnectionStateProvider),
          SpotifyConnectionStatus.disconnected,
        );
        expect(container.read(playbackSourceProvider), PlaybackSource.local);
      },
    );
  });
}
