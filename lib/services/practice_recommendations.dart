import '../models/drill.dart';
import '../models/drill_catalog.dart';
import '../models/practice_session.dart';
import 'practice_stats.dart';

class PracticeRecommendation {
  final Drill drill;
  final String reason;
  final String evidence;
  final double priority;
  const PracticeRecommendation(
      this.drill, this.reason, this.evidence, this.priority);
}

class PracticeRecommendations {
  static double _clamp(double v, double low, double high) =>
      v < low ? low : (v > high ? high : v);

  static PracticeRecommendation choose(List<PracticeSession> sessions,
      {DateTime? now}) {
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

      if (stats.shots < 12) {
        final double bonus = relevant.isEmpty ? 8.0 : 0.0;
        scored.add(PracticeRecommendation(
            drill,
            'Build a baseline',
            '${12 - stats.shots} more shots needed for a useful comparison',
            35.0 + bonus));
        continue;
      }

      final int age = today.difference(relevant.first.updatedAt).inDays;
      final double overdue = age > 0 ? _clamp(age * 1.2, 0.0, 20.0) : 0.0;
      final bool measured = drill.measurement == MeasurementType.carry ||
          drill.measurement == MeasurementType.proximity;

      if (measured && stats.measured < 12) {
        scored.add(PracticeRecommendation(
            drill,
            'Measure your results',
            'Only ${stats.measured} measured shots; log distances for useful statistics',
            42.0 + overdue));
        continue;
      }

      final double gap;
      final String metric;
      switch (drill.measurement) {
        case MeasurementType.proximity:
          final leave = stats.meanLeaveMeters ?? drill.tolerance;
          gap = _clamp(leave / drill.tolerance - 1.0, 0.0, 2.0);
          metric = 'Average leave ${leave.toStringAsFixed(1)} m; '
              'target ${drill.tolerance.toStringAsFixed(1)} m';
          break;
        case MeasurementType.carry:
          final error = stats.meanErrorMeters ?? drill.tolerance;
          gap = _clamp(error / drill.tolerance - 1.0, 0.0, 2.0);
          metric = 'Average carry error ${error.toStringAsFixed(1)} m; '
              'target ${drill.tolerance.toStringAsFixed(1)} m';
          break;
        case MeasurementType.success:
        case MeasurementType.make:
          final rate = stats.successRate ?? 0.75;
          gap = _clamp((0.75 - rate) / 0.75, 0.0, 1.0);
          metric = 'Success ${(rate * 100).round()}%; practice target 75%';
          break;
      }

      final double errorRate =
          stats.shots == 0 ? 0.0 : stats.contactErrors / stats.shots;
      final double priority = 10.0 + gap * 25.0 + overdue + errorRate * 15.0;
      final String reason = gap > 0
          ? 'Below your drill target'
          : (age >= 7 ? 'Not practised recently' : 'Maintain this skill');

      scored.add(PracticeRecommendation(
          drill,
          reason,
          '$metric \u00b7 ${stats.shots} shots \u00b7 $age days since practice',
          priority));
    }

    scored.sort((a, b) {
      final cmp = b.priority.compareTo(a.priority);
      return cmp != 0 ? cmp : a.drill.id.compareTo(b.drill.id);
    });
    return scored.first;
  }
}