import 'dart:math';

import '../models/drill.dart';
import '../models/shot_shape.dart';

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

/// Chooses the called curve for a shot in a shape drill. Pure and stable:
/// the same session and shot number always give the same shape, so a
/// restart does not change the call halfway through a shot.
class ShapePlanner {
  const ShapePlanner._();

  static const ladder = <ShotShape>[
    ShotShape.maxFade,
    ShotShape.fade,
    ShotShape.straight,
    ShotShape.draw,
    ShotShape.maxDraw,
  ];

  /// At most this many of the same call in a row, so both shapes get practice.
  static const maxRun = 3;

  static ShotShape? next(Drill drill, String sessionId, int shotIndex) {
    if (!drill.shape) return null;
    if (drill.mode == TargetMode.ladder) return ladder[shotIndex % ladder.length];
    var run = 0;
    ShotShape? previous;
    ShotShape? current;
    for (var i = 0; i <= shotIndex; i++) {
      current = _coin(sessionId, i) ? ShotShape.fade : ShotShape.draw;
      if (current == previous && run >= maxRun) {
        current = current == ShotShape.fade ? ShotShape.draw : ShotShape.fade;
      }
      run = current == previous ? run + 1 : 1;
      previous = current;
    }
    return current;
  }

  /// FNV-1a over the session id and shot number: stable on every platform,
  /// unlike String.hashCode.
  static bool _coin(String sessionId, int index) {
    var h = 0x811c9dc5;
    for (final c in '$sessionId#$index'.codeUnits) {
      h ^= c;
      h = (h * 0x01000193) & 0xffffffff;
    }
    h ^= h >> 13;
    return (h & 1) == 0;
  }
}
