import 'package:flutter_test/flutter_test.dart';
import 'package:golf_practice/models/drill_catalog.dart';
import 'package:golf_practice/models/practice_session.dart';
import 'package:golf_practice/models/practice_shot.dart';
import 'package:golf_practice/services/practice_stats.dart';

void main() {
  final t0 = DateTime(2026, 12, 1);
  PracticeShot shot(int i, double m, String club) => PracticeShot(
    id: 's$i',
    index: i,
    clubId: club,
    targetMeters: m,
    measuredMeters: m,
    success: true,
  );
  PracticeSession sessie(
    String drill,
    List<PracticeShot> shots, {
    bool deleted = false,
  }) => PracticeSession(
    id: drill,
    drill: DrillCatalog.byId(drill),
    startedAt: t0,
    updatedAt: t0,
    shots: shots,
    deleted: deleted,
  );

  test('average carry per club from carry drills, from 3 shots on', () {
    final r = ClubCarry.of([
      sessie('wedge_random', [
        shot(0, 100, 'PW'),
        shot(1, 104, 'PW'),
        shot(2, 99, 'PW'),
        shot(3, 80, 'GW'),
      ]),
    ]);
    expect(r, {'PW': 101});
  });

  test('proximity drills and deleted sessions do not count', () {
    final r = ClubCarry.of([
      sessie('chip_25m', [
        shot(0, 1, 'SW'),
        shot(1, 2, 'SW'),
        shot(2, 1, 'SW'),
      ]),
      sessie('irons_carry', [
        shot(0, 150, '7i'),
        shot(1, 150, '7i'),
        shot(2, 150, '7i'),
      ], deleted: true),
    ]);
    expect(r, isEmpty);
  });
}
