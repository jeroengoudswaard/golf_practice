import 'package:flutter_test/flutter_test.dart';
import 'package:golf_practice/models/drill_catalog.dart';
import 'package:golf_practice/models/drill_goals.dart';
import 'package:golf_practice/models/drill_levels.dart';
import 'package:golf_practice/l10n/app_strings.dart';
import 'package:golf_practice/models/practice_session.dart';
import 'package:golf_practice/models/practice_shot.dart';
import 'package:golf_practice/services/practice_stats.dart';
import 'package:golf_practice/services/sg_profile.dart';

void main() {
  tearDown(() {
    DrillGoals.handicap = DrillLevels.defaultHandicap;
    DrillGoals.custom.clear();
  });

  test('every built-in drill has a level spec', () {
    for (final d in DrillCatalog.drills) {
      expect(DrillLevels.has(d.id), isTrue, reason: d.id);
    }
    expect(DrillLevels.has('custom_123'), isFalse);
  });

  test('targets move with the handicap: scratch and HCP 36 at the ends', () {
    final spec = DrillLevels.specs['driver_corridor']!;
    expect(DrillLevels.valueAt(spec, 0), closeTo(spec.scratch, 1e-9));
    expect(DrillLevels.valueAt(spec, 36), closeTo(spec.hcp36, 1e-9));
    final t14 = DrillLevels.targets('driver_corridor', 14)!;
    // One, two and three stars: harder each step (higher hit rate).
    expect(t14[0], lessThan(t14[1]));
    expect(t14[1], lessThan(t14[2]));
    // Two stars = practising like four strokes better.
    expect(t14[1], closeTo(DrillLevels.valueAt(spec, 10), 1e-9));
    expect(t14[2], closeTo(DrillLevels.valueAt(spec, 6), 1e-9));
  });

  test('distance drills: lower is better, targets shrink per star', () {
    final t = DrillLevels.targets('putt_lag', 20)!;
    expect(DrillLevels.specs['putt_lag']!.lowerIsBetter, isTrue);
    expect(t[0], greaterThan(t[1]));
    expect(t[1], greaterThan(t[2]));
  });

  test('values stay sensible for plus and very high handicaps', () {
    for (final id in DrillLevels.specs.keys) {
      for (final h in [-6.0, 0.0, 54.0]) {
        for (final v in DrillLevels.targets(id, h)!) {
          expect(v, greaterThan(0), reason: '$id $h');
          if (!DrillLevels.specs[id]!.lowerIsBetter) {
            expect(v, lessThan(1), reason: '$id $h');
          }
        }
      }
    }
  });

  test('stars count the targets reached', () {
    final t = DrillLevels.targets('driver_corridor', 14)!;
    expect(DrillLevels.stars('driver_corridor', t[0] - 0.01, 14), 0);
    expect(DrillLevels.stars('driver_corridor', t[0], 14), 1);
    expect(DrillLevels.stars('driver_corridor', t[1] + 0.001, 14), 2);
    expect(DrillLevels.stars('driver_corridor', 0.99, 14), 3);
    final p = DrillLevels.targets('putt_lag', 14)!;
    expect(DrillLevels.stars('putt_lag', p[2] - 0.01, 14), 3);
    expect(DrillLevels.stars('putt_lag', p[0] + 0.5, 14), 0);
    expect(DrillLevels.stars('custom_x', 0.5, 14), isNull);
  });

  test('the default goal is two stars for your handicap; own goal wins', () {
    DrillGoals.handicap = 14;
    final corridor = DrillCatalog.byId('driver_corridor');
    expect(DrillGoals.goalFor(corridor),
        closeTo(DrillLevels.targets('driver_corridor', 14)![1], 1e-9));
    final lag = DrillCatalog.byId('putt_lag');
    expect(DrillGoals.goalFor(lag),
        closeTo(DrillLevels.targets('putt_lag', 14)![1], 1e-9));
    DrillGoals.custom['driver_corridor'] = 0.9;
    expect(DrillGoals.goalFor(corridor), 0.9);
  });

  test('handicap text: comma, dot and plus handicaps', () {
    expect(DrillLevels.parseHandicap('14,2'), 14.2);
    expect(DrillLevels.parseHandicap(' 8.5 '), 8.5);
    expect(DrillLevels.parseHandicap('+2'), -2);
    expect(DrillLevels.parseHandicap('55'), isNull);
    expect(DrillLevels.parseHandicap('abc'), isNull);
    expect(DrillLevels.parseHandicap(''), isNull);
  });

  test('strokes_gained rounds give the handicap of the latest round', () {
    final sg = SgProfile.fromRounds([
      {'datum': '2026-11-01T00:00:00', 'handicapIndex': 12.4, 'holes': []},
      {'datum': '2026-12-01T00:00:00', 'handicapIndex': 11.8, 'holes': []},
      {'datum': '2026-12-10T00:00:00', 'holes': []},
    ]);
    expect(sg.handicap, 11.8);
    expect(SgProfile.fromJson(sg.toJson()).handicap, 11.8);
    expect(SgProfile.fromRounds(const []).handicap, isNull);
  });

  group('level of a drill', () {
    final drill = DrillCatalog.byId('driver_corridor');
    PracticeSession sessie(String id, int raak, int totaal, int dag) => PracticeSession(
          id: id, drill: drill,
          startedAt: DateTime.utc(2026, 12, dag), updatedAt: DateTime.utc(2026, 12, dag),
          completedAt: DateTime.utc(2026, 12, dag), status: SessionStatus.completed,
          shots: [
            for (var i = 0; i < totaal; i++)
              PracticeShot(id: '$id$i', index: i, clubId: 'D', targetMeters: 205, success: i < raak),
          ]);

    test('stars from the hit rate at the current handicap', () {
      DrillGoals.handicap = 14;
      expect(PracticeStats.level(drill, [sessie('a', 3, 6, 1)]), isNull); // too few
      expect(PracticeStats.level(drill, [sessie('a', 12, 12, 1)]), 3);
      expect(PracticeStats.level(drill, [sessie('a', 0, 12, 1)]), 0);
      DrillGoals.handicap = 36;
      expect(PracticeStats.level(drill, [sessie('a', 6, 12, 1)]), 3); // 50% at HCP 36
    });

    test('a session that raises the level reports the new level', () {
      DrillGoals.handicap = 14;
      final eerst = sessie('a', 4, 12, 1); // 33%
      final daarna = sessie('b', 12, 12, 2); // 16 of 24 = 67%: two stars
      expect(PracticeStats.newLevel(drill, [eerst, daarna], 'b'), 2);
      expect(PracticeStats.newLevel(drill, [eerst], 'a'), isNull);
      // The first session with enough shots counts as a new level.
      expect(PracticeStats.newLevel(drill, [daarna], 'b'), 3);
    });
  });

  test('every built-in drill has a "too easy" tip in both languages', () {
    for (final taal in AppTaal.values) {
      final s = AppStrings(taal);
      for (final d in DrillCatalog.drills) {
        expect(s.teMakkelijk(d), isNotNull, reason: d.id);
      }
    }
  });

  test('handicap and stars as text', () {
    const s = AppStrings(AppTaal.nederlands);
    expect(s.hcp(14.2), '14,2');
    expect(s.hcp(-2), '+2');
    expect(s.sterren(2), '★★☆');
    final d = DrillCatalog.byId('driver_corridor');
    expect(s.niveauRij(d, [0.5, 0.58, 0.66]).replaceAll('\u00a0', ' '),
        '★ 50% · ★★ 58% · ★★★ 66%');
    final w = DrillCatalog.byId('wedge_random');
    expect(s.niveauRij(w, [6.1, 5.3, 4.6]), isNot(contains('5,3 m')));
  });
}
