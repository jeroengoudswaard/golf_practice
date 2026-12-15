import 'package:flutter_test/flutter_test.dart';
import 'package:golf_practice/models/drill.dart';
import 'package:golf_practice/models/drill_catalog.dart';
import 'package:golf_practice/models/practice_session.dart';
import 'package:golf_practice/models/practice_shot.dart';
import 'package:golf_practice/models/shot_shape.dart';
import 'package:golf_practice/services/practice_stats.dart';
import 'package:golf_practice/services/shot_logic.dart';

void main() {
  final call = DrillCatalog.byId('driver_shape_call');
  final ladder = DrillCatalog.byId('driver_shape_ladder');

  group('catalog', () {
    test('driver random length is replaced by two shape drills', () {
      final ids = DrillCatalog.drills.map((d) => d.id);
      expect(ids, isNot(contains('driver_random')));
      expect(ids, isNot(contains('irons_random')));
      final irons = DrillCatalog.byId('irons_shape_call');
      expect(irons.shape, isTrue);
      expect(irons.area, PracticeArea.longIrons);
      expect(irons.mode, TargetMode.random);
      expect(call.shape, isTrue);
      expect(ladder.shape, isTrue);
      expect(call.mode, TargetMode.random);
      expect(ladder.mode, TargetMode.ladder);
      expect(ladder.maxShots, 20);
      expect(DrillCatalog.byId('woods_corridor').shape, isFalse);
    });

    test('shape flag survives JSON, and old drills read without it', () {
      expect(Drill.fromJson(call.toJson()).shape, isTrue);
      final json = DrillCatalog.byId('driver_corridor').toJson();
      expect(json.containsKey('shape'), isFalse);
      expect(Drill.fromJson(json).shape, isFalse);
    });
  });

  group('ShapePlanner', () {
    test('ladder runs from max fade to max draw, four times', () {
      final shapes = [for (var i = 0; i < 10; i++) ShapePlanner.next(ladder, 's', i)];
      expect(shapes, [
        ShotShape.maxFade, ShotShape.fade, ShotShape.straight, ShotShape.draw, ShotShape.maxDraw,
        ShotShape.maxFade, ShotShape.fade, ShotShape.straight, ShotShape.draw, ShotShape.maxDraw,
      ]);
    });

    test('call the shape picks only fade or draw, both, and stays the same', () {
      final shapes = [for (var i = 0; i < 40; i++) ShapePlanner.next(call, 'abc-123', i)];
      expect(shapes.toSet(), {ShotShape.fade, ShotShape.draw});
      final again = [for (var i = 0; i < 40; i++) ShapePlanner.next(call, 'abc-123', i)];
      expect(again, shapes);
      final other = [for (var i = 0; i < 40; i++) ShapePlanner.next(call, 'xyz-789', i)];
      expect(other, isNot(shapes));
    });

    test('never more than three of the same shape in a row', () {
      for (final id in ['a', 'b', 'c', 'd', 'e', 'f']) {
        final shapes = [for (var i = 0; i < 60; i++) ShapePlanner.next(call, id, i)];
        var run = 1;
        for (var i = 1; i < shapes.length; i++) {
          run = shapes[i] == shapes[i - 1] ? run + 1 : 1;
          expect(run, lessThanOrEqualTo(3));
        }
      }
    });

    test('non-shape drills have no shape', () {
      expect(ShapePlanner.next(DrillCatalog.byId('driver_corridor'), 's', 0), isNull);
    });
  });

  group('shot', () {
    test('shape and miss type survive JSON; old shots read without them', () {
      const shot = PracticeShot(
          id: 'x', index: 0, clubId: 'D', targetMeters: 210, success: false,
          shape: ShotShape.draw, shapeMiss: ShapeMiss.wrongWay);
      final back = PracticeShot.fromJson(shot.toJson());
      expect(back.shape, ShotShape.draw);
      expect(back.shapeMiss, ShapeMiss.wrongWay);
      const old = PracticeShot(id: 'y', index: 0, clubId: 'D', targetMeters: 210);
      expect(old.toJson().containsKey('shape'), isFalse);
      expect(PracticeShot.fromJson(old.toJson()).shape, isNull);
    });

    test('a hit clears the miss type when edited', () {
      const shot = PracticeShot(
          id: 'x', index: 0, clubId: 'D', targetMeters: 210, success: false,
          shape: ShotShape.fade, shapeMiss: ShapeMiss.tooMuch);
      final hit = shot.copyWith(success: true, clearShapeMiss: true);
      expect(hit.shapeMiss, isNull);
      expect(hit.shape, ShotShape.fade);
    });
  });

  group('ShapeStats', () {
    PracticeShot s(int i, ShotShape shape, {ShapeMiss? miss}) => PracticeShot(
        id: 'p$i', index: i, clubId: 'D', targetMeters: 210,
        success: miss == null && i >= 0, shape: shape, shapeMiss: miss);

    test('hits and misses per shape, with the most common miss', () {
      final session = PracticeSession(
        id: 'a', drill: call,
        startedAt: DateTime(2026), updatedAt: DateTime(2026),
        completedAt: DateTime(2026), status: SessionStatus.completed,
        shots: [
          s(0, ShotShape.fade),
          s(1, ShotShape.fade, miss: ShapeMiss.tooMuch),
          s(2, ShotShape.draw, miss: ShapeMiss.wrongWay),
          s(3, ShotShape.draw, miss: ShapeMiss.wrongWay),
          s(4, ShotShape.draw, miss: ShapeMiss.tooLittle),
          s(5, ShotShape.draw),
        ],
      );
      final stats = ShapeStats.of([session], call.id);
      expect(stats.keys, [ShotShape.fade, ShotShape.draw]);
      expect(stats[ShotShape.fade]!.shots, 2);
      expect(stats[ShotShape.fade]!.hits, 1);
      expect(stats[ShotShape.draw]!.shots, 4);
      expect(stats[ShotShape.draw]!.hits, 1);
      expect(stats[ShotShape.draw]!.mostCommonMiss, ShapeMiss.wrongWay);
      expect(stats[ShotShape.draw]!.misses[ShapeMiss.wrongWay], 2);
    });

    test('deleted and other-drill sessions do not count', () {
      final deleted = PracticeSession(
        id: 'b', drill: call, deleted: true,
        startedAt: DateTime(2026), updatedAt: DateTime(2026),
        shots: [s(0, ShotShape.fade)],
      );
      expect(ShapeStats.of([deleted], call.id), isEmpty);
    });
  });
}
