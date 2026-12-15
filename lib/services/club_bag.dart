import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/club.dart';
import '../models/drill.dart';

/// The player's bag. Same storage key and format as strokes_gained
/// (ClubService: key 'club_bag_v1', a string list in catalogue order),
/// so the IDs match one to one.
///
/// Note: each app has its own SharedPreferences, so the two bags are not
/// linked automatically. Set the bag once in each app.
class ClubBagService {
  const ClubBagService._();

  static const String bagKey = 'club_bag_v1';
  static const String _lastClubPrefix = 'shot_wizard_last_club_';

  /// Counts up on every bag change.
  static final ValueNotifier<int> bagChanged = ValueNotifier<int>(0);

  static Future<List<String>> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = prefs.getStringList(bagKey);
      if (stored == null || stored.isEmpty) {
        return List<String>.of(GolfClubs.defaultBag);
      }
      final bag = GolfClubs.ordered(stored);
      return bag.isEmpty ? List<String>.of(GolfClubs.defaultBag) : bag;
    } catch (_) {
      return List<String>.of(GolfClubs.defaultBag);
    }
  }

  /// Saves the bag in catalogue order. Throws if nothing valid is left or
  /// if the write fails, so the screen never claims a bag was saved when
  /// it was not.
  static Future<void> save(List<String> clubs) async {
    final ordered = GolfClubs.ordered(clubs);
    if (ordered.isEmpty) {
      throw ArgumentError('A bag needs at least one club');
    }
    final prefs = await SharedPreferences.getInstance();
    final ok = await prefs.setStringList(bagKey, ordered);
    if (!ok) throw StateError('Could not save the bag');
    bagChanged.value++;
  }

  static const Map<PracticeArea, List<String>> _preferred =
      <PracticeArea, List<String>>{
    PracticeArea.driver: <String>['D'],
    PracticeArea.woods: <String>['5W', '3W', '7W', '4H', '3H', '5H', '2H'],
    PracticeArea.longIrons: <String>['5i', '4i', '6i', '3i', '2i', '7i'],
    PracticeArea.wedges: <String>['GW', 'PW', 'SW', 'LW'],
    PracticeArea.chipping: <String>['PW', 'GW', 'SW', 'LW', '9i', '8i'],
    PracticeArea.putting: <String>['P'],
  };

  /// First preferred club for the area that is in the bag.
  static String defaultClubFor(PracticeArea area, List<String> bag) {
    if (area == PracticeArea.putting) return 'P';
    if (bag.isEmpty) return GolfClubs.defaultBag.first;
    for (final club in _preferred[area]!) {
      if (bag.contains(club)) return club;
    }
    final longClubs = area == PracticeArea.driver ||
        area == PracticeArea.woods ||
        area == PracticeArea.longIrons;
    return longClubs ? bag.first : bag.last;
  }

  /// The club last used for this area, if it is still in the bag,
  /// otherwise the default for the area.
  static Future<String> clubFor(PracticeArea area, List<String> bag) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final last = prefs.getString('$_lastClubPrefix${area.name}');
      if (last != null && bag.contains(last)) return last;
    } catch (_) {
      // Fall through to the default.
    }
    return defaultClubFor(area, bag);
  }

  static Future<void> rememberClub(PracticeArea area, String club) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('$_lastClubPrefix${area.name}', club);
    } catch (_) {
      // Not critical: the next session uses the default club.
    }
  }
}
