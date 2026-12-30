import '../models/club.dart';
import '../models/drill.dart';
import '../models/drill_goals.dart';
import '../models/drill_levels.dart';
import '../models/practice_session.dart';
import '../models/practice_shot.dart';
import '../models/shot_shape.dart';

class DrillStats {
  final String drillId;
  final int sessions, shots, measured, outcomes, contactErrors;
  final double? successRate, meanErrorMeters, meanLeaveMeters;
  final DateTime? lastPractised;
  const DrillStats({
    required this.drillId,
    required this.sessions,
    required this.shots,
    required this.measured,
    required this.contactErrors,
    this.outcomes = 0,
    this.successRate,
    this.meanErrorMeters,
    this.meanLeaveMeters,
    this.lastPractised,
  });
  bool get enoughData => shots >= PracticeStats.minShots;
}

enum Trend { improving, stable, declining, insufficient }

class SessionPoint {
  final DateTime date;
  final double value;
  final int shots;
  const SessionPoint(this.date, this.value, this.shots);
}

class TrendResult {
  final Trend trend;
  final String detail;

  /// The two block values (null when there is no trend). For measured
  /// drills metres (lower is better), otherwise a share 0..1.
  final double? previous, recent;
  final bool measured;

  /// Why there is no trend: true when the drill was never practised.
  final bool neverPractised;

  const TrendResult(
    this.trend,
    this.detail, {
    this.previous,
    this.recent,
    this.measured = false,
    this.neverPractised = false,
  });
}

enum GoalKind { leave, carryError, success }

/// How a drill stands against its own goal. [gap] is 0 at or better than
/// goal, and grows the further the result is from the goal.
class GoalProgress {
  final double gap;
  final String metric;
  final String goal;
  final GoalKind kind;

  /// Current value and goal: metres for leave and carry error, a share
  /// 0..1 for success.
  final double value, target;
  const GoalProgress({
    required this.gap,
    required this.metric,
    required this.goal,
    required this.kind,
    required this.value,
    required this.target,
  });
  bool get belowGoal => gap > 0;
}

class DrillReport {
  final Drill drill;
  final DrillStats stats;
  final GoalProgress? progress;
  final TrendResult trend;
  final int? daysSincePractice;
  const DrillReport({
    required this.drill,
    required this.stats,
    required this.progress,
    required this.trend,
    required this.daysSincePractice,
  });
}

class PracticeStats {
  const PracticeStats._();

  /// Shots needed before a result is judged, and per block in a trend.
  static const int minShots = 12;

  /// A trend needs at least this change between the two blocks.
  static const double _successChange = 0.08; // 8 percentage points
  static const double _distanceChange = 0.10; // 10 percent

  static double _clamp(double v, double low, double high) =>
      v < low ? low : (v > high ? high : v);

  static bool _isMeasured(Drill d) =>
      d.measurement == MeasurementType.carry ||
      d.measurement == MeasurementType.proximity;

  static double _mean(Iterable<double> values) {
    var sum = 0.0;
    var n = 0;
    for (final v in values) {
      sum += v;
      n++;
    }
    return n == 0 ? 0.0 : sum / n;
  }

  static DrillStats forDrill(Iterable<PracticeSession> all, String drillId) {
    final sessions = all
        .where((s) => !s.deleted && s.drill.id == drillId)
        .toList();
    final shots = sessions.expand((s) => s.shots).toList();
    final drill = sessions.isEmpty ? null : sessions.first.drill;
    final outcomes = shots.where((s) => s.success != null).toList();
    final measured = shots.where((s) => s.measuredMeters != null).toList();
    double? error;
    double? leave;
    if (measured.isNotEmpty && drill != null) {
      if (drill.measurement == MeasurementType.carry) {
        error = _mean(
          measured.map((s) => (s.measuredMeters! - s.targetMeters).abs()),
        );
      } else if (drill.measurement == MeasurementType.proximity) {
        leave = _mean(measured.map((s) => s.measuredMeters!));
      }
    }
    final dates = sessions.map((s) => s.updatedAt).toList()..sort();
    return DrillStats(
      drillId: drillId,
      sessions: sessions.length,
      shots: shots.length,
      measured: measured.length,
      outcomes: outcomes.length,
      contactErrors: shots
          .where(
            (s) =>
                s.contact == Contact.fat ||
                s.contact == Contact.thin ||
                s.contact == Contact.heel,
          )
          .length,
      successRate: outcomes.isEmpty
          ? null
          : outcomes.where((s) => s.success == true).length / outcomes.length,
      meanErrorMeters: error,
      meanLeaveMeters: leave,
      lastPractised: dates.isEmpty ? null : dates.last,
    );
  }

  /// Result against the drill's own goal, or null when there is not enough
  /// data (fewer than [minShots] usable shots).
  static GoalProgress? progress(Drill drill, DrillStats s) {
    if (drill.measurement == MeasurementType.proximity) {
      final leave = s.meanLeaveMeters;
      if (leave == null || s.measured < minShots) return null;
      final goal = DrillGoals.distanceGoal(drill);
      return GoalProgress(
        gap: _clamp(leave / goal - 1.0, 0.0, 2.0),
        metric: 'Average leave ${leave.toStringAsFixed(1)} m',
        goal: 'Goal: ${goal.toStringAsFixed(1)} m or less',
        kind: GoalKind.leave,
        value: leave,
        target: goal,
      );
    }
    if (drill.measurement == MeasurementType.carry) {
      final error = s.meanErrorMeters;
      if (error == null || s.measured < minShots) return null;
      final goal = DrillGoals.distanceGoal(drill);
      return GoalProgress(
        gap: _clamp(error / goal - 1.0, 0.0, 2.0),
        metric: 'Average carry error ${error.toStringAsFixed(1)} m',
        goal: 'Goal: ${goal.toStringAsFixed(1)} m or less',
        kind: GoalKind.carryError,
        value: error,
        target: goal,
      );
    }
    final rate = s.successRate;
    if (rate == null || s.outcomes < minShots) return null;
    final goal = DrillGoals.successGoal(drill.id);
    return GoalProgress(
      gap: _clamp((goal - rate) / goal, 0.0, 1.0),
      metric: 'Success ${(rate * 100).round()}%',
      goal: 'Goal: ${(goal * 100).round()}% or more',
      kind: GoalKind.success,
      value: rate,
      target: goal,
    );
  }

  // --------------------------------------------------------------- levels

  /// Stars (0-3) for a built-in drill at the current handicap; null for own
  /// drills or with too few shots.
  static int? level(Drill drill, Iterable<PracticeSession> all) {
    if (!DrillLevels.has(drill.id)) return null;
    final p = progress(drill, forDrill(all, drill.id));
    if (p == null) return null;
    return DrillLevels.stars(drill.id, p.value, DrillGoals.handicap);
  }

  /// The new level when session [sessionId] raised it; otherwise null.
  static int? newLevel(
      Drill drill, Iterable<PracticeSession> all, String sessionId) {
    final after = level(drill, all);
    if (after == null || after == 0) return null;
    final before = level(drill, all.where((s) => s.id != sessionId));
    return before == null || after > before ? after : null;
  }

  // ---------------------------------------------------------------- trend

  static bool _sameSettings(Drill a, Drill b) =>
      a.measurement == b.measurement &&
      a.mode == b.mode &&
      a.minDistance == b.minDistance &&
      a.maxDistance == b.maxDistance &&
      a.tolerance == b.tolerance;

  static List<PracticeShot> _usableShots(PracticeSession s, Drill drill) {
    final measured = _isMeasured(drill);
    return s.shots
        .where((x) => measured ? x.measuredMeters != null : x.success != null)
        .toList();
  }

  static double? _windowValue(List<PracticeSession> sessions, Drill drill) {
    final shots = sessions.expand((s) => _usableShots(s, drill)).toList();
    if (shots.isEmpty) return null;
    if (drill.measurement == MeasurementType.proximity) {
      return _mean(shots.map((s) => s.measuredMeters!));
    }
    if (drill.measurement == MeasurementType.carry) {
      return _mean(
        shots.map((s) => (s.measuredMeters! - s.targetMeters).abs()),
      );
    }
    return shots.where((s) => s.success == true).length / shots.length;
  }

  /// Compares the latest block of finished sessions with the block before
  /// it. Each block needs at least [minShots] usable shots, and only
  /// sessions with the same drill settings are compared.
  static TrendResult trendFor(Iterable<PracticeSession> all, String drillId) {
    final sessions =
        all
            .where(
              (s) =>
                  !s.deleted &&
                  s.status == SessionStatus.completed &&
                  s.drill.id == drillId,
            )
            .toList()
          ..sort((a, b) => a.updatedAt.compareTo(b.updatedAt));
    if (sessions.isEmpty) {
      return const TrendResult(
        Trend.insufficient,
        'Not practised yet',
        neverPractised: true,
      );
    }
    final drill = sessions.last.drill;
    final comparable = sessions
        .where((s) => _sameSettings(s.drill, drill))
        .toList();

    final recent = <PracticeSession>[];
    final previous = <PracticeSession>[];
    var recentCount = 0;
    var previousCount = 0;
    for (final s in comparable.reversed) {
      final n = _usableShots(s, drill).length;
      if (recentCount < minShots) {
        recent.add(s);
        recentCount += n;
      } else if (previousCount < minShots) {
        previous.add(s);
        previousCount += n;
      } else {
        break;
      }
    }
    if (recentCount < minShots || previousCount < minShots) {
      return TrendResult(
        Trend.insufficient,
        'Needs two blocks of $minShots+ shots',
      );
    }
    final recentValue = _windowValue(recent, drill);
    final previousValue = _windowValue(previous, drill);
    if (recentValue == null || previousValue == null) {
      return const TrendResult(Trend.insufficient, 'Not enough data');
    }

    if (_isMeasured(drill)) {
      // Lower is better (leave, or carry error).
      final double change;
      if (previousValue <= 0) {
        change = recentValue > 0.1 ? 1.0 : 0.0;
      } else {
        change = (recentValue - previousValue) / previousValue;
      }
      final Trend trend;
      if (change <= -_distanceChange) {
        trend = Trend.improving;
      } else if (change >= _distanceChange) {
        trend = Trend.declining;
      } else {
        trend = Trend.stable;
      }
      return TrendResult(
        trend,
        '${previousValue.toStringAsFixed(1)} m \u2192 '
        '${recentValue.toStringAsFixed(1)} m',
        previous: previousValue,
        recent: recentValue,
        measured: true,
      );
    }

    // Higher is better (share of successful shots).
    final diff = recentValue - previousValue;
    final Trend trend;
    if (diff >= _successChange) {
      trend = Trend.improving;
    } else if (diff <= -_successChange) {
      trend = Trend.declining;
    } else {
      trend = Trend.stable;
    }
    return TrendResult(
      trend,
      '${(previousValue * 100).round()}% \u2192 '
      '${(recentValue * 100).round()}%',
      previous: previousValue,
      recent: recentValue,
    );
  }

  /// One value per finished session, oldest first, for the progress chart:
  /// average leave or carry error in metres, or success share 0..1.
  /// Sessions without usable shots are skipped.
  static List<SessionPoint> sessionPoints(
    Iterable<PracticeSession> all,
    String drillId,
  ) {
    final sessions =
        all.where((s) => s.isFinished && s.drill.id == drillId).toList()
          ..sort((a, b) => a.startedAt.compareTo(b.startedAt));
    final points = <SessionPoint>[];
    for (final s in sessions) {
      final value = _windowValue([s], s.drill);
      if (value == null) continue;
      points.add(
        SessionPoint(s.startedAt, value, _usableShots(s, s.drill).length),
      );
    }
    return points;
  }

  // --------------------------------------------------------------- report

  /// One report per drill with at least one finished session, ordered by
  /// practice area. Finished sessions only.
  static List<DrillReport> reports(
    Iterable<PracticeSession> all, {
    DateTime? now,
  }) {
    final today = now ?? DateTime.now().toUtc();
    final completed = all
        .where((s) => !s.deleted && s.status == SessionStatus.completed)
        .toList();
    final latestById = <String, PracticeSession>{};
    for (final s in completed) {
      final current = latestById[s.drill.id];
      if (current == null || s.updatedAt.isAfter(current.updatedAt)) {
        latestById[s.drill.id] = s;
      }
    }
    final result = <DrillReport>[];
    for (final entry in latestById.entries) {
      final drill = entry.value.drill;
      final stats = forDrill(completed, entry.key);
      final last = stats.lastPractised;
      result.add(
        DrillReport(
          drill: drill,
          stats: stats,
          progress: progress(drill, stats),
          trend: trendFor(completed, entry.key),
          daysSincePractice: last == null
              ? null
              : today.difference(last).inDays,
        ),
      );
    }
    result.sort((a, b) {
      final byArea = a.drill.area.index.compareTo(b.drill.area.index);
      return byArea != 0 ? byArea : a.drill.id.compareTo(b.drill.id);
    });
    return result;
  }

  static String insight(DrillStats s, MeasurementType type) {
    if (s.shots == 0) return 'Not practised yet';
    if (!s.enoughData) {
      return 'Collect at least 12 shots before judging performance';
    }
    if (type == MeasurementType.proximity && s.meanLeaveMeters != null) {
      return 'Average leave: ${s.meanLeaveMeters!.toStringAsFixed(1)} m';
    }
    if (type == MeasurementType.carry && s.meanErrorMeters != null) {
      return 'Average carry error: ${s.meanErrorMeters!.toStringAsFixed(1)} m';
    }
    if (s.successRate != null) {
      return 'Success: ${(s.successRate! * 100).round()}%';
    }
    return 'Record measured outcomes to see progress';
  }
}

/// Average carry per club, from shots in carry drills. Shown under the club
/// buttons, like the club distances in strokes_gained.
class ClubCarry {
  /// Clubs with at least [minShots] measured carries, rounded to whole meters.
  static Map<String, int> of(
    Iterable<PracticeSession> sessions, {
    int minShots = 3,
  }) {
    final totals = <String, List<double>>{};
    for (final s in sessions) {
      if (s.deleted || s.drill.measurement != MeasurementType.carry) continue;
      for (final shot in s.shots) {
        final m = shot.measuredMeters;
        if (m == null) continue;
        totals.putIfAbsent(shot.clubId, () => []).add(m);
      }
    }
    return {
      for (final e in totals.entries)
        if (e.value.length >= minShots)
          e.key: (e.value.reduce((a, b) => a + b) / e.value.length).round(),
    };
  }
}

/// Results with one club in one drill.
class ClubResult {
  ClubResult();
  int shots = 0, hits = 0, measured = 0;
  double _missSum = 0;

  /// Average distance from the target for carry drills, else null.
  double? get averageMiss => measured == 0 ? null : _missSum / measured;
}

/// Results per club for one drill, in bag order (long to short). For
/// driver, woods, irons and wedges: there a drill is often played with
/// more than one club.
class ClubStats {
  const ClubStats._();

  static bool appliesTo(Drill d) =>
      d.area == PracticeArea.driver ||
      d.area == PracticeArea.woods ||
      d.area == PracticeArea.longIrons ||
      d.area == PracticeArea.wedges;

  /// [sessions] are the drill's finished sessions.
  static Map<String, ClubResult> of(
      Iterable<PracticeSession> sessions, String drillId) {
    final raw = <String, ClubResult>{};
    for (final s in sessions) {
      if (s.deleted || s.drill.id != drillId) continue;
      final carry = s.drill.measurement == MeasurementType.carry;
      for (final x in s.shots) {
        final r = raw.putIfAbsent(x.clubId, ClubResult.new);
        r.shots++;
        if (x.success == true) r.hits++;
        final m = x.measuredMeters;
        if (carry && m != null) {
          r.measured++;
          r._missSum += (m - x.targetMeters).abs();
        }
      }
    }
    return {
      for (final id in [
        ...GolfClubs.catalog,
        ...raw.keys.where((k) => !GolfClubs.catalog.contains(k)),
      ])
        if (raw[id] != null) id: raw[id]!,
    };
  }
}

/// Hits and misses for one called shape.
class ShapeResult {
  ShapeResult();
  int shots = 0, hits = 0;
  final Map<ShapeMiss, int> misses = {};

  double get rate => shots == 0 ? 0 : hits / shots;

  /// The miss type seen most often, or null without typed misses.
  ShapeMiss? get mostCommonMiss {
    ShapeMiss? best;
    for (final m in ShapeMiss.values) {
      final n = misses[m] ?? 0;
      if (n > 0 && (best == null || n > misses[best]!)) best = m;
    }
    return best;
  }
}

/// Results per called shape for a shape drill, in ladder order.
class ShapeStats {
  const ShapeStats._();

  static Map<ShotShape, ShapeResult> of(
      Iterable<PracticeSession> all, String drillId) {
    final raw = <ShotShape, ShapeResult>{};
    for (final s in all) {
      if (s.deleted || s.drill.id != drillId) continue;
      for (final x in s.shots) {
        final shape = x.shape;
        if (shape == null || x.success == null) continue;
        final r = raw.putIfAbsent(shape, ShapeResult.new);
        r.shots++;
        if (x.success!) {
          r.hits++;
        } else if (x.shapeMiss != null) {
          r.misses[x.shapeMiss!] = (r.misses[x.shapeMiss!] ?? 0) + 1;
        }
      }
    }
    return {
      for (final shape in ShotShape.values)
        if (raw[shape] != null) shape: raw[shape]!,
    };
  }
}
