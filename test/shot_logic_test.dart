import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:golf_practice/models/drill.dart';
import 'package:golf_practice/models/drill_catalog.dart';
import 'package:golf_practice/services/shot_logic.dart';

void main() {
  group('TargetPlanner', () {
    test('fixed drill always uses its distance', () {
      final drill = DrillCatalog.byId('chip_25m');
      for (var i = 0; i < 5; i++) {
        expect(TargetPlanner.next(drill, i, Random(i)), 25);
      }
    });

    test('ladder goes up in five steps and back down', () {
      final drill = DrillCatalog.byId('wedge_ladder'); // 30-110
      final targets = [
        for (var i = 0; i < 11; i++) TargetPlanner.next(drill, i, Random(1))
      ];
      expect(targets, [30, 46, 62, 78, 94, 110, 94, 78, 62, 46, 30]);
    });

    test('random target stays inside the range and is rounded to 1 m', () {
      final drill = DrillCatalog.byId('wedge_random'); // 30-110
      final random = Random(42);
      for (var i = 0; i < 200; i++) {
        final t = TargetPlanner.next(drill, i, random);
        expect(t, inInclusiveRange(30, 110));
        expect(t, t.roundToDouble());
      }
    });

    test('short random putts are rounded to 0.5 m, not whole metres', () {
      final drill = DrillCatalog.byId('putt_pressure'); // 2-3 m
      final seen = <double>{};
      final random = Random(3);
      for (var i = 0; i < 100; i++) {
        final t = TargetPlanner.next(drill, i, random);
        expect(t * 2, (t * 2).roundToDouble());
        seen.add(t);
      }
      expect(seen, containsAll(<double>[2, 2.5, 3]));
    });
  });

  group('ShotScoring', () {
    test('carry is a success within tolerance of the target', () {
      final drill = DrillCatalog.byId('wedge_random'); // tolerance 5
      expect(ShotScoring.success(drill, target: 70, measured: 74.9), isTrue);
      expect(ShotScoring.success(drill, target: 70, measured: 65), isTrue);
      expect(ShotScoring.success(drill, target: 70, measured: 76), isFalse);
    });

    test('proximity is a success when the leave is within tolerance', () {
      final drill = DrillCatalog.byId('chip_25m'); // tolerance 3
      expect(ShotScoring.success(drill, target: 25, measured: 2.5), isTrue);
      expect(ShotScoring.success(drill, target: 25, measured: 3.5), isFalse);
    });

    test('Hit/Miss drills use the tap', () {
      final drill = DrillCatalog.byId('driver_corridor');
      expect(ShotScoring.success(drill, target: 205, hit: true), isTrue);
      expect(ShotScoring.success(drill, target: 205, hit: false), isFalse);
    });

    test('parse accepts a comma and rejects nonsense', () {
      expect(ShotScoring.parseMeters('72'), 72);
      expect(ShotScoring.parseMeters(' 2,5 '), 2.5);
      expect(ShotScoring.parseMeters(''), isNull);
      expect(ShotScoring.parseMeters('abc'), isNull);
      expect(ShotScoring.parseMeters('-1'), isNull);
      expect(ShotScoring.parseMeters('501'), isNull);
      expect(ShotScoring.parseMeters('NaN'), isNull);
    });
  });

  test('tolerance is only shown for measured drills', () {
    expect(DrillCatalog.byId('putt_pressure').isMeasured, isFalse);
    expect(DrillCatalog.byId('driver_corridor').isMeasured, isFalse);
    expect(DrillCatalog.byId('wedge_random').isMeasured, isTrue);
    expect(DrillCatalog.byId('chip_25m').measurement,
        MeasurementType.proximity);
  });
}
