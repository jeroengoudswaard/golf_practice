import '../models/drill.dart';
import '../models/drill_catalog.dart';
import '../models/practice_session.dart';
import 'practice_stats.dart';
import 'sg_profile.dart';

/// Why a drill is suggested. The UI words it in the chosen language.
enum RecommendationKind { baseline, measure, belowGoal, notRecent, maintain }

class PracticeRecommendation {
  final Drill drill;
  final String reason;
  final String evidence;
  final double priority;

  /// True when the drill has enough data and is below its own goal.
  final bool belowGoal;

  final RecommendationKind kind;
  final int shots;
  final int measuredShots;
  final int? daysSincePractice;
  final GoalProgress? progress;

  /// Strokes gained per round on the course for this drill's category
  /// (from strokes_gained), when that link is available and costs strokes.
  final double? sgPerRound;

  const PracticeRecommendation(
    this.drill,
    this.reason,
    this.evidence,
    this.priority, {
    this.belowGoal = false,
    this.kind = RecommendationKind.maintain,
    this.shots = 0,
    this.measuredShots = 0,
    this.daysSincePractice,
    this.progress,
    this.sgPerRound,
  });

  int get missingShots =>
      shots >= PracticeStats.minShots ? 0 : PracticeStats.minShots - shots;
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
  ///
  /// [drills] defaults to the built-in catalogue; pass the custom drills too.
  /// With an [sg] profile, drills in a category that costs strokes on the
  /// course get extra priority (at most 15 points).
  static List<PracticeRecommendation> rank(
    List<PracticeSession> sessions, {
    DateTime? now,
    List<Drill>? drills,
    SgProfile? sg,
  }) {
    final today = now ?? DateTime.now().toUtc();
    final scored = <PracticeRecommendation>[];

    for (final drill in drills ?? DrillCatalog.drills) {
      final double? sgLoss = sg?.lossFor(drill.area);
      final double sgBonus =
          sgLoss == null ? 0.0 : _clamp(-sgLoss * 5.0, 0.0, 15.0);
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
          35.0 + bonus + sgBonus,
          kind: RecommendationKind.baseline,
          shots: stats.shots,
          measuredShots: stats.measured,
          sgPerRound: sgLoss,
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
          42.0 + overdue + sgBonus,
          kind: RecommendationKind.measure,
          shots: stats.shots,
          measuredShots: stats.measured,
          daysSincePractice: age,
          sgPerRound: sgLoss,
        ));
        continue;
      }

      final progress = PracticeStats.progress(drill, stats);
      if (progress == null) {
        scored.add(PracticeRecommendation(
          drill,
          'Build a baseline',
          'Not enough recorded results yet',
          35.0 + sgBonus,
          kind: RecommendationKind.baseline,
          shots: stats.shots,
          measuredShots: stats.measured,
          sgPerRound: sgLoss,
        ));
        continue;
      }

      final double errorRate =
          stats.shots == 0 ? 0.0 : stats.contactErrors / stats.shots;
      final double priority =
          10.0 + progress.gap * 25.0 + overdue + errorRate * 15.0 + sgBonus;

      final String reason;
      final RecommendationKind kind;
      if (progress.belowGoal) {
        reason = 'Below your drill goal';
        kind = RecommendationKind.belowGoal;
      } else if (age >= 7) {
        reason = 'Not practised recently';
        kind = RecommendationKind.notRecent;
      } else {
        reason = 'Maintain this skill';
        kind = RecommendationKind.maintain;
      }

      scored.add(PracticeRecommendation(
        drill,
        reason,
        '${progress.metric} \u00b7 ${progress.goal} \u00b7 '
            '${stats.shots} shots \u00b7 $age days since practice',
        priority,
        belowGoal: progress.belowGoal,
        kind: kind,
        shots: stats.shots,
        measuredShots: stats.measured,
        daysSincePractice: age,
        progress: progress,
        sgPerRound: sgLoss,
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
    List<Drill>? drills,
    SgProfile? sg,
  }) =>
      rank(sessions, now: now, drills: drills, sg: sg).first;
}
