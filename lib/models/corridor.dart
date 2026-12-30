import 'drill.dart';

/// Corridor drills: Hit = the ball finishes inside a corridor around the
/// target line. The corridor is narrower for shorter clubs.
class Corridor {
  const Corridor._();

  /// Built-in corridor drills. 'irons_gate' keeps its old id: it is stored
  /// in every session.
  static const Set<String> drillIds = {
    'driver_corridor',
    'woods_corridor',
    'irons_gate',
  };

  static bool appliesTo(Drill d) => drillIds.contains(d.id);

  /// Meters left and right of the target line, per club.
  static const Map<String, double> _halfWidth = {
    'D': 20,
    '3W': 18, '5W': 17, '7W': 16,
    '2H': 17, '3H': 16, '4H': 15, '5H': 14,
    '2i': 17, '3i': 16, '4i': 15, '5i': 14, '6i': 13,
    '7i': 12, '8i': 11, '9i': 10,
    'PW': 8, 'GW': 7, 'SW': 6, 'LW': 5,
  };

  /// Clubs outside the table (the putter) get the 7-iron's corridor.
  static double halfWidth(String clubId) => _halfWidth[clubId] ?? 12;

  /// A typical carry per club in meters, for clubs without enough carry
  /// data of the player's own (always for the driver: no carry drill).
  static const Map<String, double> _defaultCarry = {
    'D': 200,
    '3W': 180, '5W': 170, '7W': 160,
    '2H': 175, '3H': 170, '4H': 160, '5H': 150,
    '2i': 170, '3i': 165, '4i': 155, '5i': 150, '6i': 140,
    '7i': 130, '8i': 120, '9i': 110,
    'PW': 100, 'GW': 90, 'SW': 75, 'LW': 60,
  };

  /// The target for [clubId]: the player's average carry with that club
  /// ([averages], from ClubCarry), else a typical carry.
  static double target(String clubId, Map<String, int> averages) =>
      averages[clubId]?.toDouble() ?? _defaultCarry[clubId] ?? 130;
}
