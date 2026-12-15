import 'package:flutter_test/flutter_test.dart';
import 'package:golf_practice/models/drill_catalog.dart';
import 'package:golf_practice/models/practice_session.dart';
import 'package:golf_practice/services/consistency.dart';

void main() {
  // Wednesday 16 December 2026, local time.
  final now = DateTime(2026, 12, 16, 12);

  PracticeSession s(DateTime start,
          {bool done = true, bool deleted = false, String id = ''}) =>
      PracticeSession(
        id: id.isEmpty ? start.toIso8601String() : id,
        drill: DrillCatalog.byId('driver_corridor'),
        startedAt: start,
        updatedAt: start,
        completedAt: done ? start : null,
        status: done ? SessionStatus.completed : SessionStatus.inProgress,
        deleted: deleted,
      );

  test('week starts on Monday', () {
    expect(Consistency.weekStart(now), DateTime(2026, 12, 14));
  });

  test('per week counts finished sessions only, oldest first', () {
    final sessions = [
      s(DateTime(2026, 12, 14, 9)),
      s(DateTime(2026, 12, 15, 9)),
      s(DateTime(2026, 12, 8, 9)),
      s(DateTime(2026, 12, 15, 10), done: false),
      s(DateTime(2026, 12, 15, 11), deleted: true),
    ];
    final weeks = Consistency.perWeek(sessions, now, weeks: 3);
    expect(weeks, [0, 1, 2]);
  });

  test('streak continues when this week has no session yet', () {
    final sessions = [
      s(DateTime(2026, 12, 8, 9)),
      s(DateTime(2026, 12, 1, 9)),
      s(DateTime(2026, 11, 17, 9)), // gap in the week of 24 Nov
    ];
    expect(Consistency.weekStreak(sessions, now), 2);
    expect(Consistency.weekStreak([...sessions, s(now)], now), 3);
    expect(Consistency.weekStreak(const [], now), 0);
  });

  test('sessions and shots since a date', () {
    final sessions = [s(DateTime(2026, 12, 10)), s(DateTime(2026, 11, 1))];
    final since = now.subtract(const Duration(days: 30));
    expect(Consistency.sessionsSince(sessions, since), 1);
    expect(Consistency.shotsSince(sessions, since), 0);
  });
}
