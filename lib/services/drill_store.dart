import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/drill.dart';
import '../models/drill_goals.dart';

/// The player's own drills, kept on this device.
class CustomDrillStore {
  const CustomDrillStore._();

  static const String key = 'shot_wizard_custom_drills_v1';

  static Future<List<Drill>> load() async {
    try {
      final raw = (await SharedPreferences.getInstance()).getString(key);
      if (raw == null) return [];
      final list = jsonDecode(raw) as List;
      final drills = <Drill>[];
      for (final e in list) {
        try {
          drills.add(Drill.fromJson(Map<String, dynamic>.from(e as Map)));
        } catch (_) {
          // Skip a damaged drill rather than losing all of them.
        }
      }
      return drills;
    } catch (_) {
      return [];
    }
  }

  static Future<void> save(List<Drill> drills) async {
    for (final d in drills) {
      d.validate();
      if (!d.isCustom || d.name == null) {
        throw ArgumentError('Only named custom drills can be saved');
      }
    }
    final ok = await (await SharedPreferences.getInstance())
        .setString(key, jsonEncode(drills.map((d) => d.toJson()).toList()));
    if (!ok) throw StateError('Could not save drills');
  }
}

/// Goals the player set per drill. Loaded into [DrillGoals.custom].
class GoalStore {
  const GoalStore._();

  static const String key = 'shot_wizard_goals_v1';

  static Future<void> load() async {
    DrillGoals.custom.clear();
    try {
      final raw = (await SharedPreferences.getInstance()).getString(key);
      if (raw == null) return;
      final map = jsonDecode(raw) as Map;
      for (final e in map.entries) {
        final v = (e.value as num).toDouble();
        if (v.isFinite && v > 0) DrillGoals.custom[e.key as String] = v;
      }
    } catch (_) {
      DrillGoals.custom.clear();
    }
  }

  /// Replaces all own goals at once (restore from a backup).
  static Future<void> replace(Map<String, double> goals) async {
    final ok = await (await SharedPreferences.getInstance())
        .setString(key, jsonEncode(goals));
    if (!ok) throw StateError('Could not save goals');
    DrillGoals.custom
      ..clear()
      ..addAll(goals);
  }

  /// [value] null removes the own goal, so the built-in goal applies again.
  static Future<void> set(String drillId, double? value) async {
    if (value != null && (!value.isFinite || value <= 0)) {
      throw ArgumentError('Goal must be positive');
    }
    final next = Map<String, double>.of(DrillGoals.custom);
    if (value == null) {
      next.remove(drillId);
    } else {
      next[drillId] = value;
    }
    final ok = await (await SharedPreferences.getInstance())
        .setString(key, jsonEncode(next));
    if (!ok) throw StateError('Could not save goal');
    DrillGoals.custom
      ..clear()
      ..addAll(next);
  }
}

/// Own distances for built-in drills with a fixed target (for example
/// "Wedge to a fixed distance"). Drill id → meters.
class DistanceStore {
  const DistanceStore._();

  static const String key = 'shot_wizard_distances_v1';

  static Future<Map<String, double>> load() async {
    try {
      final raw = (await SharedPreferences.getInstance()).getString(key);
      if (raw == null) return {};
      final map = jsonDecode(raw) as Map;
      return {
        for (final e in map.entries)
          if ((e.value as num).toDouble() > 0 &&
              (e.value as num).toDouble() <= 500)
            e.key as String: (e.value as num).toDouble(),
      };
    } catch (_) {
      return {};
    }
  }

  static Future<void> save(Map<String, double> distances) async {
    final ok = await (await SharedPreferences.getInstance())
        .setString(key, jsonEncode(distances));
    if (!ok) throw StateError('Could not save distance');
  }
}
