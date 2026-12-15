import 'package:flutter_test/flutter_test.dart';
import 'package:golf_practice/models/drill_catalog.dart';
import 'package:golf_practice/models/practice_session.dart';
import 'package:golf_practice/models/practice_shot.dart';
import 'package:golf_practice/services/session_summary.dart';

void main() {
  final t0 = DateTime.utc(2026, 12, 15, 10);

  PracticeShot shot(int i, double measured, bool ok, {String club = 'GW', Contact? c}) =>
      PracticeShot(
          id: 's$i',
          index: i,
          clubId: club,
          targetMeters: 70,
          measuredMeters: measured,
          success: ok,
          contact: c);

  test('carry session: hits, average miss, clubs, duration', () {
    final s = PracticeSession(
      id: 'x',
      drill: DrillCatalog.byId('wedge_random'),
      startedAt: t0,
      updatedAt: t0,
      completedAt: t0.add(const Duration(minutes: 25)),
      status: SessionStatus.completed,
      shots: [
        shot(0, 72, true),
        shot(1, 60, false, club: 'SW', c: Contact.fat),
        shot(2, 70, true),
      ],
    );
    final sum = SessionSummary.of(s);
    expect(sum.shots, 3);
    expect(sum.hits, 2);
    expect(sum.hitRate, closeTo(2 / 3, 1e-9));
    expect(sum.mishits, 1);
    expect(sum.averageMiss, closeTo(4, 1e-9)); // (2 + 10 + 0) / 3
    expect(sum.averageLeave, isNull);
    expect(sum.clubs, ['GW', 'SW']);
    expect(sum.duration, const Duration(minutes: 25));
  });

  test('empty running session has no averages or duration', () {
    final s = PracticeSession(
        id: 'y',
        drill: DrillCatalog.byId('chip_25m'),
        startedAt: t0,
        updatedAt: t0);
    final sum = SessionSummary.of(s);
    expect(sum.hitRate, isNull);
    expect(sum.averageLeave, isNull);
    expect(sum.duration, isNull);
  });
}
