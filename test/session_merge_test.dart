import 'package:flutter_test/flutter_test.dart';
import 'package:golf_practice/models/drill_catalog.dart';
import 'package:golf_practice/models/practice_session.dart';
import 'package:golf_practice/models/practice_shot.dart';
import 'package:golf_practice/services/session_merge.dart';

void main() {
  final t0 = DateTime.utc(2026, 12, 15, 10);
  final drill = DrillCatalog.byId('wedge_random');

  PracticeShot shot(String id, int index, double measured,
          {DateTime? editedAt}) =>
      PracticeShot(
        id: id,
        index: index,
        clubId: 'GW',
        targetMeters: 70,
        measuredMeters: measured,
        success: true,
        editedAt: editedAt,
      );

  PracticeSession session({
    int revision = 1,
    DateTime? updatedAt,
    List<PracticeShot> shots = const [],
    List<String> removed = const [],
    SessionStatus status = SessionStatus.inProgress,
    bool deleted = false,
  }) =>
      PracticeSession(
        id: 's1',
        drill: drill,
        startedAt: t0,
        updatedAt: updatedAt ?? t0,
        completedAt: status == SessionStatus.completed ? t0 : null,
        status: status,
        deleted: deleted,
        revision: revision,
        shots: shots,
        removedShotIds: removed,
      );

  test('identical sessions are unchanged', () {
    final a = session(shots: [shot('a', 0, 70)]);
    expect(SessionMerge.needsMerge(a, a), isFalse);
  });

  test('shots added on two devices are both kept', () {
    final base = shot('a', 0, 70);
    final phone = session(revision: 2, shots: [base, shot('b', 1, 71)]);
    final tablet = session(revision: 2, shots: [base, shot('c', 1, 72)]);
    final merged = SessionMerge.merge(phone, tablet);
    expect(merged.shots.map((s) => s.id), ['a', 'b', 'c']);
    expect(merged.revision, 3);
  });

  test('a removed shot stays removed', () {
    final phone = session(
        revision: 3, shots: [shot('a', 0, 70)], removed: ['b']);
    final tablet =
        session(revision: 2, shots: [shot('a', 0, 70), shot('b', 1, 99)]);
    final merged = SessionMerge.merge(tablet, phone);
    expect(merged.shots.map((s) => s.id), ['a']);
    expect(merged.removedShotIds, ['b']);
  });

  test('the later edit of a shot wins', () {
    final early = shot('a', 0, 70, editedAt: t0);
    final late = shot('a', 0, 72, editedAt: t0.add(const Duration(minutes: 1)));
    final merged =
        SessionMerge.merge(session(shots: [late]), session(shots: [early]));
    expect(merged.shots.single.measuredMeters, 72);
    final reverse =
        SessionMerge.merge(session(shots: [early]), session(shots: [late]));
    expect(reverse.shots.single.measuredMeters, 72);
  });

  test('finished and deleted win over in progress', () {
    final done = session(status: SessionStatus.completed);
    final open = session();
    expect(SessionMerge.merge(open, done).status, SessionStatus.completed);
    expect(SessionMerge.merge(open, done).completedAt, t0);
    expect(SessionMerge.merge(open, session(deleted: true)).deleted, isTrue);
  });

  test('a merge never exceeds the shot limit', () {
    final small = drill.copyWith(maxShots: 2);
    PracticeSession withShots(List<PracticeShot> shots) => PracticeSession(
        id: 's1', drill: small, startedAt: t0, updatedAt: t0, shots: shots);
    final merged = SessionMerge.merge(
      withShots([shot('a', 0, 70), shot('b', 1, 70)]),
      withShots([shot('a', 0, 70), shot('c', 1, 70)]),
    );
    expect(merged.shots.length, 2);
    merged.validate();
  });

  test('merged session passes validation and keeps the latest update time',
      () {
    final later = t0.add(const Duration(hours: 1));
    final merged = SessionMerge.merge(
      session(updatedAt: later, shots: [shot('a', 0, 70)]),
      session(shots: [shot('b', 0, 70)]),
    );
    merged.validate();
    expect(merged.updatedAt, later);
  });

  group('SyncPlan', () {
    test('only-cloud is saved here, only-local is uploaded', () {
      final mine = session();
      final other = PracticeSession(
          id: 's2', drill: drill, startedAt: t0, updatedAt: t0);
      final plan = SyncPlan.make([mine], {'s2': other});
      expect(plan.toLocal.map((s) => s.id), ['s2']);
      expect(plan.toCloud.map((s) => s.id), ['s1']);
    });

    test('equal copies need no writes', () {
      final mine = session(shots: [shot('a', 0, 70)]);
      final plan = SyncPlan.make([mine], {'s1': mine});
      expect(plan.toLocal, isEmpty);
      expect(plan.toCloud, isEmpty);
    });

    test('different copies are merged and written both ways', () {
      final plan = SyncPlan.make(
        [session(shots: [shot('a', 0, 70)])],
        {'s1': session(shots: [shot('b', 0, 71)])},
      );
      expect(plan.toLocal.single.shots.length, 2);
      expect(plan.toCloud.single.shots.length, 2);
    });
  });
}
