import 'package:flutter_test/flutter_test.dart';
import 'package:golf_practice/models/drill.dart';
import 'package:golf_practice/models/drill_catalog.dart';
import 'package:golf_practice/models/drill_goals.dart';
import 'package:golf_practice/models/drill_levels.dart';
import 'package:golf_practice/models/practice_session.dart';
import 'package:golf_practice/models/practice_shot.dart';
import 'package:golf_practice/services/practice_stats.dart';

PracticeSession _session(
  String id,
  Drill drill,
  List<PracticeShot> shots,
  int day, {
  SessionStatus status = SessionStatus.completed,
  bool deleted = false,
}) {
  final at = DateTime.utc(2026, 12, 1).add(Duration(days: day));
  return PracticeSession(
    id: id,
    drill: drill,
    startedAt: at,
    updatedAt: at,
    completedAt: status == SessionStatus.completed ? at : null,
    status: status,
    deleted: deleted,
    shots: shots,
  );
}

List<PracticeShot> _successShots(int hits, int total, String prefix) {
  return List<PracticeShot>.generate(
    total,
    (i) => PracticeShot(
      id: '$prefix$i',
      index: i,
      clubId: 'D',
      targetMeters: 205,
      success: i < hits,
    ),
  );
}

List<PracticeShot> _leaveShots(double leave, int total, String prefix) {
  return List<PracticeShot>.generate(
    total,
    (i) => PracticeShot(
      id: '$prefix$i',
      index: i,
      clubId: 'PW',
      targetMeters: 25,
      measuredMeters: leave,
      success: leave <= 3.0,
    ),
  );
}

void main() {
  final driver = DrillCatalog.byId('driver_corridor');
  final chip = DrillCatalog.byId('chip_25m');

  test('success rate going up is an improving trend', () {
    final sessions = <PracticeSession>[
      _session('a', driver, _successShots(6, 12, 'a'), 0),
      _session('b', driver, _successShots(10, 12, 'b'), 1),
    ];
    final result = PracticeStats.trendFor(sessions, driver.id);
    expect(result.trend, Trend.improving);
    expect(result.detail, contains('50%'));
    expect(result.detail, contains('83%'));
  });

  test('success rate going down is a declining trend', () {
    final sessions = <PracticeSession>[
      _session('a', driver, _successShots(10, 12, 'a'), 0),
      _session('b', driver, _successShots(6, 12, 'b'), 1),
    ];
    expect(PracticeStats.trendFor(sessions, driver.id).trend, Trend.declining);
  });

  test('a small change is stable', () {
    final sessions = <PracticeSession>[
      _session('a', driver, _successShots(9, 12, 'a'), 0),
      _session('b', driver, _successShots(9, 12, 'b'), 1),
    ];
    expect(PracticeStats.trendFor(sessions, driver.id).trend, Trend.stable);
  });

  test('one block of shots is not enough for a trend', () {
    final sessions = <PracticeSession>[
      _session('a', driver, _successShots(9, 12, 'a'), 0),
    ];
    expect(
      PracticeStats.trendFor(sessions, driver.id).trend,
      Trend.insufficient,
    );
  });

  test('fewer than 12 shots in a block is not enough', () {
    final sessions = <PracticeSession>[
      _session('a', driver, _successShots(9, 12, 'a'), 0),
      _session('b', driver, _successShots(5, 8, 'b'), 1),
    ];
    expect(
      PracticeStats.trendFor(sessions, driver.id).trend,
      Trend.insufficient,
    );
  });

  test('a shorter average leave is an improving trend', () {
    final sessions = <PracticeSession>[
      _session('a', chip, _leaveShots(4.0, 12, 'a'), 0),
      _session('b', chip, _leaveShots(3.0, 12, 'b'), 1),
    ];
    final result = PracticeStats.trendFor(sessions, chip.id);
    expect(result.trend, Trend.improving);
    expect(result.detail, contains('4.0 m'));
    expect(result.detail, contains('3.0 m'));
  });

  test('a longer average leave is a declining trend', () {
    final sessions = <PracticeSession>[
      _session('a', chip, _leaveShots(3.0, 12, 'a'), 0),
      _session('b', chip, _leaveShots(4.0, 12, 'b'), 1),
    ];
    expect(PracticeStats.trendFor(sessions, chip.id).trend, Trend.declining);
  });

  test('sessions with different drill settings are not compared', () {
    const looser = Drill(
      id: 'chip_25m',
      area: PracticeArea.chipping,
      measurement: MeasurementType.proximity,
      mode: TargetMode.fixed,
      minDistance: 25,
      maxDistance: 25,
      tolerance: 5,
      maxShots: 20,
    );
    final sessions = <PracticeSession>[
      _session('a', looser, _leaveShots(4.0, 12, 'a'), 0),
      _session('b', chip, _leaveShots(3.0, 12, 'b'), 1),
    ];
    expect(
      PracticeStats.trendFor(sessions, chip.id).trend,
      Trend.insufficient,
    );
  });

  test('deleted and unfinished sessions are ignored', () {
    final sessions = <PracticeSession>[
      _session('a', driver, _successShots(6, 12, 'a'), 0),
      _session('b', driver, _successShots(10, 12, 'b'), 1),
      _session('c', driver, _successShots(0, 12, 'c'), 5,
          status: SessionStatus.inProgress),
      _session('d', driver, _successShots(0, 12, 'd'), 6, deleted: true),
    ];
    expect(PracticeStats.trendFor(sessions, driver.id).trend, Trend.improving);
  });

  test('reports cover finished sessions only and carry goal progress', () {
    final now = DateTime.utc(2026, 12, 10);
    final sessions = <PracticeSession>[
      _session('a', chip, _leaveShots(4.2, 12, 'a'), 0),
      _session('b', driver, _successShots(3, 12, 'b'), 1,
          status: SessionStatus.inProgress),
    ];
    final reports = PracticeStats.reports(sessions, now: now);
    expect(reports.length, 1);
    final report = reports.single;
    expect(report.drill.id, 'chip_25m');
    expect(report.progress, isNotNull);
    expect(report.progress!.belowGoal, isTrue);
    expect(report.progress!.metric, contains('4.2'));
    expect(report.daysSincePractice, 9);
  });

  test('putting make goal follows the handicap: 5 of 12 is enough at HCP 36, not at scratch', () {
    final putt = DrillCatalog.byId('putt_pressure');
    final shots = List<PracticeShot>.generate(
      12,
      (i) => PracticeShot(
        id: 'p$i',
        index: i,
        clubId: 'P',
        targetMeters: 2.5,
        success: i < 5,
      ),
    );
    final stats = PracticeStats.forDrill(
      <PracticeSession>[_session('p', putt, shots, 0)],
      putt.id,
    );
    final progress = PracticeStats.progress(putt, stats);
    expect(progress, isNotNull);
    expect(progress!.belowGoal, isFalse);
    final goal = DrillLevels.goal('putt_pressure', DrillLevels.defaultHandicap)!;
    expect(progress.goal, contains('${(goal * 100).round()}%'));

    DrillGoals.handicap = 0;
    addTearDown(() => DrillGoals.handicap = DrillLevels.defaultHandicap);
    expect(PracticeStats.progress(putt, stats)!.belowGoal, isTrue);
  });

  test('progress needs 12 usable shots', () {
    final stats = PracticeStats.forDrill(
      <PracticeSession>[
        _session('a', chip, _leaveShots(4.0, 8, 'a'), 0),
      ],
      chip.id,
    );
    expect(PracticeStats.progress(chip, stats), isNull);
  });
}
