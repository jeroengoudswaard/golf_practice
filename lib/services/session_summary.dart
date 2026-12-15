import '../models/drill.dart';
import '../models/practice_session.dart';

/// The result of one session in a few numbers.
class SessionSummary {
  const SessionSummary({
    required this.shots,
    required this.hits,
    required this.mishits,
    this.averageLeave,
    this.averageMiss,
    this.duration,
    this.clubs = const [],
  });

  final int shots, hits, mishits;

  /// Proximity drills: average distance from the hole (m).
  final double? averageLeave;

  /// Carry drills: average distance off the target (m).
  final double? averageMiss;

  /// From start to finish (finished sessions only).
  final Duration? duration;

  /// Clubs used, in order of first use.
  final List<String> clubs;

  double? get hitRate => shots == 0 ? null : hits / shots;

  static SessionSummary of(PracticeSession s) {
    final measured = s.shots.where((x) => x.measuredMeters != null).toList();
    double? avg(Iterable<double> v) =>
        v.isEmpty ? null : v.reduce((a, b) => a + b) / v.length;
    final clubs = <String>[];
    for (final x in s.shots) {
      if (!clubs.contains(x.clubId)) clubs.add(x.clubId);
    }
    final end = s.completedAt;
    return SessionSummary(
      shots: s.shots.length,
      hits: s.shots.where((x) => x.success == true).length,
      mishits: s.shots.where((x) => x.isMishit).length,
      averageLeave: s.drill.measurement == MeasurementType.proximity
          ? avg(measured.map((x) => x.measuredMeters!))
          : null,
      averageMiss: s.drill.measurement == MeasurementType.carry
          ? avg(measured.map((x) => (x.measuredMeters! - x.targetMeters).abs()))
          : null,
      duration: end?.difference(s.startedAt),
      clubs: clubs,
    );
  }
}
