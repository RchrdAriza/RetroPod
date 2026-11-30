import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retropod/core/providers/playback_source_provider.dart';
import 'package:retropod/core/providers/spotify_providers.dart';
import 'package:retropod/features/device/models/device_action.dart';
import 'package:retropod/features/device/services/device_buttons_service_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('DeviceButtonsServiceNotifier Spotify Integration', () {
    late ProviderContainer container;

    setUp(() {
      container = ProviderContainer();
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
      sourceNotifier.setSource(PlaybackSource.spotify);

      expect(container.read(playbackSourceProvider), PlaybackSource.spotify);

      final notifier = container.read(deviceButtonsServiceProvider.notifier);
      await expectLater(notifier.playPauseButtonClick(), completes);
    });
  });
}
