import 'dart:math' as math;
import 'dart:ui';

import 'package:retropod/features/settings/models/click_wheel_sensitivity.dart';

/// Tracks circular finger movement on the iPod click wheel using polar
/// coordinates and accumulates angular deltas into discrete scroll steps.
class ClickWheelTracker {
  ClickWheelTracker({
    this.maxStepsPerUpdate = 5,
  });

  final int maxStepsPerUpdate;

  double? _lastAngle;
  double _accumulatedAngle = 0;

  /// Returns the angular step (in radians) required for a single scroll tick
  /// for the given [sensitivity].
  static double stepAngleForSensitivity(ClickWheelSensitivity sensitivity) {
    switch (sensitivity) {
      case ClickWheelSensitivity.veryLow:
        return (2 * math.pi) / 10;
      case ClickWheelSensitivity.low:
        return (2 * math.pi) / 16;
      case ClickWheelSensitivity.medium:
        return (2 * math.pi) / 24;
      case ClickWheelSensitivity.high:
        return (2 * math.pi) / 36;
    }
  }

  /// Resets the current gesture tracking state.
  void reset() {
    _lastAngle = null;
    _accumulatedAngle = 0;
  }

  /// Begins tracking a pan gesture at [localPosition] relative to a wheel
  /// centered at ([radius], [radius]).
  void start({
    required Offset localPosition,
    required double radius,
    required double minTrackingRadius,
  }) {
    _accumulatedAngle = 0;
    _lastAngle = _angleIfOutsideDeadZone(
      localPosition: localPosition,
      radius: radius,
      minTrackingRadius: minTrackingRadius,
    );
  }

  /// Processes a pan update at [localPosition] and returns the signed number
  /// of discrete scroll steps (`> 0` for clockwise/forward, `< 0` for
  /// counter-clockwise/backward).
  int update({
    required Offset localPosition,
    required double radius,
    required double minTrackingRadius,
    required ClickWheelSensitivity sensitivity,
  }) {
    final double? currentAngle = _angleIfOutsideDeadZone(
      localPosition: localPosition,
      radius: radius,
      minTrackingRadius: minTrackingRadius,
    );
    if (currentAngle == null) {
      _lastAngle = null;
      return 0;
    }

    final double? previousAngle = _lastAngle;
    _lastAngle = currentAngle;
    if (previousAngle == null) {
      return 0;
    }

    double deltaAngle = currentAngle - previousAngle;
    if (deltaAngle > math.pi) {
      deltaAngle -= 2 * math.pi;
    } else if (deltaAngle < -math.pi) {
      deltaAngle += 2 * math.pi;
    }

    // Ignore implausibly large single-frame jumps (e.g. multi-touch glitch).
    if (deltaAngle.abs() > math.pi * 0.75) {
      return 0;
    }

    _accumulatedAngle += deltaAngle;
    final double stepAngle = stepAngleForSensitivity(sensitivity);

    int steps = 0;
    while (_accumulatedAngle.abs() >= stepAngle &&
        steps.abs() < maxStepsPerUpdate) {
      if (_accumulatedAngle > 0) {
        _accumulatedAngle -= stepAngle;
        steps += 1;
      } else {
        _accumulatedAngle += stepAngle;
        steps -= 1;
      }
    }

    if (steps.abs() >= maxStepsPerUpdate) {
      _accumulatedAngle = _accumulatedAngle.clamp(-stepAngle, stepAngle);
    }

    return steps;
  }

  double? _angleIfOutsideDeadZone({
    required Offset localPosition,
    required double radius,
    required double minTrackingRadius,
  }) {
    final double dx = localPosition.dx - radius;
    final double dy = localPosition.dy - radius;
    final double distance = math.sqrt(dx * dx + dy * dy);
    if (distance < minTrackingRadius) {
      return null;
    }
    return math.atan2(dy, dx);
  }
}
