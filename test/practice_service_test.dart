import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:golf_practice/models/drill.dart';
import 'package:golf_practice/models/drill_catalog.dart';
import 'package:golf_practice/models/drill_levels.dart';
import 'package:golf_practice/models/drill_goals.dart';
import 'package:golf_practice/models/practice_session.dart';
import 'package:golf_practice/models/practice_shot.dart';
import 'package:golf_practice/models/shot_shape.dart';
import 'package:golf_practice/services/shot_logic.dart';
import 'package:golf_practice/services/backup.dart';
import 'package:golf_practice/services/cloud.dart';
import 'package:golf_practice/services/practice_service.dart';
import 'package:golf_practice/services/storage_choice.dart';
import 'package:golf_practice/storage/memory_backend.dart';
import 'package:golf_practice/storage/practice_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeCloud implements CloudGateway {
  bool signedIn = false;
  bool failSignIn = false;
  int syncs = 0;
  bool busy = false;
  List<Map<String, dynamic>> rounds = [];
  double? profileHandicap;
  bool failProfile = false;

  @override
  Future<void> signIn() async {
    if (failSignIn) throw StateError('cancelled');
    signedIn = true;
  }

  @override
  Future<void> signOut() async => signedIn = false;

  @override
  Future<bool> synchronize(PracticeRepository repository) async {
    if (busy) return false;
    syncs++;
    return true;
  }

  @override
  Future<List<Map<String, dynamic>>> loadStrokesGainedRounds() async => rounds;

  @override
  Future<double?> loadStrokesGainedHandicap() async {
    if (failProfile) throw StateError('offline');
    return profileHandicap;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MemoryBackend backend;
  late FakeCloud cloud;
  var now = DateTime.utc(2026, 12, 15, 10);

  PracticeService make({bool withCloud = true}) => PracticeService(
        repository: PracticeRepository(backend),
        cloud: withCloud ? () => cloud : null,
        random: Random(7),
        clock: () => now,
      );

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    backend = MemoryBackend();
    cloud = FakeCloud();
    now = DateTime.utc(2026, 12, 15, 10);
    DrillGoals.custom.clear();
  });

  test('fresh start: local storage, no session, recommendations ready',
      () async {
    final service = make();
    await service.load();
    expect(service.loaded, isTrue);
    expect(service.storage, StorageChoice.local);
    expect(service.active, isNull);
    expect(service.recommendations, isNotEmpty);
  });

  test('start saves a session with its first target and the area club',
      () async {
    final service = make();
    await service.load();
    await service.start(DrillCatalog.byId('chip_25m'));
    expect(service.active, isNotNull);
    expect(service.active!.nextTarget, 25);
    expect(service.club, 'PW');

    // The target survives a restart (bug: it used to change).
    final again = make();
    await again.load();
    expect(again.active!.nextTarget, 25);
  });

  test('a measured shot is scored and the next target is stored', () async {
    final service = make();
    await service.load();
    await service.start(DrillCatalog.byId('wedge_random'));
    final target = service.active!.nextTarget!;
    expect(await service.recordShot(measured: '${target + 2}'),
        ShotOutcome.saved);
    final shot = service.active!.shots.single;
    expect(shot.success, isTrue);
    expect(shot.measuredMeters, target + 2);
    expect(shot.clubId, 'GW');
    expect(service.active!.nextTarget, isNotNull);
  });

  test('an invalid distance is refused and nothing is saved', () async {
    final service = make();
    await service.load();
    await service.start(DrillCatalog.byId('wedge_random'));
    expect(await service.recordShot(measured: 'abc'),
        ShotOutcome.invalidMeasurement);
    expect(await service.recordShot(measured: ''),
        ShotOutcome.invalidMeasurement);
    expect(service.active!.shots, isEmpty);
  });

  test('Hit/Miss and contact are saved; contact resets after the shot',
      () async {
    final service = make();
    await service.load();
    await service.start(DrillCatalog.byId('driver_corridor'));
    service.setContact(Contact.thin);
    await service.recordShot(hit: false);
    final shot = service.active!.shots.single;
    expect(shot.success, isFalse);
    expect(shot.contact, Contact.thin);
    expect(service.contact, isNull);
  });

  test('the shot limit is enforced', () async {
    final service = make();
    await service.load();
    await service.start(DrillCatalog.byId('wedge_three')); // 10 shots
    for (var i = 0; i < 10; i++) {
      expect(await service.recordShot(hit: true), ShotOutcome.saved);
    }
    expect(await service.recordShot(hit: true), ShotOutcome.limitReached);
    expect(service.active!.shots.length, 10);
  });

  test('a shot can be corrected: the result is scored again', () async {
    final service = make();
    await service.load();
    await service.start(DrillCatalog.byId('chip_25m'));
    await service.recordShot(measured: '7,2'); // typo: miss
    final session = service.active!;
    final shot = session.shots.single;
    expect(shot.success, isFalse);
    now = now.add(const Duration(minutes: 1));
    expect(
        await service.editShot(session.id, shot.id,
            measured: '2', contact: Contact.clean),
        ShotOutcome.saved);
    final fixed = service.active!.shots.single;
    expect(fixed.measuredMeters, 2);
    expect(fixed.success, isTrue);
    expect(fixed.contact, Contact.clean);
    expect(fixed.editedAt, now);
  });

  test('a removed shot can be restored (undo)', () async {
    final service = make();
    await service.load();
    await service.start(DrillCatalog.byId('driver_corridor'));
    await service.recordShot(hit: true);
    await service.recordShot(hit: false);
    final id = service.active!.id;
    final first = service.active!.shots.first;
    final removed = await service.removeShot(id, first.id);
    expect(removed, isNotNull);
    expect(service.active!.shots.length, 1);
    expect(service.active!.removedShotIds, [first.id]);
    await service.restoreShot(id, removed!);
    expect(service.active!.shots.map((s) => s.id).first, first.id);
    expect(service.active!.removedShotIds, isEmpty);
  });

  test('finish returns the finished session; abort deletes it', () async {
    final service = make();
    await service.load();
    await service.start(DrillCatalog.byId('driver_corridor'));
    await service.recordShot(hit: true);
    final done = await service.finish();
    expect(done!.status, SessionStatus.completed);
    expect(service.active, isNull);
    expect(service.finished.single.id, done.id);

    await service.start(DrillCatalog.byId('driver_corridor'));
    await service.abort();
    expect(service.active, isNull);
    expect(service.sessions.length, 1);
  });

  test('deleting a session can be undone', () async {
    final service = make();
    await service.load();
    await service.start(DrillCatalog.byId('driver_corridor'));
    final done = await service.finish();
    await service.deleteSession(done!.id);
    expect(service.finished, isEmpty);
    await service.restoreSession(done.id);
    expect(service.finished.single.id, done.id);
  });

  test('two unfinished sessions: the older one is finished on load',
      () async {
    final repo = PracticeRepository(backend);
    final drill = DrillCatalog.byId('driver_corridor');
    await repo.upsert(PracticeSession(
        id: 'old', drill: drill, startedAt: now, updatedAt: now));
    final later = now.add(const Duration(hours: 1));
    await repo.upsert(PracticeSession(
        id: 'new', drill: drill, startedAt: later, updatedAt: later));
    final service = make();
    await service.load();
    expect(service.active!.id, 'new');
    final old = service.sessions.firstWhere((s) => s.id == 'old');
    expect(old.status, SessionStatus.completed);
  });

  test('switching to cloud signs in and syncs; back to local signs out',
      () async {
    final service = make();
    await service.load();
    expect(await service.chooseStorage(StorageChoice.google), isTrue);
    expect(cloud.signedIn, isTrue);
    expect(cloud.syncs, 1);
    expect(service.storage, StorageChoice.google);
    expect(await service.chooseStorage(StorageChoice.local), isTrue);
    expect(cloud.signedIn, isFalse);
    expect(service.storage, StorageChoice.local);
  });

  test('a failed sign-in keeps local storage', () async {
    cloud.failSignIn = true;
    final service = make();
    await service.load();
    expect(await service.chooseStorage(StorageChoice.google), isFalse);
    expect(service.storage, StorageChoice.local);
    expect(service.lastStorageError, isNotNull);
    cloud.failSignIn = false;
    expect(await service.chooseStorage(StorageChoice.google), isTrue);
    expect(service.lastStorageError, isNull);
  });

  test('without Firebase, cloud storage is refused', () async {
    final service = make(withCloud: false);
    await service.load();
    expect(service.cloudAvailable, isFalse);
    expect(await service.chooseStorage(StorageChoice.google), isFalse);
  });

  test('sync reports a sync that was already running', () async {
    final service = make();
    await service.load();
    await service.chooseStorage(StorageChoice.google);
    cloud.busy = true;
    expect(await service.syncNow(), SyncOutcome.alreadyRunning);
    cloud.busy = false;
    expect(await service.syncNow(), SyncOutcome.done);
    expect(service.lastSync, now);
  });

  test('strokes_gained rounds steer the recommendation', () async {
    Map<String, dynamic> round(int day) => {
          'datum': '2026-12-0$day',
          'holes': [
            {
              'slagen': [
                {'categorie': 'putting', 'strokesGained': -3.0},
              ],
            },
          ],
        };
    cloud.rounds = [round(1), round(2), round(3)];
    final service = make();
    await service.load();
    await service.chooseStorage(StorageChoice.google);
    expect(service.sg, isNotNull);
    expect(service.recommendations.first.drill.area, PracticeArea.putting);
  });

  test('corridor: the target follows the club and your carry', () async {
    final service = make();
    await service.load();
    // Three 7-iron carries in a carry drill: average 142 m.
    await service.start(DrillCatalog.byId('irons_carry'));
    await service.selectClub('7i');
    for (final c in ['140', '142', '144']) {
      await service.recordShot(measured: c);
    }
    await service.finish();
    expect(service.corridorTarget('7i'), 142);

    final corridor = DrillCatalog.byId('irons_gate');
    expect(PracticeService.canSetDistance(corridor), isFalse);
    await service.start(corridor);
    await service.selectClub('7i');
    await service.recordShot(hit: true);
    await service.selectClub('PW');
    await service.recordShot(hit: false);
    final shots = service.active!.shots;
    expect(shots[0].targetMeters, 142);
    expect(shots[1].targetMeters, 100); // no PW carries: a typical carry
  });

  test('custom drills are saved, listed and removable', () async {
    final service = make();
    await service.load();
    final drill = service.newCustomDrill(name: 'Bunker 15 m');
    await service.saveCustomDrill(drill.copyWith(
        area: PracticeArea.chipping,
        measurement: MeasurementType.proximity,
        minDistance: 15,
        maxDistance: 15,
        tolerance: 3));
    expect(service.drills.where((d) => d.isCustom).single.name, 'Bunker 15 m');
    final again = make();
    await again.load();
    expect(again.drills.where((d) => d.isCustom).length, 1);
    await again.deleteCustomDrill(drill.id);
    expect(again.drills.where((d) => d.isCustom), isEmpty);
  });

  test('own goal replaces the built-in goal and can be cleared', () async {
    final service = make();
    await service.load();
    await service.setGoal('putt_pressure', 0.6);
    expect(DrillGoals.successGoal('putt_pressure'), 0.6);
    final again = make();
    await again.load();
    expect(DrillGoals.successGoal('putt_pressure'), 0.6);
    await again.setGoal('putt_pressure', null);
    // Back to the default: two stars for the handicap.
    expect(DrillGoals.successGoal('putt_pressure'),
        DrillLevels.goal('putt_pressure', DrillGoals.handicap));
  });

  test('club choice is remembered per area', () async {
    final service = make();
    await service.load();
    await service.start(DrillCatalog.byId('wedge_random'));
    await service.selectClub('SW');
    await service.abort();
    await service.start(DrillCatalog.byId('wedge_ladder'));
    expect(service.club, 'SW');
  });

  test('shape drill: each shot stores the called shape and the miss type',
      () async {
    final service = make();
    await service.load();
    final drill = DrillCatalog.byId('driver_shape_ladder');
    await service.start(drill);
    expect(service.nextShape, ShotShape.maxFade);
    await service.recordShot(hit: true, miss: ShapeMiss.tooMuch);
    expect(service.nextShape, ShotShape.fade);
    await service.recordShot(hit: false, miss: ShapeMiss.wrongWay);
    final shots = service.active!.shots;
    expect(shots[0].shape, ShotShape.maxFade);
    expect(shots[0].success, isTrue);
    expect(shots[0].shapeMiss, isNull); // a hit has no miss type
    expect(shots[1].shape, ShotShape.fade);
    expect(shots[1].success, isFalse);
    expect(shots[1].shapeMiss, ShapeMiss.wrongWay);

    // Editing to a hit clears the miss type; to a miss sets it.
    await service.editShot(service.active!.id, shots[1].id, hit: true);
    expect(service.active!.shots[1].shapeMiss, isNull);
    await service.editShot(service.active!.id, shots[1].id,
        hit: false, miss: ShapeMiss.tooLittle);
    expect(service.active!.shots[1].success, isFalse);
    expect(service.active!.shots[1].shapeMiss, ShapeMiss.tooLittle);
  });

  test('call the shape follows the planner for this session', () async {
    final service = make();
    await service.load();
    final drill = DrillCatalog.byId('driver_shape_call');
    await service.start(drill);
    final id = service.active!.id;
    for (var i = 0; i < 4; i++) {
      expect(service.nextShape, ShapePlanner.next(drill, id, i));
      await service.recordShot(hit: true);
    }
    expect(service.active!.shots.map((s) => s.shape),
        [for (var i = 0; i < 4; i++) ShapePlanner.next(drill, id, i)]);
  });

  test('other drills have no shape', () async {
    final service = make();
    await service.load();
    await service.start(DrillCatalog.byId('driver_corridor'));
    expect(service.nextShape, isNull);
    await service.recordShot(hit: true);
    expect(service.active!.shots.single.shape, isNull);
  });

  group('handicap', () {
    tearDown(() => DrillGoals.handicap = DrillLevels.defaultHandicap);

    test('without a handicap HCP 36 is assumed', () async {
      final service = make();
      await service.load();
      expect(service.handicap, DrillLevels.defaultHandicap);
      expect(service.handicapSource, HandicapSource.assumed);
      expect(DrillGoals.handicap, DrillLevels.defaultHandicap);
    });

    test('a manual handicap is saved and sets the goals', () async {
      final service = make();
      await service.load();
      await service.setHandicap(14.2);
      expect(service.handicap, 14.2);
      expect(service.handicapSource, HandicapSource.manual);
      expect(DrillGoals.handicap, 14.2);
      DrillGoals.handicap = 36;
      final again = make();
      await again.load();
      expect(again.handicap, 14.2);
      expect(DrillGoals.handicap, 14.2);
      await again.setHandicap(null);
      expect(again.handicapSource, HandicapSource.assumed);
      expect(() => again.setHandicap(80), throwsArgumentError);
    });

    test('the handicap of the latest strokes_gained round wins', () async {
      cloud.rounds = [
        {'datum': '2026-12-01', 'handicapIndex': 11.8, 'holes': []},
      ];
      final service = make();
      await service.load();
      await service.setHandicap(20);
      await service.chooseStorage(StorageChoice.google);
      expect(service.handicap, 11.8);
      expect(service.handicapSource, HandicapSource.latestRound);
      expect(service.manualHandicap, 20);
      expect(DrillGoals.handicap, 11.8);
    });

    test('off: the calculated handicap wins over the latest round and own',
        () async {
      cloud.rounds = [
        {'datum': '2026-12-01', 'handicapIndex': 11.8, 'holes': []},
      ];
      cloud.profileHandicap = 13.4;
      final service = make();
      await service.load();
      await service.setHandicap(20);
      await service.chooseStorage(StorageChoice.google);
      expect(service.handicapZelf, isFalse);
      expect(service.handicap, 13.4);
      expect(service.handicapSource, HandicapSource.strokesGained);
      expect(DrillGoals.handicap, 13.4);

      // Cached: also after a restart, before any sync.
      cloud.failProfile = true;
      final again = make();
      await again.load();
      expect(again.handicap, 13.4);
    });

    test('the calculated handicap works without rounds', () async {
      cloud.profileHandicap = 9.1;
      final service = make();
      await service.load();
      await service.chooseStorage(StorageChoice.google);
      expect(service.sg, isNull);
      expect(service.handicap, 9.1);
    });

    test('a read error keeps the cached handicap; a missing profile clears it',
        () async {
      cloud.profileHandicap = 13.4;
      final service = make();
      await service.load();
      await service.chooseStorage(StorageChoice.google);
      cloud.failProfile = true;
      expect(await service.syncNow(), SyncOutcome.done);
      expect(service.handicap, 13.4);
      cloud.failProfile = false;
      cloud.profileHandicap = null;
      await service.syncNow();
      expect(service.profileHandicap, isNull);
      expect(service.handicapSource, HandicapSource.assumed);
      final again = make();
      await again.load();
      expect(again.profileHandicap, isNull);
    });

    test('on: the own handicap wins, also after a sync and a restart',
        () async {
      cloud.profileHandicap = 13.4;
      final service = make();
      await service.load();
      await service.chooseStorage(StorageChoice.google);
      await service.setHandicap(18);
      await service.setHandicapZelf(true);
      expect(service.handicap, 18);
      expect(service.handicapSource, HandicapSource.manual);
      await service.syncNow();
      expect(service.handicap, 18);
      expect(DrillGoals.handicap, 18);

      final again = make();
      await again.load();
      expect(again.handicapZelf, isTrue);
      expect(again.handicap, 18);

      // Off again: strokes_gained applies; the own handicap stays saved.
      await again.setHandicapZelf(false);
      expect(again.handicap, 13.4);
      expect(again.manualHandicap, 18);
    });

    test('the switch needs an own handicap; clearing turns it off', () async {
      final service = make();
      await service.load();
      expect(() => service.setHandicapZelf(true), throwsStateError);
      await service.setHandicap(18);
      await service.setHandicapZelf(true);
      await service.setHandicap(null);
      expect(service.handicapZelf, isFalse);
      final again = make();
      await again.load();
      expect(again.handicapZelf, isFalse);
    });
  });

  group('backup', () {
    tearDown(() => DrillGoals.handicap = DrillLevels.defaultHandicap);

    test('a backup restores sessions, drills, goals and handicap elsewhere',
        () async {
      final service = make(withCloud: false);
      await service.load();
      await service.start(DrillCatalog.byId('driver_corridor'));
      await service.recordShot(hit: true);
      await service.finish();
      await service.setGoal('driver_corridor', 0.6);
      await service.setHandicap(12);
      await service.setHandicapZelf(true);
      await service.setFixedDistance('wedge_three', 80);
      final text = await service.buildBackup(modus: 'donker', taal: 'engels');

      // A new, empty device.
      SharedPreferences.setMockInitialValues({});
      backend = MemoryBackend();
      DrillGoals.custom.clear();
      final other = make(withCloud: false);
      await other.load();
      final data = Backup.parse(text);
      expect(data.settings.modus, 'donker');
      await other.restoreBackup(data, replace: false);
      expect(other.finished.length, 1);
      expect(DrillGoals.custom['driver_corridor'], 0.6);
      expect(other.manualHandicap, 12);
      expect(other.handicapZelf, isTrue);
      expect(other.fixedDistances['wedge_three'], 80);
    });

    test('a backup without the switch restores it as off', () async {
      final service = make(withCloud: false);
      await service.load();
      await service.setHandicap(18);
      await service.setHandicapZelf(true);
      final old = Backup.build(
        sessions: const [],
        now: now,
        settings: const BackupSettings(handicap: 12),
      );
      await service.restoreBackup(Backup.parse(old), replace: true);
      expect(service.manualHandicap, 12);
      expect(service.handicapZelf, isFalse);
    });

    test('replace hides sessions that are not in the file', () async {
      final service = make(withCloud: false);
      await service.load();
      final text = await service.buildBackup(); // empty
      await service.start(DrillCatalog.byId('driver_corridor'));
      await service.recordShot(hit: true);
      await service.finish();
      expect(service.finished.length, 1);
      await service.restoreBackup(Backup.parse(text), replace: true);
      expect(service.finished, isEmpty);
      await service.restoreBackup(Backup.parse(text), replace: false);
      expect(service.finished, isEmpty); // merge keeps the deletion
    });
  });
}
