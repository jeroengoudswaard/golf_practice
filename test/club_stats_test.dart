import 'package:flutter_test/flutter_test.dart';
import 'package:golf_practice/models/club.dart';
import 'package:golf_practice/models/corridor.dart';
import 'package:golf_practice/models/drill_catalog.dart';
import 'package:golf_practice/models/practice_session.dart';
import 'package:golf_practice/models/practice_shot.dart';
import 'package:golf_practice/services/practice_stats.dart';

void main() {
  final now = DateTime.utc(2026, 12, 30);

  PracticeShot shot(int i, String club,
          {bool? success, double target = 0, double? measured}) =>
      PracticeShot(
          id: '$i',
          index: i,
          clubId: club,
          targetMeters: target,
          measuredMeters: measured,
          success: success);

  test('corridor width: narrower for shorter clubs', () {
    expect(Corridor.halfWidth('D'), 20);
    expect(Corridor.halfWidth('4i'), 15);
    expect(Corridor.halfWidth('7i'), 12);
    expect(Corridor.halfWidth('PW'), 8);
    var previous = double.infinity;
    for (final id in ['D', '3W', '4i', '5i', '6i', '7i', '8i', '9i', 'PW', 'LW']) {
      expect(Corridor.halfWidth(id), lessThanOrEqualTo(previous), reason: id);
      previous = Corridor.halfWidth(id);
    }
    for (final id in GolfClubs.catalog) {
      expect(Corridor.halfWidth(id), greaterThan(0));
    }
  });

  test('corridor target: your average carry, else a typical carry', () {
    expect(Corridor.target('7i', {'7i': 142}), 142);
    expect(Corridor.target('7i', {'8i': 130}), 130);
    expect(Corridor.target('D', const {}), 200);
    expect(Corridor.target('P', const {}), 130);
  });

  test('the three corridor drills are the built-in corridor drills', () {
    for (final id in Corridor.drillIds) {
      expect(Corridor.appliesTo(DrillCatalog.byId(id)), isTrue);
    }
    expect(Corridor.appliesTo(DrillCatalog.byId('driver_start_line')), isFalse);
  });

  test('hit/miss drill: hits per club, long to short', () {
    final d = DrillCatalog.byId('irons_gate');
    final s = PracticeSession(id: 's', drill: d, startedAt: now, updatedAt: now,
        shots: [
          shot(0, '7i', success: true),
          shot(1, '7i', success: false),
          shot(2, '4i', success: true),
        ]);
    final r = ClubStats.of([s], d.id);
    expect(r.keys.toList(), ['4i', '7i']);
    expect(r['7i']!.shots, 2);
    expect(r['7i']!.hits, 1);
    expect(r['7i']!.averageMiss, isNull);
  });

  test('carry drill: average miss per club; other drills and deleted ignored',
      () {
    final d = DrillCatalog.byId('wedge_random');
    final s = PracticeSession(id: 'w', drill: d, startedAt: now, updatedAt: now,
        shots: [
          shot(0, 'PW', target: 80, measured: 84, success: true),
          shot(1, 'PW', target: 70, measured: 62, success: false),
          shot(2, 'SW', target: 40, measured: 41, success: true),
        ]);
    final weg = PracticeSession(id: 'x', drill: d, startedAt: now,
        updatedAt: now, deleted: true, shots: [shot(0, 'GW', target: 50, measured: 50)]);
    final ander = PracticeSession(id: 'y', drill: DrillCatalog.byId('wedge_ladder'),
        startedAt: now, updatedAt: now, shots: [shot(0, 'LW', target: 30, measured: 30)]);
    final r = ClubStats.of([s, weg, ander], d.id);
    expect(r.keys.toList(), ['PW', 'SW']);
    expect(r['PW']!.averageMiss, 6);
    expect(r['SW']!.averageMiss, 1);
  });

  test('per club only for driver, woods, irons and wedges', () {
    expect(ClubStats.appliesTo(DrillCatalog.byId('driver_corridor')), isTrue);
    expect(ClubStats.appliesTo(DrillCatalog.byId('wedge_three')), isTrue);
    expect(ClubStats.appliesTo(DrillCatalog.byId('chip_25m')), isFalse);
    expect(ClubStats.appliesTo(DrillCatalog.byId('putt_lag')), isFalse);
  });
}
