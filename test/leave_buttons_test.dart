import 'package:flutter_test/flutter_test.dart';
import 'package:golf_practice/models/drill.dart';
import 'package:golf_practice/models/drill_catalog.dart';
import 'package:golf_practice/services/shot_logic.dart';

void main() {
  test('all putting and chipping proximity drills use the buttons', () {
    for (final id in [
      'putt_lag',
      'putt_random',
      'chip_25m',
      'chip_landing',
      'chip_slope',
    ]) {
      expect(LeaveButtons.appliesTo(DrillCatalog.byId(id)), isTrue, reason: id);
    }
  });

  test('carry, hit/miss and make drills keep their own input', () {
    for (final id in [
      'wedge_random',
      'irons_carry',
      'driver_corridor',
      'putt_pressure',
    ]) {
      expect(
        LeaveButtons.appliesTo(DrillCatalog.byId(id)),
        isFalse,
        reason: id,
      );
    }
  });

  test(
    'an own proximity drill with a goal of 5 m or more keeps the text field',
    () {
      const d = Drill(
        id: 'custom_x',
        name: 'Lange chip',
        area: PracticeArea.chipping,
        measurement: MeasurementType.proximity,
        mode: TargetMode.fixed,
        minDistance: 40,
        maxDistance: 40,
        tolerance: 6,
        maxShots: 10,
      );
      expect(LeaveButtons.appliesTo(d), isFalse);
    },
  );

  test('the button values are 0 to 5+ and parse as meters', () {
    expect(LeaveButtons.values, [0, 0.5, 1, 1.5, 2, 3, 4, 5]);
    for (final v in LeaveButtons.values) {
      expect(ShotScoring.parseMeters('$v'), v);
    }
  });
}
