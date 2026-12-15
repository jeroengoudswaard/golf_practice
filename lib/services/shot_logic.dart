import 'dart:math';

import '../models/drill.dart';

/// Chooses the target for a shot. Pure, so it can be tested.
class TargetPlanner {
  const TargetPlanner._();

  static double next(Drill drill, int shotIndex, Random random) {
    final min = drill.minDistance, max = drill.maxDistance;
    if (drill.mode == TargetMode.fixed || min == max) return min;
    if (drill.mode == TargetMode.ladder) {
      final position = shotIndex % 10;
      final step = position <= 5 ? position : 10 - position;
      return min + (max - min) * step / 5;
    }
    // Random: whole metres, or half metres on and around the green, so the
    // target is something you can actually pace out.
    final unit = max <= 20 ? 0.5 : 1.0;
    final raw = min + random.nextDouble() * (max - min);
    final rounded = (raw / unit).round() * unit;
    return rounded.clamp(min, max).toDouble();
  }
}

/// Decides whether a shot counts as a success.
class ShotScoring {
  const ShotScoring._();

  static const double maxMeters = 500;

  static bool success(
    Drill drill, {
    required double target,
    double? measured,
    bool hit = true,
  }) {
    switch (drill.measurement) {
      case MeasurementType.carry:
        return measured != null && (measured - target).abs() <= drill.tolerance;
      case MeasurementType.proximity:
        return measured != null && measured <= drill.tolerance;
      case MeasurementType.success:
      case MeasurementType.make:
        return hit;
    }
  }

  /// Reads a distance as typed ("72", "2,5"). Null when it is not a usable
  /// distance between 0 and [maxMeters].
  static double? parseMeters(String text) {
    final value = double.tryParse(text.trim().replaceAll(',', '.'));
    if (value == null || !value.isFinite || value < 0 || value > maxMeters) {
      return null;
    }
    return value;
  }
}

/// Buttons for the distance left to the hole, like the putt distance in
/// strokes_gained: one tap saves the shot. "5+" is stored as 5 m.
class LeaveButtons {
  static const values = <double>[0, 0.5, 1, 1.5, 2, 3, 4, 5];
  static const plus = 5.0;

  /// The same buttons in feet, for yards mode (as in strokes_gained).
  static const feet = <double>[0, 1, 2, 3, 5, 8, 12, 16];

  /// Only for proximity drills whose goal fits inside the buttons, so the
  /// 5+ button is always outside the goal. Other drills keep the text field.
  static bool appliesTo(Drill drill) =>
      drill.measurement == MeasurementType.proximity && drill.tolerance < plus;
}
