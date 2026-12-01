// ignore_for_file: depend_on_referenced_packages

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retropod/core/providers/playback_source_provider.dart';
import 'package:retropod/core/providers/shared_preferences_with_cache_provider.dart';
import 'package:retropod/core/services/audio_player_service.dart';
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('DeviceButtonsServiceNotifier Spotify Integration', () {
    late ProviderContainer container;

    setUp(() async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      container = ProviderContainer(
        overrides: [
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

    test('playPauseButtonClick handles spotify source when spotify is active',
        () async {
      final sourceNotifier = container.read(playbackSourceProvider.notifier);
      await sourceNotifier.switchToSpotify();

      expect(container.read(playbackSourceProvider), PlaybackSource.spotify);

      final notifier = container.read(deviceButtonsServiceProvider.notifier);
      await expectLater(notifier.playPauseButtonClick(), completes);
    });
  });
}
