import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:retropod/features/device/utils/click_wheel_tracker.dart';
import 'package:retropod/features/settings/models/click_wheel_sensitivity.dart';

Offset _pointOnCircle({
  required double radius,
  required double distance,
  required double angleRadians,
}) {
  return Offset(
    radius + distance * math.cos(angleRadians),
    radius + distance * math.sin(angleRadians),
  );
}

void main() {
  const double wheelRadius = 100;
  const double minTrackingRadius = 30;
  const double fingerDistance = 70;

  group('ClickWheelTracker', () {
    test('tracks full clockwise rotation across -pi/pi boundary', () {
      final ClickWheelTracker tracker = ClickWheelTracker();
      const ClickWheelSensitivity sensitivity = ClickWheelSensitivity.medium;
      const double startAngle = -math.pi / 2;

      tracker.start(
        localPosition: _pointOnCircle(
          radius: wheelRadius,
          distance: fingerDistance,
          angleRadians: startAngle,
        ),
        radius: wheelRadius,
        minTrackingRadius: minTrackingRadius,
      );

      int totalSteps = 0;
      const int frames = 72;
      for (int i = 1; i <= frames; i++) {
        final double angle = startAngle + (2 * math.pi * i / frames);
        totalSteps += tracker.update(
          localPosition: _pointOnCircle(
            radius: wheelRadius,
            distance: fingerDistance,
            angleRadians: angle,
          ),
          radius: wheelRadius,
          minTrackingRadius: minTrackingRadius,
          sensitivity: sensitivity,
        );
      }

      expect(totalSteps, 24);
    });

    test('tracks full counter-clockwise rotation across -pi/pi boundary', () {
      final ClickWheelTracker tracker = ClickWheelTracker();
      const ClickWheelSensitivity sensitivity = ClickWheelSensitivity.medium;
      const double startAngle = 0;

      tracker.start(
        localPosition: _pointOnCircle(
          radius: wheelRadius,
          distance: fingerDistance,
          angleRadians: startAngle,
        ),
        radius: wheelRadius,
        minTrackingRadius: minTrackingRadius,
      );

      int totalSteps = 0;
      const int frames = 72;
      for (int i = 1; i <= frames; i++) {
        final double angle = startAngle - (2 * math.pi * i / frames);
        totalSteps += tracker.update(
          localPosition: _pointOnCircle(
            radius: wheelRadius,
            distance: fingerDistance,
            angleRadians: angle,
          ),
          radius: wheelRadius,
          minTrackingRadius: minTrackingRadius,
          sensitivity: sensitivity,
        );
      }

      expect(totalSteps, -24);
    });

    test('accumulates small sub-threshold movements smoothly', () {
      final ClickWheelTracker tracker = ClickWheelTracker();
      const ClickWheelSensitivity sensitivity = ClickWheelSensitivity.medium;
      final double stepAngle = ClickWheelTracker.stepAngleForSensitivity(
        sensitivity,
      );

      tracker.start(
        localPosition: _pointOnCircle(
          radius: wheelRadius,
          distance: fingerDistance,
          angleRadians: 0,
        ),
        radius: wheelRadius,
        minTrackingRadius: minTrackingRadius,
      );

      int totalSteps = 0;
      const int subSteps = 10;
      for (int i = 1; i <= subSteps; i++) {
        totalSteps += tracker.update(
          localPosition: _pointOnCircle(
            radius: wheelRadius,
            distance: fingerDistance,
            angleRadians: (stepAngle / subSteps) * i + 0.001,
          ),
          radius: wheelRadius,
          minTrackingRadius: minTrackingRadius,
          sensitivity: sensitivity,
        );
      }

      expect(totalSteps, 1);
    });

    test('ignores movements inside center dead zone without jumping', () {
      final ClickWheelTracker tracker = ClickWheelTracker();
      const ClickWheelSensitivity sensitivity = ClickWheelSensitivity.high;

      tracker.start(
        localPosition: _pointOnCircle(
          radius: wheelRadius,
          distance: fingerDistance,
          angleRadians: 0,
        ),
        radius: wheelRadius,
        minTrackingRadius: minTrackingRadius,
      );

      // Drift inside dead zone.
      final int deadZoneSteps = tracker.update(
        localPosition: _pointOnCircle(
          radius: wheelRadius,
          distance: 10,
          angleRadians: math.pi,
        ),
        radius: wheelRadius,
        minTrackingRadius: minTrackingRadius,
        sensitivity: sensitivity,
      );
      expect(deadZoneSteps, 0);

      // Re-enter outer ring on opposite side: should re-anchor cleanly.
      final int reEntrySteps = tracker.update(
        localPosition: _pointOnCircle(
          radius: wheelRadius,
          distance: fingerDistance,
          angleRadians: math.pi,
        ),
        radius: wheelRadius,
        minTrackingRadius: minTrackingRadius,
        sensitivity: sensitivity,
      );
      expect(reEntrySteps, 0);
    });
  });
}
