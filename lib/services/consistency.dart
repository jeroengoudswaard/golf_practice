import '../models/practice_session.dart';

/// Consistency numbers for the Progress tab, same idea as gym_tracker:
/// how often you practise, not how well. Finished sessions only.
class Consistency {
  const Consistency._();

  /// Monday 00:00 (local time) of the week that contains [d].
  static DateTime weekStart(DateTime d) {
    final l = d.toLocal();
    final day = DateTime(l.year, l.month, l.day);
    return day.subtract(Duration(days: day.weekday - 1));
  }

  static Iterable<PracticeSession> _finished(Iterable<PracticeSession> all) =>
      all.where((s) => s.isFinished);

  static int sessionsSince(Iterable<PracticeSession> all, DateTime since) =>
      _finished(all).where((s) => !s.startedAt.isBefore(since)).length;

  static int shotsSince(Iterable<PracticeSession> all, DateTime since) =>
      _finished(all)
          .where((s) => !s.startedAt.isBefore(since))
          .fold(0, (n, s) => n + s.shots.length);

  /// Sessions per week for the last [weeks] weeks, oldest first; the last
  /// entry is the current week.
  static List<int> perWeek(Iterable<PracticeSession> all, DateTime now,
      {int weeks = 12}) {
    final current = weekStart(now);
    final counts = List<int>.filled(weeks, 0);
    for (final s in _finished(all)) {
      final diff = current.difference(weekStart(s.startedAt)).inDays ~/ 7;
      if (diff >= 0 && diff < weeks) counts[weeks - 1 - diff]++;
    }
    return counts;
  }

  /// Weeks in a row with at least one session, counting back from this
  /// week. A current week without practice yet does not break the streak.
  static int weekStreak(Iterable<PracticeSession> all, DateTime now) {
    final weeks = perWeek(all, now, weeks: 104);
    var i = weeks.length - 1;
    if (weeks[i] == 0) i--;
    var streak = 0;
    while (i >= 0 && weeks[i] > 0) {
      streak++;
      i--;
    }
    return streak;
  }
}
