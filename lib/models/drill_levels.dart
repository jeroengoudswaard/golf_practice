/// Targets for a drill at scratch (HCP 0) and at HCP 36. In between, and
/// beyond, the target follows the handicap in a straight line.
class LevelSpec {
  const LevelSpec(this.scratch, this.hcp36);

  /// Hit rate 0..1, or an average distance in metres (leave or carry error).
  final double scratch, hcp36;

  /// Distances: smaller is better. Hit rates: larger is better.
  bool get lowerIsBetter => hcp36 > scratch;
}

/// Levels per built-in drill, based on the player's handicap:
/// ★ normal for your handicap, ★★ like four strokes better,
/// ★★★ like eight strokes better. Own drills have no levels.
class DrillLevels {
  const DrillLevels._();

  /// Used until the player sets a handicap.
  static const double defaultHandicap = 36;

  /// Strokes better per extra star.
  static const double step = 4;

  static const double minHandicap = -10, maxHandicap = 54;

  /// Provisional values; tune them with real results.
  static const Map<String, LevelSpec> specs = {
    // Hit rate (share of shots).
    'driver_corridor': LevelSpec(0.75, 0.35),
    'driver_shape_call': LevelSpec(0.60, 0.15),
    'driver_shape_ladder': LevelSpec(0.50, 0.10),
    'driver_start_line': LevelSpec(0.70, 0.30),
    'woods_corridor': LevelSpec(0.70, 0.30),
    'woods_target': LevelSpec(0.55, 0.15),
    'irons_gate': LevelSpec(0.65, 0.20),
    'irons_shape_call': LevelSpec(0.65, 0.20),
    'wedge_three': LevelSpec(0.60, 0.20),
    'putt_pressure': LevelSpec(0.70, 0.30),
    // Average carry error (m).
    'woods_carry': LevelSpec(7, 18),
    'irons_carry': LevelSpec(5, 14),
    'wedge_random': LevelSpec(3.5, 10),
    'wedge_ladder': LevelSpec(3.5, 10),
    // Average distance left to the hole (m).
    'chip_25m': LevelSpec(1.2, 4.0),
    'chip_landing': LevelSpec(1.2, 3.5),
    'chip_slope': LevelSpec(1.5, 4.5),
    'putt_lag': LevelSpec(0.6, 1.8),
    'putt_random': LevelSpec(0.45, 1.3),
  };

  static bool has(String drillId) => specs.containsKey(drillId);

  static double valueAt(LevelSpec s, double handicap) {
    final h = handicap.clamp(minHandicap - 2 * step, maxHandicap).toDouble();
    final v = s.scratch + (s.hcp36 - s.scratch) * h / 36;
    return s.lowerIsBetter
        ? (v < s.scratch / 2 ? s.scratch / 2 : v)
        : v.clamp(0.02, 0.98).toDouble();
  }

  /// Targets for one, two and three stars, or null for own drills.
  static List<double>? targets(String drillId, double handicap) {
    final s = specs[drillId];
    if (s == null) return null;
    return [for (var i = 0; i < 3; i++) valueAt(s, handicap - i * step)];
  }

  /// 0 to 3 stars for [value], or null for own drills.
  static int? stars(String drillId, double value, double handicap) {
    final s = specs[drillId];
    final t = targets(drillId, handicap);
    if (s == null || t == null) return null;
    return t
        .where((x) => s.lowerIsBetter ? value <= x + 1e-9 : value >= x - 1e-9)
        .length;
  }

  /// The default goal: two stars.
  static double? goal(String drillId, double handicap) =>
      targets(drillId, handicap)?[1];

  /// "14,2", "8.5" or "+2" (a plus handicap, stored as -2). Null when it is
  /// not a handicap.
  static double? parseHandicap(String text) {
    var t = text.trim().replaceAll(',', '.');
    var sign = 1.0;
    if (t.startsWith('+')) {
      sign = -1;
      t = t.substring(1);
    }
    final v = double.tryParse(t);
    if (v == null || !v.isFinite) return null;
    final h = v * sign;
    if (h < minHandicap || h > maxHandicap) return null;
    return h;
  }
}
