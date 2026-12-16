import 'dart:async';
import 'dart:convert';

import '../models/practice_session.dart';
import '../models/practice_shot.dart';
import 'storage_backend.dart';

/// All sessions in one JSON envelope (version 1). Every change is a
/// read-modify-write that runs one at a time, so two quick taps can never
/// overwrite each other.
class PracticeRepository {
  PracticeRepository(this.backend);

  final StorageBackend backend;
  Future<void> _queue = Future.value();

  List<PracticeSession> _decode(String? raw) {
    if (raw == null) return [];
    final j = jsonDecode(raw);
    if (j is! Map || j['version'] != 1 || j['sessions'] is! List) {
      throw const FormatException('Invalid storage envelope');
    }
    final list = (j['sessions'] as List)
        .map((e) =>
            PracticeSession.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    if (list.map((s) => s.id).toSet().length != list.length) {
      throw const FormatException('Duplicate session IDs');
    }
    return list;
  }

  /// Loads all sessions. A damaged main file falls back to the backup.
  Future<List<PracticeSession>> load() async {
    final raw = await backend.read();
    try {
      return _decode(raw);
    } catch (_) {
      final backup = await backend.readBackup();
      if (backup == null) rethrow;
      return _decode(backup);
    }
  }

  Future<void> _write(List<PracticeSession> sessions) async {
    final payload = jsonEncode({
      'version': 1,
      'sessions': sessions.map((s) => s.toJson()).toList(),
    });
    await backend.write(payload);
  }

  // Serializes read-modify-write calls and passes failures to the caller.
  Future<T> _exclusive<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    _queue = _queue.then((_) async {
      try {
        completer.complete(await action());
      } catch (e, st) {
        completer.completeError(e, st);
      }
    });
    return completer.future;
  }

  /// Replaces all sessions at once (restore from a backup).
  Future<void> replaceAll(List<PracticeSession> sessions) =>
      _exclusive(() async {
        for (final s in sessions) {
          s.validate();
        }
        if (sessions.map((s) => s.id).toSet().length != sessions.length) {
          throw const FormatException('Duplicate session IDs');
        }
        await _write(sessions);
      });

  Future<void> upsert(PracticeSession session) => _exclusive(() async {
        session.validate();
        final list = await load();
        final index = list.indexWhere((s) => s.id == session.id);
        if (index >= 0) {
          if (session.revision < list[index].revision) {
            throw StateError('Stale session revision');
          }
          list[index] = session;
        } else {
          list.add(session);
        }
        await _write(list);
      });

  /// Applies [change] to one session and saves the result. The change gets
  /// the stored copy, so it always works on the latest data.
  Future<PracticeSession> mutate(
    String sessionId,
    PracticeSession Function(PracticeSession current) change,
  ) =>
      _exclusive(() async {
        final list = await load();
        final i = list.indexWhere((s) => s.id == sessionId);
        if (i < 0) throw StateError('Session not found');
        final updated = change(list[i]);
        updated.validate();
        list[i] = updated;
        await _write(list);
        return updated;
      });

  Future<PracticeSession> addShot(String sessionId, PracticeShot shot,
          {DateTime? now, double? nextTarget}) =>
      mutate(sessionId, (s) {
        if (!s.isActive) throw StateError('Session not active');
        if (s.limitReached) throw StateError('Shot limit reached');
        if (s.shots.any((x) => x.id == shot.id)) {
          throw StateError('Duplicate shot ID');
        }
        return s.withShot(shot, now ?? DateTime.now().toUtc(),
            nextTarget: nextTarget);
      });

  Future<void> finish(String id, {DateTime? now}) => mutate(id, (s) {
        if (s.deleted) throw StateError('Session deleted');
        return s.finish(now ?? DateTime.now().toUtc());
      });

  Future<void> delete(String id, {DateTime? now}) =>
      mutate(id, (s) => s.softDelete(now ?? DateTime.now().toUtc()));

  Future<void> restore(String id, {DateTime? now}) =>
      mutate(id, (s) => s.restore(now ?? DateTime.now().toUtc()));
}
