import 'package:flutter_test/flutter_test.dart';
import 'package:retropod/core/models/spotify_models.dart';
import 'package:retropod/core/services/spotify_service.dart';

void main() {
  group('SpotifyService', () {
    late SpotifyService spotifyService;

    setUp(() {
      spotifyService = SpotifyService();
    });

    test('initializes with disconnected state', () {
      expect(spotifyService.isConnected, isFalse);
    });

    test('disconnect safely handles already-disconnected state', () async {
      final bool result = await spotifyService.disconnect();
      expect(result, isTrue);
      expect(spotifyService.isConnected, isFalse);
    });

    test('player controls complete safely when not connected', () async {
      await expectLater(spotifyService.resume(), completes);
      await expectLater(spotifyService.pause(), completes);
      await expectLater(spotifyService.skipNext(), completes);
      await expectLater(spotifyService.skipPrevious(), completes);
      await expectLater(
        spotifyService.seekTo(positionMs: 15000),
        completes,
      );
      await expectLater(spotifyService.toggleShuffle(), completes);
      await expectLater(
        spotifyService.setRepeatMode(SpotifyRepeatMode.track),
        completes,
      );
    });

    test('getImage returns null when unsupported or disconnected', () async {
      final result = await spotifyService.getImage(
        imageUri: 'spotify:image:sample',
      );
      expect(result, isNull);
    });

    test(
      'connect returns false with unsupportedPlatform error code in tests',
      () async {
        final bool connected = await spotifyService.connect(
          clientId: 'test-client-id',
          redirectUri: 'retropod://callback',
        );
        expect(connected, isFalse);
        expect(spotifyService.isConnected, isFalse);
        expect(
          spotifyService.lastErrorCode,
          SpotifyServiceErrorCode.unsupportedPlatform,
        );
      },
    );
  });
}
