import 'dart:convert';

import '../models/practice_session.dart';
import '../models/practice_shot.dart';

/// Merges two copies of the same session (this device and the cloud) shot
/// by shot, so practice logged on two devices is never lost:
/// - shots from both sides are kept, unless one side removed them;
/// - for a shot changed on both sides, the later edit wins;
/// - finished beats in progress, deleted beats not deleted.
class SessionMerge {
  const SessionMerge._();

  static bool needsMerge(PracticeSession a, PracticeSession b) =>
      jsonEncode(a.toJson()) != jsonEncode(b.toJson());

  static PracticeSession merge(PracticeSession a, PracticeSession b) {
    final removed = <String>{...a.removedShotIds, ...b.removedShotIds};

    final byId = <String, PracticeShot>{};
    for (final shot in [...a.shots, ...b.shots]) {
      if (removed.contains(shot.id)) continue;
      final current = byId[shot.id];
      if (current == null || _later(shot, current)) byId[shot.id] = shot;
    }
    final shots = byId.values.toList()
      ..sort((x, y) {
        final byIndex = x.index.compareTo(y.index);
        return byIndex != 0 ? byIndex : x.id.compareTo(y.id);
      });
    final limited = shots.length > a.drill.maxShots
        ? shots.sublist(0, a.drill.maxShots)
        : shots;

    final finished = a.status == SessionStatus.completed ||
        b.status == SessionStatus.completed;
    final completedAt = _earliest(a.completedAt, b.completedAt);
    final newer = a.updatedAt.isAfter(b.updatedAt) ? a : b;

    return PracticeSession(
      id: a.id,
      drill: newer.drill,
      startedAt: a.startedAt.isBefore(b.startedAt) ? a.startedAt : b.startedAt,
      updatedAt: newer.updatedAt,
      completedAt: finished ? (completedAt ?? newer.updatedAt) : null,
      status: finished ? SessionStatus.completed : SessionStatus.inProgress,
      deleted: a.deleted || b.deleted,
      revision: (a.revision > b.revision ? a.revision : b.revision) + 1,
      shots: limited,
      nextTarget: finished ? null : newer.nextTarget,
      removedShotIds: removed.toList()..sort(),
    );
  }

  static bool _later(PracticeShot candidate, PracticeShot current) {
    final c = candidate.editedAt, k = current.editedAt;
    if (c == null) return false;
    if (k == null) return true;
    return c.isAfter(k);
  }

  static DateTime? _earliest(DateTime? x, DateTime? y) {
    if (x == null) return y;
    if (y == null) return x;
    return x.isBefore(y) ? x : y;
  }
}

/// What a sync has to write: sessions to save on this device and sessions
/// to upload. Pure, so the cloud sync itself stays thin.
class SyncPlan {
  SyncPlan._(this.toLocal, this.toCloud);

  final List<PracticeSession> toLocal;
  final List<PracticeSession> toCloud;

  static SyncPlan make(
    List<PracticeSession> local,
    Map<String, PracticeSession> cloud,
  ) {
    final toLocal = <PracticeSession>[];
    final toCloud = <PracticeSession>[];
    final localById = {for (final s in local) s.id: s};

    for (final remote in cloud.values) {
      final mine = localById[remote.id];
      if (mine == null) {
        toLocal.add(remote);
      } else if (SessionMerge.needsMerge(mine, remote)) {
        final merged = SessionMerge.merge(mine, remote);
        toLocal.add(merged);
        toCloud.add(merged);
      }
    }
    for (final mine in local) {
      if (!cloud.containsKey(mine.id)) toCloud.add(mine);
    }
    return SyncPlan._(toLocal, toCloud);
  }
}
