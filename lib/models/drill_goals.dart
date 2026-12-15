import 'drill.dart';

/// Practice goals per drill. These are provisional: change them here to
/// change what counts as "below goal" in Stats and Suggest practice.
class DrillGoals {
  const DrillGoals._();

  /// Default goal for Hit/Miss drills: 75% of shots succeed.
  static const double defaultSuccess = 0.75;

  /// Drills with their own goal.
  static const Map<String, double> successOverrides = <String, double>{
    // 2-3 m putts: you make roughly 30-40% on the course, so 75% would
    // flag this drill as "below goal" forever.
    'putt_pressure': 0.40,
  };

  static double successGoal(String drillId) =>
      successOverrides[drillId] ?? defaultSuccess;

  /// Chipping, putting and carry drills: average distance (leave, or
  /// carry error) at or below the drill tolerance.
  static double distanceGoal(Drill drill) => drill.tolerance;
}
