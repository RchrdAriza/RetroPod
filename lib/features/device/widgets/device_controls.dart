import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:retropod/core/constants/assets.dart';
import 'package:retropod/core/constants/constants.dart';
import 'package:retropod/core/constants/keys.dart';
import 'package:retropod/core/custom_painter/next_button_custom_painter.dart';
import 'package:retropod/core/custom_painter/play_pause_button_custom_painter.dart';
import 'package:retropod/core/custom_painter/previous_button_custom_painter.dart';
import 'package:retropod/core/extensions/build_context_extensions.dart';
import 'package:retropod/core/navigation/routes.dart';
import 'package:retropod/features/device/models/device_action.dart';
import 'package:retropod/features/device/services/device_buttons_service_provider.dart';
import 'package:retropod/features/device/utils/click_wheel_tracker.dart';
import 'package:retropod/features/settings/controller/settings_preferences_controller.dart';
import 'package:retropod/features/settings/models/click_wheel_sensitivity.dart';
import 'package:retropod/features/settings/models/click_wheel_size.dart';
import 'package:retropod/features/settings/models/device_color.dart';

class DeviceControls extends ConsumerStatefulWidget {
  const DeviceControls({super.key});

  @override
  ConsumerState createState() => _DeviceControlsState();
}

class _DeviceControlsState extends ConsumerState<DeviceControls> {
  final ClickWheelTracker _wheelTracker = ClickWheelTracker();

  void _onClickWheelStart({
    required DragStartDetails details,
    required double radius,
    required double minTrackingRadius,
  }) {
    _wheelTracker.start(
      localPosition: details.localPosition,
      radius: radius,
      minTrackingRadius: minTrackingRadius,
    );
  }

  void _onClickWheelUpdate({
    required DragUpdateDetails details,
    required double radius,
    required double minTrackingRadius,
    required ClickWheelSensitivity sensitivity,
  }) {
    final int steps = _wheelTracker.update(
      localPosition: details.localPosition,
      radius: radius,
      minTrackingRadius: minTrackingRadius,
      sensitivity: sensitivity,
    );
    if (steps == 0) {
      return;
    }

    final DeviceAction action = steps > 0
        ? DeviceAction.rotateForward
        : DeviceAction.rotateBackward;
    final DeviceButtonsServiceNotifier notifier = ref.read(
      deviceButtonsServiceProvider.notifier,
    );
    for (int i = 0; i < steps.abs(); i++) {
      notifier.triggerWheelStep(action);
    }
  }

  @override
  Widget build(BuildContext context) {
    final DeviceColor deviceColor = ref.watch(
      settingsPreferencesControllerProvider.select(
        (settings) => settings.deviceColor,
      ),
    );
    final deviceColorStyle = deviceColor.style;

    final Color controlBackgroundColor =
        deviceColorStyle.controlBackgroundColor;
    final Color buttonAccentColor = deviceColorStyle.buttonAccentColor;
    final Color buttonIconColor = deviceColorStyle.buttonIconColor;
    final clickWheelSize = ref.watch(
      settingsPreferencesControllerProvider.select(
        (settings) => settings.clickWheelSize,
      ),
    );
    final clickWheelSensitivity = ref.watch(
      settingsPreferencesControllerProvider.select(
        (settings) => settings.clickWheelSensitivity,
      ),
    );
    late final double clickWheelRadiusRatio;
    late final double selectButtonRadiusRatio;
    switch (clickWheelSize) {
      case ClickWheelSize.small:
        clickWheelRadiusRatio = Constants.deviceClickWheelSmallRadiusRatio;
        selectButtonRadiusRatio = Constants.deviceSelectButtonSmallRadiusRatio;
        break;
      case ClickWheelSize.medium:
        clickWheelRadiusRatio = Constants.deviceClickWheelMediumRadiusRatio;
        selectButtonRadiusRatio = Constants.deviceSelectButtonMediumRadiusRatio;
        break;
      case ClickWheelSize.large:
        clickWheelRadiusRatio = Constants.deviceClickWheelLargeRadiusRatio;
        selectButtonRadiusRatio = Constants.deviceSelectButtonLargeRadiusRatio;
        break;
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final double screenWidth = constraints.maxWidth + 40;
        final double wheelDiameter = screenWidth * clickWheelRadiusRatio;
        final double wheelRadius = wheelDiameter / 2;
        final double selectButtonRadius =
            (screenWidth * selectButtonRadiusRatio) / 2;
        final double minTrackingRadius = math.max(
          12,
          selectButtonRadius * 0.7,
        );

        return GestureDetector(
          onPanStart: (details) => _onClickWheelStart(
            details: details,
            radius: wheelRadius,
            minTrackingRadius: minTrackingRadius,
          ),
          onPanUpdate: (details) => _onClickWheelUpdate(
            details: details,
            radius: wheelRadius,
            minTrackingRadius: minTrackingRadius,
            sensitivity: clickWheelSensitivity,
          ),
          onPanEnd: (_) => _wheelTracker.reset(),
          onPanCancel: _wheelTracker.reset,
          child: Container(
            height: wheelDiameter,
            width: wheelDiameter,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: controlBackgroundColor,
            ),
            clipBehavior: Clip.hardEdge,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () async => ref
                        .read(deviceButtonsServiceProvider.notifier)
                        .setDeviceAction(DeviceAction.menu),
                    onLongPress: () async {
                      await Future.wait([
                        ref
                            .read(deviceButtonsServiceProvider.notifier)
                            .buttonPressVibrate(),
                        ref
                            .read(deviceButtonsServiceProvider.notifier)
                            .clickWheelSound(),
                      ]);
                      if (context.mounted) {
                        context.goNamed(Routes.menu.name);
                        if (!ref
                            .read(splitScreenViewControllerProvider)
                            .isScreenVisible) {
                          unawaited(
                            ref
                                .read(splitScreenViewControllerProvider)
                                .openSplitView(),
                          );
                        }
                      }
                    },
                    child: ColoredBox(
                      color: controlBackgroundColor,
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: Text(
                          context.localization.menuButtonText,
                          key: menuButtonGlobalKey,
                          style: TextStyle(
                            color: buttonAccentColor,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      key: previousButtonGlobalKey,
                      child: GestureDetector(
                        onTap: () async => ref
                            .read(deviceButtonsServiceProvider.notifier)
                            .setDeviceAction(DeviceAction.seekBackward),
                        onLongPress: () async => ref
                            .read(deviceButtonsServiceProvider.notifier)
                            .setDeviceAction(
                              DeviceAction.seekBackwardLongPress,
                            ),
                        onLongPressEnd: (_) async => ref
                            .read(deviceButtonsServiceProvider.notifier)
                            .setDeviceAction(DeviceAction.longPressEnd),
                        child: SizedBox(
                          height: screenWidth * 0.2175,
                          child: ColoredBox(
                            color: controlBackgroundColor,
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: CustomPaint(
                                size: const Size(20, 10),
                                painter: PreviousButtonCustomPainter(
                                  color: buttonIconColor,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    GestureDetector(
                      key: centerButtonGlobalKey,
                      onTap: () async => ref
                          .read(deviceButtonsServiceProvider.notifier)
                          .setDeviceAction(DeviceAction.select),
                      onLongPress: () async => ref
                          .read(deviceButtonsServiceProvider.notifier)
                          .setDeviceAction(DeviceAction.selectLongPress),
                      onLongPressEnd: (_) async => ref
                          .read(deviceButtonsServiceProvider.notifier)
                          .setDeviceAction(DeviceAction.longPressEnd),
                      child: SizedBox(
                        height: screenWidth * selectButtonRadiusRatio,
                        width: screenWidth * selectButtonRadiusRatio,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: deviceColorStyle.controlBorderColor,
                            ),
                            image: const DecorationImage(
                              image: AssetImage(Assets.noiseImage),
                              fit: BoxFit.cover,
                            ),
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors:
                                  deviceColorStyle.innerButtonGradientColors,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      key: nextButtonGlobalKey,
                      child: GestureDetector(
                        onTap: () async => ref
                            .read(deviceButtonsServiceProvider.notifier)
                            .setDeviceAction(DeviceAction.seekForward),
                        onLongPress: () async => ref
                            .read(deviceButtonsServiceProvider.notifier)
                            .setDeviceAction(DeviceAction.seekForwardLongPress),
                        onLongPressEnd: (_) async => ref
                            .read(deviceButtonsServiceProvider.notifier)
                            .setDeviceAction(DeviceAction.longPressEnd),
                        child: SizedBox(
                          height: screenWidth * selectButtonRadiusRatio,
                          child: ColoredBox(
                            color: controlBackgroundColor,
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: CustomPaint(
                                size: const Size(20, 10),
                                painter: NextButtonCustomPainter(
                                  color: buttonIconColor,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                Expanded(
                  child: GestureDetector(
                    onTap: () async => ref
                        .read(deviceButtonsServiceProvider.notifier)
                        .playPauseButtonClick(),
                    child: ColoredBox(
                      color: controlBackgroundColor,
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: CustomPaint(
                          key: playPauseButtonGlobalKey,
                          size: const Size(26, 12),
                          painter: PlayPauseButtonCustomPainter(
                            color: buttonIconColor,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
