import 'drill.dart';

/// Practice goals per drill. The built-in goals are provisional; the player
/// can set an own goal per drill (Drills → drill → Goal), which wins.
class DrillGoals {
  const DrillGoals._();

  /// Default goal for Hit/Miss drills: 75% of shots succeed.
  static const double defaultSuccess = 0.75;

  /// Drills with their own built-in goal.
  static const Map<String, double> successOverrides = <String, double>{
    // 2-3 m putts: you make roughly 30-40% on the course, so 75% would
    // flag this drill as "below goal" forever.
    'putt_pressure': 0.40,
  };

  /// Goals the player set: a share 0..1 for Hit/Miss drills, metres for
  /// measured drills. Filled by GoalStore at start-up.
  static final Map<String, double> custom = <String, double>{};

  static double successGoal(String drillId) =>
      custom[drillId] ?? successOverrides[drillId] ?? defaultSuccess;

  /// Chipping, putting and carry drills: average distance (leave, or
  /// carry error) at or below this goal. Defaults to the drill tolerance.
  static double distanceGoal(Drill drill) =>
      custom[drill.id] ?? drill.tolerance;

  /// The goal that applies to [drill], in its own unit.
  static double goalFor(Drill drill) =>
      drill.isMeasured ? distanceGoal(drill) : successGoal(drill.id);

  static bool hasCustom(String drillId) => custom.containsKey(drillId);
}
