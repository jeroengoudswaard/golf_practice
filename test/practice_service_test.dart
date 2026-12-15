import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:golf_practice/models/drill.dart';
import 'package:golf_practice/models/drill_catalog.dart';
import 'package:golf_practice/models/drill_goals.dart';
import 'package:golf_practice/models/practice_session.dart';
import 'package:golf_practice/models/practice_shot.dart';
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
    expect(DrillGoals.successGoal('putt_pressure'), 0.40);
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
}
