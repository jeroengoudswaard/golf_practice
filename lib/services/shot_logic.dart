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

  static bool success(Drill drill,
      {required double target, double? measured, bool hit = true}) {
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
