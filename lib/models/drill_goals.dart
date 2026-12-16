import 'drill.dart';
import 'drill_levels.dart';

/// Practice goals per drill. The built-in goals are provisional; the player
/// can set an own goal per drill (Drills → drill → Goal), which wins.
class DrillGoals {
  const DrillGoals._();

  /// The player's handicap (or [DrillLevels.defaultHandicap]). Built-in
  /// drills take two stars for this handicap as their default goal.
  static double handicap = DrillLevels.defaultHandicap;

  /// Default goal for own Hit/Miss drills: 75% of shots succeed.
  static const double defaultSuccess = 0.75;

  /// Drills with their own built-in goal.
  /// (Built-in drills take their goal from DrillLevels.)
  static const Map<String, double> successOverrides = <String, double>{};

  /// Goals the player set: a share 0..1 for Hit/Miss drills, metres for
  /// measured drills. Filled by GoalStore at start-up.
  static final Map<String, double> custom = <String, double>{};

  static double successGoal(String drillId) =>
      custom[drillId] ??
      DrillLevels.goal(drillId, handicap) ??
      successOverrides[drillId] ??
      defaultSuccess;

  /// Chipping, putting and carry drills: average distance (leave, or
  /// carry error) at or below this goal. Defaults to the drill tolerance.
  static double distanceGoal(Drill drill) =>
      custom[drill.id] ?? DrillLevels.goal(drill.id, handicap) ?? drill.tolerance;

  /// The goal that applies to [drill], in its own unit.
  static double goalFor(Drill drill) =>
      drill.isMeasured ? distanceGoal(drill) : successGoal(drill.id);

  static bool hasCustom(String drillId) => custom.containsKey(drillId);
}
