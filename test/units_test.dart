import 'package:flutter_test/flutter_test.dart';
import 'package:golf_practice/l10n/app_strings.dart';
import 'package:golf_practice/models/drill_catalog.dart';

void main() {
  const m = AppStrings(AppTaal.nederlands);
  const y = AppStrings(AppTaal.engels, yards: true);

  test('meters mode is unchanged', () {
    expect(m.meters(2.5), '2,5 m');
    expect(m.meters(2.5, green: true), '2,5 m');
    expect(m.invoerNaarMeters('72'), '72.0');
  });

  test('yards off the green, feet on the green', () {
    expect(y.meters(100), '109 yd');
    expect(y.meters(3, green: true), '10 ft');
    expect(y.eenheid(), 'yd');
    expect(y.eenheid(green: true), 'ft');
  });

  test('typed yards are stored as meters', () {
    expect(double.parse(y.invoerNaarMeters('109.361')), closeTo(100, 0.001));
    expect(y.invoerNaarMeters('abc'), 'abc');
  });

  test('putting targets and leave distances are on the green', () {
    final putt = DrillCatalog.byId('putt_lag');
    final chip = DrillCatalog.byId('chip_25m');
    expect(AppStrings.doelOpGreen(putt), isTrue);
    expect(AppStrings.doelOpGreen(chip), isFalse);
    expect(AppStrings.uitslagOpGreen(chip), isTrue);
    expect(y.drillMeta(putt), startsWith('33–49 ft'));
    expect(y.regel(chip), contains('10 ft'));
  });
}
