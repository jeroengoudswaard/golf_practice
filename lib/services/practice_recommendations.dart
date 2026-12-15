import '../models/drill.dart';
import '../models/drill_catalog.dart';
import '../models/practice_session.dart';
import 'practice_stats.dart';

class PracticeRecommendation {
  final Drill drill;
  final String reason;
  final String evidence;
  final double priority;

  /// True when the drill has enough data and is below its own goal.
  final bool belowGoal;

  const PracticeRecommendation(
    this.drill,
    this.reason,
    this.evidence,
    this.priority, {
    this.belowGoal = false,
  });
}

/// Transparent rules. Each drill is judged against its own goal; raw
/// success percentages of different drills are never compared.
class PracticeRecommendations {
  const PracticeRecommendations._();

  static double _clamp(double value, double low, double high) {
    if (value < low) return low;
    if (value > high) return high;
    return value;
  }

  /// All drills, best candidate first.
  static List<PracticeRecommendation> rank(
    List<PracticeSession> sessions, {
    DateTime? now,
  }) {
    final today = now ?? DateTime.now().toUtc();
    final scored = <PracticeRecommendation>[];

    for (final drill in DrillCatalog.drills) {
      final relevant = sessions
          .where((s) =>
              !s.deleted &&
              s.status == SessionStatus.completed &&
              s.drill.id == drill.id)
          .toList()
        ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

      final stats = PracticeStats.forDrill(relevant, drill.id);

      if (stats.shots < PracticeStats.minShots) {
        final missing = PracticeStats.minShots - stats.shots;
        final double bonus = relevant.isEmpty ? 8.0 : 0.0;
        scored.add(PracticeRecommendation(
          drill,
          'Build a baseline',
          '$missing more shots needed for a useful comparison',
          35.0 + bonus,
        ));
        continue;
      }

      final int age = today.difference(relevant.first.updatedAt).inDays;
      final double overdue = age > 0 ? _clamp(age * 1.2, 0.0, 20.0) : 0.0;

      final bool measured = drill.measurement == MeasurementType.carry ||
          drill.measurement == MeasurementType.proximity;
      if (measured && stats.measured < PracticeStats.minShots) {
        scored.add(PracticeRecommendation(
          drill,
          'Measure your results',
          'Only ${stats.measured} measured shots; log distances for '
              'useful statistics',
          42.0 + overdue,
        ));
        continue;
      }

      final progress = PracticeStats.progress(drill, stats);
      if (progress == null) {
        scored.add(PracticeRecommendation(
          drill,
          'Build a baseline',
          'Not enough recorded results yet',
          35.0,
        ));
        continue;
      }

      final double errorRate =
          stats.shots == 0 ? 0.0 : stats.contactErrors / stats.shots;
      final double priority =
          10.0 + progress.gap * 25.0 + overdue + errorRate * 15.0;

      final String reason;
      if (progress.belowGoal) {
        reason = 'Below your drill goal';
      } else if (age >= 7) {
        reason = 'Not practised recently';
      } else {
        reason = 'Maintain this skill';
      }

      scored.add(PracticeRecommendation(
        drill,
        reason,
        '${progress.metric} \u00b7 ${progress.goal} \u00b7 '
            '${stats.shots} shots \u00b7 $age days since practice',
        priority,
        belowGoal: progress.belowGoal,
      ));
    }

    // Deterministic tie-break so results are stable.
    scored.sort((a, b) {
      final cmp = b.priority.compareTo(a.priority);
      return cmp != 0 ? cmp : a.drill.id.compareTo(b.drill.id);
    });
    return scored;
  }

  static PracticeRecommendation choose(
    List<PracticeSession> sessions, {
    DateTime? now,
  }) =>
      rank(sessions, now: now).first;
}
