import 'package:flutter_test/flutter_test.dart';
import 'package:golf_practice/models/drill.dart';
import 'package:golf_practice/models/drill_catalog.dart';
import 'package:golf_practice/models/practice_session.dart';
import 'package:golf_practice/models/practice_shot.dart';
import 'package:golf_practice/services/backup.dart';

void main() {
  final now = DateTime.utc(2026, 12, 16, 10);
  PracticeSession sessie(String id, {int shots = 2, int revision = 1, bool deleted = false}) =>
      PracticeSession(
        id: id,
        drill: DrillCatalog.byId('driver_corridor'),
        startedAt: DateTime.utc(2026, 12, 1),
        updatedAt: DateTime.utc(2026, 12, 1),
        completedAt: DateTime.utc(2026, 12, 1),
        status: SessionStatus.completed,
        revision: revision,
        deleted: deleted,
        shots: [
          for (var i = 0; i < shots; i++)
            PracticeShot(id: '$id-$i', index: i, clubId: 'D', targetMeters: 205, success: true),
        ],
      );
  const eigen = Drill(
      id: 'custom_1', name: 'Bunker', area: PracticeArea.chipping,
      measurement: MeasurementType.proximity, mode: TargetMode.fixed,
      minDistance: 15, maxDistance: 15, tolerance: 3, maxShots: 10);

  test('a backup holds sessions and every setting, and reads back', () {
    final text = Backup.build(
      sessions: [sessie('a'), sessie('b', deleted: true)],
      settings: const BackupSettings(
        modus: 'donker', taal: 'engels', yards: true, handicap: 14.2,
        bag: ['D', '7i', 'P'], customDrills: [eigen],
        goals: {'driver_corridor': 0.6}, distances: {'wedge_three': 80},
      ),
      now: now,
    );
    expect(text, contains('"aantalSessies": 1'));
    final data = Backup.parse(text);
    expect(data.sessions.map((s) => s.id), ['a', 'b']);
    expect(data.sessions[1].deleted, isTrue);
    expect(data.skipped, 0);
    expect(data.date, now);
    final s = data.settings;
    expect(s.modus, 'donker');
    expect(s.taal, 'engels');
    expect(s.yards, isTrue);
    expect(s.handicap, 14.2);
    expect(s.bag, ['D', '7i', 'P']);
    expect(s.customDrills!.single.name, 'Bunker');
    expect(s.goals, {'driver_corridor': 0.6});
    expect(s.distances, {'wedge_three': 80});
  });

  test('a file that is not a Shot Wizard backup is refused', () {
    expect(() => Backup.parse('nonsense'), throwsFormatException);
    expect(() => Backup.parse('{"versie":1,"rondes":[]}'), throwsFormatException);
    expect(() => Backup.parse('{"app":"shot_wizard","versie":99,"sessies":[]}'),
        throwsFormatException);
  });

  test('damaged sessions are skipped and counted, not fatal', () {
    final good = Backup.build(sessions: [sessie('a')],
        settings: const BackupSettings(), now: now);
    final broken = good.replaceFirst('"sessies": [', '"sessies": [{"id": ""},');
    final data = Backup.parse(broken);
    expect(data.sessions.single.id, 'a');
    expect(data.skipped, 1);
  });

  test('merge keeps both and joins the same session without losing shots', () {
    final local = [sessie('a', shots: 2, revision: 3), sessie('b')];
    final file = [sessie('a', shots: 4, revision: 2), sessie('c')];
    final merged = Backup.mergeSessions(local, file);
    expect(merged.map((s) => s.id).toSet(), {'a', 'b', 'c'});
    expect(merged.firstWhere((s) => s.id == 'a').shots.length, 4);
  });

  test('replace keeps only the file, and marks the rest deleted for the sync', () {
    final local = [sessie('a', revision: 5), sessie('b')];
    final file = [sessie('a', shots: 1, revision: 1), sessie('c')];
    final result = Backup.replaceSessions(local, file, now: now);
    final visible = result.where((s) => !s.deleted).map((s) => s.id).toSet();
    expect(visible, {'a', 'c'});
    final b = result.firstWhere((s) => s.id == 'b');
    expect(b.deleted, isTrue);
    final a = result.firstWhere((s) => s.id == 'a');
    expect(a.shots.length, 1);
    expect(a.revision, greaterThan(5));
    for (final s in result) {
      s.validate();
    }
  });

  test('merge of goals, distances and drills: local wins, the file fills gaps', () {
    expect(Backup.mergeMap({'x': 1}, {'x': 2, 'y': 3}), {'x': 1, 'y': 3});
    final other = eigen.copyWith(name: 'Other');
    expect(Backup.mergeDrills([other], [eigen]).single.name, 'Other');
    expect(Backup.mergeDrills([], [eigen]).single.name, 'Bunker');
  });
}
