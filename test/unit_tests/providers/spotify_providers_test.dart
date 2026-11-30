import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retropod/core/providers/playback_source_provider.dart';
import 'package:retropod/core/providers/spotify_providers.dart';

void main() {
  group('PlaybackSourceProvider & SpotifyProviders', () {
    late ProviderContainer container;

    setUp(() {
      container = ProviderContainer();
    });

    tearDown(() {
      container.dispose();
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

    test('disconnect resets status to disconnected and source to local', ()
        async {
      final notifier = container.read(spotifyConnectionStateProvider.notifier);
      await notifier.disconnect();
      expect(
        container.read(spotifyConnectionStateProvider),
        SpotifyConnectionStatus.disconnected,
      );
      expect(container.read(playbackSourceProvider), PlaybackSource.local);
    });
  });
}
