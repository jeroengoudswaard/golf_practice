import 'dart:convert';

import '../models/drill.dart';
import '../models/practice_session.dart';
import 'session_merge.dart';

/// Settings in a backup. Null means "not in the file".
class BackupSettings {
  const BackupSettings({
    this.modus,
    this.taal,
    this.yards,
    this.handicap,
    this.handicapZelf,
    this.bag,
    this.customDrills,
    this.goals,
    this.distances,
  });

  /// AppModus and AppTaal by name ('licht', 'nederlands', ...).
  final String? modus, taal;
  final bool? yards;
  final double? handicap;

  /// "Choose my own handicap" (More).
  final bool? handicapZelf;
  final List<String>? bag;
  final List<Drill>? customDrills;
  final Map<String, double>? goals, distances;

  Map<String, dynamic> toJson() => {
        if (modus != null) 'modus': modus,
        if (taal != null) 'taal': taal,
        if (yards != null) 'yards': yards,
        if (handicap != null) 'handicap': handicap,
        if (handicapZelf != null) 'handicapZelf': handicapZelf,
        if (bag != null) 'tas': bag,
        if (customDrills != null)
          'eigenDrills': customDrills!.map((d) => d.toJson()).toList(),
        if (goals != null) 'doelen': goals,
        if (distances != null) 'afstanden': distances,
      };
}

/// What was read from a backup file. Nothing is changed while reading.
class BackupData {
  const BackupData({
    required this.sessions,
    required this.settings,
    required this.skipped,
    this.date,
  });

  final List<PracticeSession> sessions;
  final BackupSettings settings;

  /// Sessions or drills in the file that could not be read.
  final int skipped;
  final DateTime? date;
}

/// The backup file, in the same spirit as strokes_gained: one JSON file
/// with everything, checked completely before anything is changed.
class Backup {
  const Backup._();

  static const String app = 'shot_wizard';
  static const int version = 1;
  static const String fileName = 'shot_wizard_backup.json';

  /// [sessions] includes deleted ones, so a merge on another device also
  /// removes what was removed here.
  static String build({
    required List<PracticeSession> sessions,
    required BackupSettings settings,
    required DateTime now,
  }) =>
      const JsonEncoder.withIndent('  ').convert({
        'app': app,
        'versie': version,
        'datum': now.toUtc().toIso8601String(),
        'aantalSessies': sessions.where((s) => !s.deleted).length,
        'sessies': sessions.map((s) => s.toJson()).toList(),
        'instellingen': settings.toJson(),
      });

  /// Throws [FormatException] when the file is not a Shot Wizard backup.
  /// Single damaged sessions or drills are skipped and counted.
  static BackupData parse(String text) {
    final Object? decoded;
    try {
      decoded = jsonDecode(text.trim());
    } catch (_) {
      throw const FormatException('Not JSON');
    }
    if (decoded is! Map || decoded['app'] != app || decoded['sessies'] is! List) {
      throw const FormatException('Not a Shot Wizard backup');
    }
    if (decoded['versie'] is! int || (decoded['versie'] as int) > version) {
      throw const FormatException('Backup from a newer version');
    }
    var skipped = 0;
    final sessions = <PracticeSession>[];
    final ids = <String>{};
    for (final e in decoded['sessies'] as List) {
      try {
        final s = PracticeSession.fromJson(Map<String, dynamic>.from(e as Map));
        if (ids.add(s.id)) sessions.add(s);
      } catch (_) {
        skipped++;
      }
    }
    final raw = decoded['instellingen'];
    final m = raw is Map ? raw : const {};

    List<Drill>? drills;
    if (m['eigenDrills'] is List) {
      drills = [];
      for (final e in m['eigenDrills'] as List) {
        try {
          final d = Drill.fromJson(Map<String, dynamic>.from(e as Map));
          if (d.isCustom && d.name != null) drills.add(d);
        } catch (_) {
          skipped++;
        }
      }
    }
    Map<String, double>? numbers(Object? v) {
      if (v is! Map) return null;
      return {
        for (final e in v.entries)
          if (e.key is String &&
              e.value is num &&
              (e.value as num).isFinite &&
              (e.value as num) > 0)
            e.key as String: (e.value as num).toDouble(),
      };
    }

    final h = m['handicap'];
    return BackupData(
      sessions: sessions,
      skipped: skipped,
      date: decoded['datum'] is String
          ? DateTime.tryParse(decoded['datum'] as String)
          : null,
      settings: BackupSettings(
        modus: m['modus'] is String ? m['modus'] as String : null,
        taal: m['taal'] is String ? m['taal'] as String : null,
        yards: m['yards'] is bool ? m['yards'] as bool : null,
        handicap: h is num && h.isFinite && h >= -10 && h <= 54
            ? h.toDouble()
            : null,
        handicapZelf:
            m['handicapZelf'] is bool ? m['handicapZelf'] as bool : null,
        bag: m['tas'] is List
            ? [for (final c in m['tas'] as List) if (c is String) c]
            : null,
        customDrills: drills,
        goals: numbers(m['doelen']),
        distances: numbers(m['afstanden']),
      ),
    );
  }

  /// Merge: sessions from both; the same session is merged as in the
  /// cloud sync, so no shot is lost.
  static List<PracticeSession> mergeSessions(
      List<PracticeSession> local, List<PracticeSession> file) {
    final byId = {for (final s in local) s.id: s};
    for (final f in file) {
      final mine = byId[f.id];
      byId[f.id] = mine == null
          ? f
          : SessionMerge.needsMerge(mine, f)
              ? SessionMerge.merge(mine, f)
              : mine;
    }
    return byId.values.toList();
  }

  /// Replace: the sessions of the file. Local sessions that are not in the
  /// file are marked deleted rather than dropped, so a cloud sync does not
  /// bring them back.
  static List<PracticeSession> replaceSessions(
      List<PracticeSession> local, List<PracticeSession> file,
      {required DateTime now}) {
    final inFile = {for (final s in file) s.id: s};
    return [
      for (final s in local)
        if (!inFile.containsKey(s.id))
          s.deleted ? s : s.copyWith(updatedAt: now, deleted: true),
      for (final f in file)
        () {
          final mine = local.where((s) => s.id == f.id).firstOrNull;
          // Newer than both, so the file's version wins in a later sync.
          return mine == null
              ? f
              : PracticeSession.fromJson({
                  ...f.toJson(),
                  'revision': (mine.revision > f.revision
                          ? mine.revision
                          : f.revision) +
                      1,
                  'updatedAt': now.toUtc().toIso8601String(),
                });
        }(),
    ];
  }

  /// Merge for maps: local values win, the file fills the gaps.
  static Map<String, double> mergeMap(
          Map<String, double> local, Map<String, double>? file) =>
      {...?file, ...local};

  /// Merge for own drills: local drills win on the same id.
  static List<Drill> mergeDrills(List<Drill> local, List<Drill>? file) => [
        ...local,
        for (final d in file ?? const <Drill>[])
          if (!local.any((x) => x.id == d.id)) d,
      ];
}
