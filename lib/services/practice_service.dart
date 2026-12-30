import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../models/club.dart';
import '../models/corridor.dart';
import '../models/drill.dart';
import '../models/drill_catalog.dart';
import '../models/drill_goals.dart';
import '../models/drill_levels.dart';
import '../models/practice_session.dart';
import '../models/practice_shot.dart';
import '../models/shot_shape.dart';
import 'units.dart';
import '../storage/practice_repository.dart';
import 'club_bag.dart';
import 'backup.dart';
import 'cloud.dart';
import 'drill_store.dart';
import 'practice_recommendations.dart';
import 'practice_stats.dart';
import 'sg_profile.dart';
import 'shot_logic.dart';
import 'storage_choice.dart';

enum ShotOutcome { saved, invalidMeasurement, limitReached, noSession, failed }

enum SyncOutcome { done, alreadyRunning, failed, notCloud }

/// The app state: sessions, the running session, bag, drills, storage and
/// sync. Screens listen to it (ListenableBuilder) and call its actions;
/// they never touch storage themselves. Same role as WorkoutService and
/// StorageService in gym_tracker.
/// Where the handicap for the levels comes from: the handicap strokes_gained
/// calculated, the handicap of the latest strokes_gained round, the one the
/// player typed, or the assumed HCP 36.
enum HandicapSource { strokesGained, latestRound, manual, assumed }

class PracticeService extends ChangeNotifier {
  PracticeService({
    required PracticeRepository repository,
    CloudGateway Function()? cloud,
    StorageChoiceService? storageChoice,
    Random? random,
    DateTime Function()? clock,
  })  : _repo = repository,
        _cloudFactory = cloud,
        _choice = storageChoice ?? StorageChoiceService(),
        _random = random ?? Random(),
        _clock = clock ?? (() => DateTime.now().toUtc());

  final PracticeRepository _repo;
  final CloudGateway Function()? _cloudFactory;
  final StorageChoiceService _choice;
  final Random _random;
  final DateTime Function() _clock;
  final Uuid _uuid = const Uuid();
  CloudGateway? _cloudInstance;

  static const String sgKey = 'shot_wizard_sg_profile_v1';
  static const String lastSyncKey = 'shot_wizard_last_sync_v1';
  static const String handicapKey = 'shot_wizard_handicap_v1';
  static const String profileHandicapKey = 'shot_wizard_profile_handicap_v1';
  static const String handicapZelfKey = 'shot_wizard_handicap_zelf_v1';

  // ── State ────────────────────────────────────────────────────────────
  bool loaded = false;
  Object? loadError;
  bool busy = false;

  List<PracticeSession> _all = [];
  StorageChoice storage = StorageChoice.local;
  List<String> bag = List<String>.of(GolfClubs.defaultBag);
  String club = 'GW';
  Contact? contact;
  List<Drill> customDrills = [];

  /// Own distances for built-in drills with a fixed target.
  Map<String, double> fixedDistances = {};
  SgProfile? sg;

  /// The handicap the player typed in More, if any.
  double? manualHandicap;

  /// The handicap strokes_gained calculated from the latest rounds
  /// (users/{uid}/profiel/speler). Cached apart from [sg], so it also works
  /// without rounds.
  double? profileHandicap;

  /// "Choose my own handicap": the typed handicap wins over strokes_gained.
  bool handicapZelf = false;

  /// With [handicapZelf] on, the typed handicap. Otherwise the calculated
  /// handicap from strokes_gained, then the latest round's, then the typed
  /// one; without any, HCP 36 is assumed.
  double get handicap => switch (handicapSource) {
        HandicapSource.strokesGained => profileHandicap!,
        HandicapSource.latestRound => sg!.handicap!,
        HandicapSource.manual => manualHandicap!,
        HandicapSource.assumed => DrillLevels.defaultHandicap,
      };

  HandicapSource get handicapSource {
    if (handicapZelf && manualHandicap != null) return HandicapSource.manual;
    if (profileHandicap != null) return HandicapSource.strokesGained;
    if (sg?.handicap != null) return HandicapSource.latestRound;
    if (manualHandicap != null) return HandicapSource.manual;
    return HandicapSource.assumed;
  }

  /// A handicap from strokes_gained is known (calculated or latest round).
  bool get hasStrokesGainedHandicap =>
      profileHandicap != null || sg?.handicap != null;

  /// Turning it on needs a typed handicap.
  Future<void> setHandicapZelf(bool value) async {
    if (value && manualHandicap == null) {
      throw StateError('Set a handicap first');
    }
    final p = await SharedPreferences.getInstance();
    await p.setBool(handicapZelfKey, value);
    handicapZelf = value;
    _applyHandicap();
    notifyListeners();
  }

  void _applyHandicap() => DrillGoals.handicap = handicap;

  /// [value] null removes the manual handicap and turns [handicapZelf] off.
  Future<void> setHandicap(double? value) async {
    if (value != null &&
        (!value.isFinite ||
            value < DrillLevels.minHandicap ||
            value > DrillLevels.maxHandicap)) {
      throw ArgumentError('Handicap out of range');
    }
    final p = await SharedPreferences.getInstance();
    if (value == null) {
      await p.remove(handicapKey);
      await p.setBool(handicapZelfKey, false);
      handicapZelf = false;
    } else {
      await p.setDouble(handicapKey, value);
    }
    manualHandicap = value;
    _applyHandicap();
    notifyListeners();
  }
  DateTime? lastSync;

  /// Why the last [chooseStorage] failed (the error text), for the message
  /// on screen; null when it succeeded or Firebase is not available.
  String? lastStorageError;
  List<PracticeRecommendation>? _recs;

  bool get cloudAvailable => _cloudFactory != null;
  CloudGateway? get _cloud =>
      _cloudFactory == null ? null : (_cloudInstance ??= _cloudFactory());

  /// Visible sessions (not deleted), newest first.
  List<PracticeSession> get sessions =>
      _all.where((s) => !s.deleted).toList()
        ..sort((a, b) => b.startedAt.compareTo(a.startedAt));

  /// Finished sessions, newest first.
  List<PracticeSession> get finished =>
      sessions.where((s) => s.status == SessionStatus.completed).toList();

  /// All sessions including deleted ones (for statistics helpers that
  /// filter themselves).
  List<PracticeSession> get allSessions => List.unmodifiable(_all);

  PracticeSession? get active {
    for (final s in _all) {
      if (s.isActive) return s;
    }
    return null;
  }

  /// Yards mode: the built-in drills get round numbers in yards and feet.
  bool get yards => _yards;
  bool _yards = false;
  set yards(bool v) {
    if (v == _yards) return;
    _yards = v;
    notifyListeners();
  }

  List<Drill> get drills => [
        for (final d in DrillCatalog.drills) _metEigenAfstand(d),
        ...customDrills,
      ];

  Drill _metEigenAfstand(Drill d) {
    final basis = _yards ? Units.inYards(d) : d;
    final m = fixedDistances[d.id];
    if (m == null || d.mode != TargetMode.fixed) return basis;
    return basis.copyWith(minDistance: m, maxDistance: m);
  }

  /// Built-in drills with a fixed target can get their own distance.
  /// Corridor drills take the target from the club instead.
  static bool canSetDistance(Drill d) =>
      !d.isCustom && d.mode == TargetMode.fixed && !Corridor.appliesTo(d);

  /// The target in a corridor drill: your average carry with [clubId].
  double corridorTarget(String clubId) =>
      Corridor.target(clubId, ClubCarry.of(_all));

  /// [meters] null brings back the standard distance.
  Future<void> setFixedDistance(String drillId, double? meters) async {
    if (meters != null && (!meters.isFinite || meters <= 0 || meters > 500)) {
      throw ArgumentError('Distance out of range');
    }
    final next = Map<String, double>.of(fixedDistances);
    if (meters == null) {
      next.remove(drillId);
    } else {
      next[drillId] = meters;
    }
    await DistanceStore.save(next);
    fixedDistances = next;
    notifyListeners();
  }

  Drill? drillById(String id) {
    for (final d in drills) {
      if (d.id == id) return d;
    }
    return null;
  }

  List<PracticeRecommendation> get recommendations => _recs ??=
      PracticeRecommendations.rank(_all,
          now: _clock(), drills: drills, sg: sg);

  @override
  void notifyListeners() {
    _recs = null;
    super.notifyListeners();
  }

  // ── Loading ──────────────────────────────────────────────────────────

  Future<void> load() async {
    try {
      storage = await _choice.load() ?? StorageChoice.local;
      bag = await ClubBagService.load();
      customDrills = await CustomDrillStore.load();
      await GoalStore.load();
      fixedDistances = await DistanceStore.load();
      await _loadCaches();
      _applyHandicap();
      await _reload();
      await _finishStrayRuns();
      final run = active;
      if (run != null) club = await ClubBagService.clubFor(run.drill.area, bag);
      loadError = null;
    } catch (e) {
      loadError = e;
    }
    loaded = true;
    notifyListeners();
    if (storage == StorageChoice.google) unawaited(_backgroundSync());
  }

  Future<void> _loadCaches() async {
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(sgKey);
      sg = raw == null
          ? null
          : SgProfile.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      manualHandicap = p.getDouble(handicapKey);
      profileHandicap = p.getDouble(profileHandicapKey);
      handicapZelf = p.getBool(handicapZelfKey) ?? false;
      final last = p.getString(lastSyncKey);
      lastSync = last == null ? null : DateTime.tryParse(last);
    } catch (_) {
      sg = null;
      profileHandicap = null;
    }
  }

  Future<void> _reload() async {
    _all = await _repo.load();
  }

  /// Only one session can run. More can appear after a sync from two
  /// devices; all but the newest are finished as they were.
  Future<void> _finishStrayRuns() async {
    final running = _all.where((s) => s.isActive).toList()
      ..sort((a, b) => a.updatedAt.compareTo(b.updatedAt));
    if (running.length < 2) return;
    for (final s in running.sublist(0, running.length - 1)) {
      await _repo.finish(s.id, now: s.updatedAt);
    }
    await _reload();
  }

  Future<T> _run<T>(Future<T> Function() action) async {
    busy = true;
    notifyListeners();
    try {
      return await action();
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  // ── Practice ─────────────────────────────────────────────────────────

  /// The called shape for the next shot of the running shape drill.
  ShotShape? get nextShape {
    final s = active;
    if (s == null) return null;
    return ShapePlanner.next(
        s.drill, s.id, s.shots.isEmpty ? 0 : s.shots.last.index + 1);
  }

  Future<void> start(Drill drill) => _run(() async {
        if (active != null) throw StateError('Finish the current session first');
        final now = _clock();
        club = await ClubBagService.clubFor(drill.area, bag);
        contact = null;
        await _repo.upsert(PracticeSession(
          id: _uuid.v4(),
          drill: drill,
          startedAt: now,
          updatedAt: now,
          nextTarget: TargetPlanner.next(drill, 0, _random),
        ));
        await _reload();
      });

  /// [measured] is the text as typed for distance drills; [hit] is used by
  /// Hit/Miss drills.
  ///
  /// Shape drills store the called shape, and [miss] when the shot missed.
  Future<ShotOutcome> recordShot(
      {bool hit = true, String? measured, ShapeMiss? miss}) async {
    final session = active;
    if (session == null) return ShotOutcome.noSession;
    if (session.limitReached) return ShotOutcome.limitReached;
    final drill = session.drill;
    double? meters;
    if (drill.isMeasured) {
      meters = ShotScoring.parseMeters(measured ?? '');
      if (meters == null) return ShotOutcome.invalidMeasurement;
    }
    final target = Corridor.appliesTo(drill)
        ? corridorTarget(club)
        : session.nextTarget ??
            TargetPlanner.next(drill, session.shots.length, _random);
    final index = session.shots.isEmpty ? 0 : session.shots.last.index + 1;
    final shape = ShapePlanner.next(drill, session.id, index);
    final shot = PracticeShot(
      id: _uuid.v4(),
      index: index,
      clubId: club,
      targetMeters: target,
      measuredMeters: meters,
      success: ShotScoring.success(drill,
          target: target, measured: meters, hit: hit),
      contact: contact,
      shape: shape,
      shapeMiss: shape != null && !hit ? miss : null,
    );
    try {
      await _run(() async {
        await _repo.addShot(session.id, shot,
            now: _clock(),
            nextTarget:
                TargetPlanner.next(drill, session.shots.length + 1, _random));
        contact = null;
        await _reload();
      });
      return ShotOutcome.saved;
    } catch (_) {
      return ShotOutcome.failed;
    }
  }

  /// Corrects a recorded shot (also in a finished session). Success is
  /// scored again from the new values.
  Future<ShotOutcome> editShot(
    String sessionId,
    String shotId, {
    String? measured,
    bool? hit,
    Contact? contact,
    bool clearContact = false,
    String? clubId,
    ShapeMiss? miss,
  }) async {
    final session = _find(sessionId);
    if (session == null) return ShotOutcome.noSession;
    double? meters;
    if (session.drill.isMeasured && measured != null) {
      meters = ShotScoring.parseMeters(measured);
      if (meters == null) return ShotOutcome.invalidMeasurement;
    }
    try {
      await _run(() async {
        final now = _clock();
        await _repo.mutate(sessionId, (s) {
          final shots = [
            for (final x in s.shots)
              if (x.id != shotId)
                x
              else
                () {
                  final value = meters ?? x.measuredMeters;
                  final tap = hit ?? (x.success ?? true);
                  return x.copyWith(
                    measuredMeters: meters,
                    clubId: clubId,
                    contact: contact,
                    clearContact: clearContact,
                    shapeMiss: tap ? null : miss,
                    clearShapeMiss: tap || (hit == false && miss == null),
                    success: ShotScoring.success(s.drill,
                        target: x.targetMeters, measured: value, hit: tap),
                    editedAt: now,
                  );
                }(),
          ];
          return s.copyWith(updatedAt: now, shots: shots);
        });
        await _reload();
      });
      _afterChange(sessionId);
      return ShotOutcome.saved;
    } catch (_) {
      return ShotOutcome.failed;
    }
  }

  /// Removes a shot and returns it, so the screen can offer undo.
  Future<PracticeShot?> removeShot(String sessionId, String shotId) async {
    final session = _find(sessionId);
    PracticeShot? removed;
    for (final x in session?.shots ?? const <PracticeShot>[]) {
      if (x.id == shotId) removed = x;
    }
    if (removed == null) return null;
    await _run(() async {
      final now = _clock();
      await _repo.mutate(
          sessionId,
          (s) => s.copyWith(
                updatedAt: now,
                shots: s.shots.where((x) => x.id != shotId).toList(),
                removedShotIds: {...s.removedShotIds, shotId}.toList(),
              ));
      await _reload();
    });
    _afterChange(sessionId);
    return removed;
  }

  Future<void> restoreShot(String sessionId, PracticeShot shot) async {
    await _run(() async {
      final now = _clock();
      await _repo.mutate(sessionId, (s) {
        if (s.shots.any((x) => x.id == shot.id) || s.limitReached) return s;
        final shots = [...s.shots, shot]
          ..sort((a, b) => a.index.compareTo(b.index));
        return s.copyWith(
          updatedAt: now,
          shots: shots,
          removedShotIds:
              s.removedShotIds.where((id) => id != shot.id).toList(),
        );
      });
      await _reload();
    });
    _afterChange(sessionId);
  }

  Future<PracticeSession?> finish() async {
    final session = active;
    if (session == null) return null;
    await _run(() async {
      await _repo.finish(session.id, now: _clock());
      contact = null;
      await _reload();
    });
    _afterChange(session.id);
    return _find(session.id);
  }

  /// Stops the running session without keeping it.
  Future<void> abort() async {
    final session = active;
    if (session == null) return;
    await deleteSession(session.id);
  }

  Future<void> deleteSession(String id) async {
    await _run(() async {
      await _repo.delete(id, now: _clock());
      await _reload();
    });
    _afterChange(id);
  }

  Future<void> restoreSession(String id) async {
    await _run(() async {
      await _repo.restore(id, now: _clock());
      await _reload();
    });
    _afterChange(id);
  }

  PracticeSession? _find(String id) {
    for (final s in _all) {
      if (s.id == id) return s;
    }
    return null;
  }

  /// Finished work goes to the cloud straight away (when chosen). Shots of
  /// a running session wait until it is finished.
  void _afterChange(String sessionId) {
    if (storage != StorageChoice.google) return;
    final s = _find(sessionId);
    if (s != null && s.isActive) return;
    unawaited(_backgroundSync());
  }

  Future<void> selectClub(String value) async {
    club = value;
    notifyListeners();
    final run = active;
    if (run != null) await ClubBagService.rememberClub(run.drill.area, value);
  }

  void setContact(Contact? value) {
    contact = value;
    notifyListeners();
  }

  Future<void> saveBag(List<String> clubs) async {
    await ClubBagService.save(clubs);
    bag = await ClubBagService.load();
    final run = active;
    if (run != null && !bag.contains(club) && club != 'P') {
      club = ClubBagService.defaultClubFor(run.drill.area, bag);
    }
    notifyListeners();
  }

  // ── Drills and goals ─────────────────────────────────────────────────

  Drill newCustomDrill({required String name}) => Drill(
        id: '${Drill.customPrefix}${_uuid.v4()}',
        name: name,
        area: PracticeArea.wedges,
        measurement: MeasurementType.carry,
        mode: TargetMode.random,
        minDistance: 40,
        maxDistance: 90,
        tolerance: 5,
        maxShots: 20,
      );

  Future<void> saveCustomDrill(Drill drill) async {
    final next = [
      for (final d in customDrills)
        if (d.id != drill.id) d,
      drill,
    ];
    await CustomDrillStore.save(next);
    customDrills = next;
    notifyListeners();
  }

  /// Removes the drill from the list. Its sessions stay (they carry their
  /// own copy of the drill).
  Future<void> deleteCustomDrill(String id) async {
    final next = customDrills.where((d) => d.id != id).toList();
    await CustomDrillStore.save(next);
    customDrills = next;
    notifyListeners();
  }

  Future<void> setGoal(String drillId, double? value) async {
    await GoalStore.set(drillId, value);
    notifyListeners();
  }

  // ── Storage and sync ─────────────────────────────────────────────────

  // ── Backup ──────────────────────────────────────────────────────────

  /// The backup file. [modus], [taal] and [yards] come from AppConfig.
  Future<String> buildBackup(
      {String? modus, String? taal, bool? yards}) async {
    final all = await _repo.load();
    return Backup.build(
      sessions: all,
      now: _clock(),
      settings: BackupSettings(
        modus: modus,
        taal: taal,
        yards: yards,
        handicap: manualHandicap,
        handicapZelf: handicapZelf,
        bag: bag,
        customDrills: customDrills,
        goals: Map<String, double>.of(DrillGoals.custom),
        distances: fixedDistances,
      ),
    );
  }

  /// Restores [data]. Merge: everything from both, local settings win.
  /// Replace: the file's sessions and settings. Everything was checked
  /// while reading the file.
  Future<void> restoreBackup(BackupData data, {required bool replace}) =>
      _run(() async {
        final local = await _repo.load();
        final sessions = replace
            ? Backup.replaceSessions(local, data.sessions, now: _clock())
            : Backup.mergeSessions(local, data.sessions);
        await _repo.replaceAll(sessions);
        final s = data.settings;
        final drills = replace
            ? (s.customDrills ?? customDrills)
            : Backup.mergeDrills(customDrills, s.customDrills);
        await CustomDrillStore.save(drills);
        customDrills = drills;
        await GoalStore.replace(replace
            ? (s.goals ?? DrillGoals.custom)
            : Backup.mergeMap(DrillGoals.custom, s.goals));
        final distances = replace
            ? (s.distances ?? fixedDistances)
            : Backup.mergeMap(fixedDistances, s.distances);
        await DistanceStore.save(distances);
        fixedDistances = distances;
        if (s.bag != null && s.bag!.isNotEmpty && replace) {
          await ClubBagService.save(s.bag!);
          bag = await ClubBagService.load();
        }
        if (s.handicap != null && (replace || manualHandicap == null)) {
          // The switch goes with the handicap it belongs to; a file without
          // the switch means off.
          final zelf = s.handicapZelf ?? false;
          final p = await SharedPreferences.getInstance();
          await p.setDouble(handicapKey, s.handicap!);
          await p.setBool(handicapZelfKey, zelf);
          manualHandicap = s.handicap;
          handicapZelf = zelf;
        }
        _applyHandicap();
        await _reload();
        await _finishStrayRuns();
        final run = active;
        if (run != null) {
          club = await ClubBagService.clubFor(run.drill.area, bag);
        }
      }).then((_) {
        if (storage == StorageChoice.google) unawaited(_backgroundSync());
      });

  Future<bool> chooseStorage(StorageChoice choice) async {
    lastStorageError = null;
    if (choice == storage) return true;
    final cloud = _cloud;
    try {
      if (choice == StorageChoice.google) {
        if (cloud == null) return false;
        await _run(() async {
          await cloud.signIn();
          await _choice.save(choice);
          storage = choice;
        });
        await _syncAndRefresh(cloud);
      } else {
        await _run(() async {
          await cloud?.signOut();
          await _choice.save(choice);
          storage = choice;
        });
      }
      return true;
    } catch (e) {
      debugPrint('Changing storage failed: $e');
      final tekst = '$e';
      lastStorageError =
          tekst.length > 300 ? '${tekst.substring(0, 300)}…' : tekst;
      return false;
    }
  }

  Future<SyncOutcome> syncNow() async {
    final cloud = _cloud;
    if (storage != StorageChoice.google || cloud == null) {
      return SyncOutcome.notCloud;
    }
    try {
      return await _syncAndRefresh(cloud);
    } catch (_) {
      return SyncOutcome.failed;
    }
  }

  Future<void> _backgroundSync() async {
    final cloud = _cloud;
    if (cloud == null) return;
    try {
      await _syncAndRefresh(cloud);
    } catch (e) {
      debugPrint('Background sync failed: $e');
    }
  }

  Future<SyncOutcome> _syncAndRefresh(CloudGateway cloud) async {
    final ran = await cloud.synchronize(_repo);
    if (!ran) return SyncOutcome.alreadyRunning;
    await _reload();
    await _finishStrayRuns();
    lastSync = _clock();
    try {
      final rounds = await cloud.loadStrokesGainedRounds();
      sg = rounds.isEmpty ? null : SgProfile.fromRounds(rounds);
    } catch (e) {
      // The link with strokes_gained is a bonus; practice sync succeeded.
      debugPrint('strokes_gained rounds not available: $e');
    }
    try {
      // A missing profile clears the cache; a read error keeps it.
      profileHandicap = await cloud.loadStrokesGainedHandicap();
    } catch (e) {
      debugPrint('strokes_gained handicap not available: $e');
    }
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(lastSyncKey, lastSync!.toIso8601String());
      final profile = sg;
      if (profile == null) {
        await p.remove(sgKey);
      } else {
        await p.setString(sgKey, jsonEncode(profile.toJson()));
      }
      final h = profileHandicap;
      if (h == null) {
        await p.remove(profileHandicapKey);
      } else {
        await p.setDouble(profileHandicapKey, h);
      }
    } catch (_) {
      // Only caches.
    }
    _applyHandicap();
    notifyListeners();
    return SyncOutcome.done;
  }
}
