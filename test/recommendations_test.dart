import 'package:flutter_test/flutter_test.dart';
import 'package:golf_practice/models/drill_catalog.dart';
import 'package:golf_practice/models/drill_levels.dart';
import 'package:golf_practice/models/practice_session.dart';
import 'package:golf_practice/models/practice_shot.dart';
import 'package:golf_practice/services/practice_recommendations.dart';

void main() {
  final now = DateTime.utc(2026, 12, 15);

  PracticeSession finished(String id, String drillId, List<PracticeShot> shots,
      {bool deleted = false}) {
    return PracticeSession(
      id: id,
      drill: DrillCatalog.byId(drillId),
      startedAt: now,
      updatedAt: now,
      completedAt: now,
      status: SessionStatus.completed,
      deleted: deleted,
      shots: shots,
    );
  }

  test('empty history gives baseline recommendation, not invented weakness',
      () {
    final rec = PracticeRecommendations.choose(<PracticeSession>[], now: now);
    expect(rec.reason, 'Build a baseline');
    expect(rec.evidence, contains('shots'));
    expect(rec.belowGoal, isFalse);
  });

  test('recommendation excludes deleted sessions', () {
    final s = finished(
      'x',
      'chip_25m',
      List<PracticeShot>.generate(
        15,
        (i) => PracticeShot(
          id: '$i',
          index: i,
          clubId: 'PW',
          targetMeters: 25,
          measuredMeters: 9,
        ),
      ),
      deleted: true,
    );
    final ranked = PracticeRecommendations.rank(<PracticeSession>[s], now: now);
    final chip = ranked.firstWhere((r) => r.drill.id == 'chip_25m');
    expect(chip.reason, 'Build a baseline');
  });

  test('missing measurements are identified rather than estimated', () {
    final s = finished(
      'w',
      'wedge_random',
      List<PracticeShot>.generate(
        15,
        (i) => PracticeShot(
          id: '$i',
          index: i,
          clubId: 'GW',
          targetMeters: 70,
          success: true,
        ),
      ),
    );
    final ranked = PracticeRecommendations.rank(<PracticeSession>[s], now: now);
    final wedge = ranked.firstWhere((r) => r.drill.id == 'wedge_random');
    expect(wedge.reason, 'Measure your results');
    expect(wedge.evidence, isNot(contains('NaN')));
  });

  test('chipping above its goal is flagged as below goal', () {
    final s = finished(
      'c',
      'chip_25m',
      List<PracticeShot>.generate(
        12,
        (i) => PracticeShot(
          id: '$i',
          index: i,
          clubId: 'PW',
          targetMeters: 25,
          measuredMeters: 4.2,
          success: false,
        ),
      ),
    );
    final ranked = PracticeRecommendations.rank(<PracticeSession>[s], now: now);
    final chip = ranked.firstWhere((r) => r.drill.id == 'chip_25m');
    expect(chip.belowGoal, isTrue);
    expect(chip.reason, 'Below your drill goal');
    expect(chip.evidence, contains('4.2'));
  });

  test('chipping at its goal is not flagged', () {
    final s = finished(
      'c',
      'chip_25m',
      List<PracticeShot>.generate(
        12,
        (i) => PracticeShot(
          id: '$i',
          index: i,
          clubId: 'PW',
          targetMeters: 25,
          measuredMeters: 2.5,
          success: true,
        ),
      ),
    );
    final ranked = PracticeRecommendations.rank(<PracticeSession>[s], now: now);
    final chip = ranked.firstWhere((r) => r.drill.id == 'chip_25m');
    expect(chip.belowGoal, isFalse);
  });

  test('putting make goal follows the handicap levels, not 75 percent', () {
    final s = finished(
      'p',
      'putt_pressure',
      List<PracticeShot>.generate(
        12,
        (i) => PracticeShot(
          id: '$i',
          index: i,
          clubId: 'P',
          targetMeters: 2.5,
          success: i < 5,
        ),
      ),
    );
    final ranked = PracticeRecommendations.rank(<PracticeSession>[s], now: now);
    final putt = ranked.firstWhere((r) => r.drill.id == 'putt_pressure');
    expect(putt.belowGoal, isFalse);
    final goal = DrillLevels.goal('putt_pressure', DrillLevels.defaultHandicap)!;
    expect(putt.evidence, contains('${(goal * 100).round()}%'));
  });

  test('choose() returns the first ranked item', () {
    final ranked = PracticeRecommendations.rank(<PracticeSession>[], now: now);
    final chosen = PracticeRecommendations.choose(<PracticeSession>[], now: now);
    expect(chosen.drill.id, ranked.first.drill.id);
    expect(ranked.length, DrillCatalog.drills.length);
  });
}
