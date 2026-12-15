import '../models/drill.dart';

/// Round numbers for the built-in drills in yards mode. The catalogue is in
/// meters; converted as-is it gives awkward numbers (140–175 m is 153–191 yd).
/// This rounds the drill in yards and feet and stores the result in meters
/// again, so targets and scoring keep working in meters.
class Units {
  const Units._();

  static const double yd = 1.09361, ft = 3.28084;

  static double _op(double v, double stap) => (v / stap).round() * stap;

  /// 100 yd and up: to 10 yd; 20 yd and up: to 5 yd; below: whole yards.
  static double mooieYards(double y) =>
      y >= 100 ? _op(y, 10) : (y >= 20 ? _op(y, 5) : _op(y, 1));

  /// 10 ft and up: to 5 ft; below: whole feet.
  static double mooieFeet(double f) => f >= 10 ? _op(f, 5) : _op(f, 1);

  static double _afstand(double m, bool green) =>
      green ? mooieFeet(m * ft) / ft : mooieYards(m * yd) / yd;

  /// Tolerance: yards to 5 yd (from 4 yd), feet to whole feet. Never 0.
  static double _marge(double m, bool green) {
    final r = green
        ? _op(m * ft, 1) / ft
        : (m * yd >= 4 ? _op(m * yd, 5) : _op(m * yd, 1)) / yd;
    return r > 0 ? r : m;
  }

  static Drill inYards(Drill d) {
    final doelGreen = d.area == PracticeArea.putting;
    final margeGreen = d.measurement == MeasurementType.proximity ||
        d.measurement == MeasurementType.make;
    return d.copyWith(
      minDistance: _afstand(d.minDistance, doelGreen),
      maxDistance: _afstand(d.maxDistance, doelGreen),
      tolerance: _marge(d.tolerance, margeGreen),
    );
  }
}
