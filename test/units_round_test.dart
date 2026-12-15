import 'package:flutter_test/flutter_test.dart';
import 'package:golf_practice/models/drill_catalog.dart';
import 'package:golf_practice/services/units.dart';

void main() {
  double yd(double m) => m * Units.yd;
  double ft(double m) => m * Units.ft;

  test('irons carry ladder becomes 150–190 yd', () {
    final d = Units.inYards(DrillCatalog.byId('irons_carry'));
    expect(yd(d.minDistance), closeTo(150, 1e-6));
    expect(yd(d.maxDistance), closeTo(190, 1e-6));
    expect(yd(d.tolerance), closeTo(10, 1e-6));
  });

  test('random putts become 15–50 ft, lag putts 35–50 ft', () {
    final r = Units.inYards(DrillCatalog.byId('putt_random'));
    expect(ft(r.minDistance), closeTo(15, 1e-6));
    expect(ft(r.maxDistance), closeTo(50, 1e-6));
    final l = Units.inYards(DrillCatalog.byId('putt_lag'));
    expect(ft(l.minDistance), closeTo(35, 1e-6));
    expect(ft(l.tolerance), closeTo(3, 1e-6));
  });

  test('every built-in drill gets round numbers and stays valid', () {
    for (final d in DrillCatalog.drills) {
      final r = Units.inYards(d)..validate();
      expect(r.tolerance, greaterThan(0), reason: d.id);
      expect(r.maxDistance, greaterThanOrEqualTo(r.minDistance), reason: d.id);
    }
    final w = Units.inYards(DrillCatalog.byId('wedge_random'));
    expect(yd(w.minDistance), closeTo(35, 1e-6));
    expect(yd(w.maxDistance), closeTo(120, 1e-6));
  });
}
