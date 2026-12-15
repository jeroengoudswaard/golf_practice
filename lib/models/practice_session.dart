import 'drill.dart';
import 'practice_shot.dart';

enum SessionStatus { inProgress, completed }

class PracticeSession {
  final String id;
  final Drill drill;
  final DateTime startedAt, updatedAt;
  final DateTime? completedAt;
  final SessionStatus status;
  final bool deleted;
  final int revision;
  final List<PracticeShot> shots;

  /// Target for the next shot. Saved with the session so a restart does
  /// not change the target halfway through a shot.
  final double? nextTarget;

  /// IDs of shots the player removed. Kept as tombstones so a removed shot
  /// does not come back from another device during a cloud merge.
  final List<String> removedShotIds;

  const PracticeSession({
    required this.id,
    required this.drill,
    required this.startedAt,
    required this.updatedAt,
    this.completedAt,
    this.status = SessionStatus.inProgress,
    this.deleted = false,
    this.revision = 0,
    this.shots = const [],
    this.nextTarget,
    this.removedShotIds = const [],
  });

  bool get isActive => !deleted && status == SessionStatus.inProgress;
  bool get isFinished => !deleted && status == SessionStatus.completed;
  bool get limitReached => shots.length >= drill.maxShots;

  void validate() {
    if (id.isEmpty ||
        revision < 0 ||
        shots.length > drill.maxShots ||
        shots.map((s) => s.id).toSet().length != shots.length ||
        (status == SessionStatus.completed && completedAt == null) ||
        (nextTarget != null && (!nextTarget!.isFinite || nextTarget! < 0))) {
      throw ArgumentError('Invalid session');
    }
    drill.validate();
    for (final shot in shots) {
      shot.validate();
    }
  }

  /// Copy with the next revision. [clearNextTarget] is needed because
  /// `nextTarget: null` means "keep".
  PracticeSession copyWith({
    required DateTime updatedAt,
    DateTime? startedAt,
    DateTime? completedAt,
    SessionStatus? status,
    bool? deleted,
    int? revision,
    List<PracticeShot>? shots,
    double? nextTarget,
    bool clearNextTarget = false,
    List<String>? removedShotIds,
  }) =>
      PracticeSession(
        id: id,
        drill: drill,
        startedAt: startedAt ?? this.startedAt,
        updatedAt: updatedAt,
        completedAt: completedAt ?? this.completedAt,
        status: status ?? this.status,
        deleted: deleted ?? this.deleted,
        revision: revision ?? this.revision + 1,
        shots: shots ?? this.shots,
        nextTarget: clearNextTarget ? null : (nextTarget ?? this.nextTarget),
        removedShotIds: removedShotIds ?? this.removedShotIds,
      );

  PracticeSession withShot(PracticeShot shot, DateTime now,
          {double? nextTarget}) =>
      copyWith(
        updatedAt: now,
        shots: [...shots, shot],
        nextTarget: nextTarget,
      );

  PracticeSession finish(DateTime now) => copyWith(
        updatedAt: now,
        completedAt: now,
        status: SessionStatus.completed,
        clearNextTarget: true,
      );

  PracticeSession softDelete(DateTime now) =>
      copyWith(updatedAt: now, deleted: true);

  PracticeSession restore(DateTime now) =>
      copyWith(updatedAt: now, deleted: false);

  Map<String, dynamic> toJson() => {
        'id': id,
        'drill': drill.toJson(),
        'startedAt': startedAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
        'completedAt': completedAt?.toUtc().toIso8601String(),
        'status': status.name,
        'deleted': deleted,
        'revision': revision,
        'shots': shots.map((s) => s.toJson()).toList(),
        if (nextTarget != null) 'nextTarget': nextTarget,
        if (removedShotIds.isNotEmpty) 'removedShotIds': removedShotIds,
      };

  factory PracticeSession.fromJson(Map<String, dynamic> j) => PracticeSession(
        id: j['id'] as String,
        drill: Drill.fromJson(Map<String, dynamic>.from(j['drill'] as Map)),
        startedAt: DateTime.parse(j['startedAt'] as String),
        updatedAt: DateTime.parse(j['updatedAt'] as String),
        completedAt: j['completedAt'] == null
            ? null
            : DateTime.parse(j['completedAt'] as String),
        status: SessionStatus.values.byName(j['status'] as String),
        deleted: j['deleted'] as bool? ?? false,
        revision: j['revision'] as int? ?? 0,
        shots: (j['shots'] as List)
            .map((e) =>
                PracticeShot.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        nextTarget: (j['nextTarget'] as num?)?.toDouble(),
        removedShotIds: (j['removedShotIds'] as List?)
                ?.map((e) => e as String)
                .toList() ??
            const [],
      )..validate();
}
