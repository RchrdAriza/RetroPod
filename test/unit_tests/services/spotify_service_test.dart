import 'package:flutter_test/flutter_test.dart';
import 'package:spotify_sdk/models/image_uri.dart';
import 'package:spotify_sdk/models/repeat_mode.dart';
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
        spotifyService.setRepeatMode(RepeatMode.track),
        completes,
      );
    });

    test('getImage returns null when unsupported or disconnected', () async {
      final result = await spotifyService.getImage(
        imageUri: const ImageUri('spotify:image:sample'),
      );
      expect(result, isNull);
    });

    test('connect returns false on unsupported desktop test environment', ()
        async {
      final bool connected = await spotifyService.connect(
        clientId: 'test-client-id',
        redirectUri: 'retropod://callback',
      );
      expect(connected, isFalse);
      expect(spotifyService.isConnected, isFalse);
    });
  });
}
