import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retropod/core/providers/playback_source_provider.dart';
import 'package:retropod/core/providers/shared_preferences_with_cache_provider.dart';
import 'package:retropod/core/providers/spotify_providers.dart';
import 'package:retropod/core/services/audio_player_service.dart';
import 'package:retropod/core/services/spotify_service.dart';
import 'package:retropod/features/device/models/device_action.dart';
import 'package:retropod/features/device/services/device_buttons_service_provider.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

class _FakeAudioPlayerServiceNotifier extends AudioPlayerServiceNotifier {
  @override
  Future<void> build() async {}

  @override
  Future<void> pause() async {}
}

class _SpySpotifyService extends SpotifyService {
  int resumeCount = 0;

  @override
  Future<void> resume() async {
    resumeCount++;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('DeviceButtonsServiceNotifier Spotify Integration', () {
    late ProviderContainer container;
    late _SpySpotifyService spySpotifyService;

    setUp(() async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      spySpotifyService = _SpySpotifyService();
      container = ProviderContainer(
        overrides: [
          spotifyServiceProvider.overrideWithValue(spySpotifyService),
          audioPlayerServiceProvider.overrideWith(
            _FakeAudioPlayerServiceNotifier.new,
          ),
        ],
      );
      await container.read(sharedPreferencesWithCacheProvider.future);
    });

    tearDown(() {
      container.dispose();
    });

    test('initial state has null device action', () {
      final action = container.read(deviceButtonsServiceProvider);
      expect(action, isNull);
    });

    test('setDeviceAction sets action correctly', () async {
      final notifier = container.read(deviceButtonsServiceProvider.notifier);
      await notifier.setDeviceAction(DeviceAction.seekForward);
      expect(
        container.read(deviceButtonsServiceProvider),
        DeviceAction.seekForward,
      );
    });

    test('resetDeviceAction clears action', () async {
      final notifier = container.read(deviceButtonsServiceProvider.notifier);
      await notifier.setDeviceAction(DeviceAction.select);
      notifier.resetDeviceAction();
      expect(container.read(deviceButtonsServiceProvider), isNull);
    });

    test(
      'playPauseButtonClick dispatches resume to spotify when active',
      () async {
        final sourceNotifier = container.read(playbackSourceProvider.notifier);
        await sourceNotifier.switchToSpotify();

        expect(container.read(playbackSourceProvider), PlaybackSource.spotify);

        final notifier = container.read(deviceButtonsServiceProvider.notifier);
        await notifier.playPauseButtonClick();
        expect(spySpotifyService.resumeCount, 1);
      },
    );
  });
}
