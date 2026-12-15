import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'l10n/app_strings.dart';

enum AppModus { licht, donker, systeem }

/// App-wide settings (theme and language). Every setter saves straight
/// away, same pattern as gym_tracker.
class AppConfig extends ChangeNotifier {
  AppModus _modus = AppModus.systeem;
  AppTaal _taal = AppTaal.nederlands;
  Brightness _systeemHelderheid = Brightness.light;
  bool _yards = false;

  static const String modusKey = 'shot_wizard_modus';
  static const String taalKey = 'shot_wizard_taal';

  /// Same key as strokes_gained, so on the website both apps share it.
  static const String yardsKey = 'gebruik_yards';

  AppModus get modus => _modus;
  AppTaal get taal => _taal;
  bool get yards => _yards;

  bool get isDonker => switch (_modus) {
        AppModus.donker => true,
        AppModus.licht => false,
        AppModus.systeem => _systeemHelderheid == Brightness.dark,
      };

  AppStrings get strings => AppStrings(_taal, yards: _yards);

  void zetSysteemHelderheid(Brightness b) {
    if (_systeemHelderheid == b) return;
    _systeemHelderheid = b;
    if (_modus == AppModus.systeem) notifyListeners();
  }

  Future<void> laad() async {
    try {
      final p = await SharedPreferences.getInstance();
      _modus = AppModus.values.firstWhere((m) => m.name == p.getString(modusKey),
          orElse: () => AppModus.systeem);
      _yards = p.getBool(yardsKey) ?? false;
      final taal = p.getString(taalKey);
      if (taal != null) {
        _taal = AppTaal.values.firstWhere((t) => t.name == taal,
            orElse: () => AppTaal.nederlands);
      } else {
        // First run: follow the system language.
        final locales = WidgetsBinding.instance.platformDispatcher.locales;
        final code = locales.isNotEmpty ? locales.first.languageCode : 'nl';
        _taal = code == 'nl' ? AppTaal.nederlands : AppTaal.engels;
      }
    } catch (e) {
      debugPrint('AppConfig.laad: $e');
    }
    notifyListeners();
  }

  Future<void> _bewaar(Future<bool> Function(SharedPreferences p) f) async {
    try {
      await f(await SharedPreferences.getInstance());
    } catch (e) {
      debugPrint('AppConfig bewaren: $e');
    }
  }

  Future<void> setModus(AppModus m) async {
    _modus = m;
    notifyListeners();
    await _bewaar((p) => p.setString(modusKey, m.name));
  }

  Future<void> setYards(bool v) async {
    _yards = v;
    notifyListeners();
    await _bewaar((p) => p.setBool(yardsKey, v));
  }

  Future<void> setTaal(AppTaal t) async {
    _taal = t;
    notifyListeners();
    await _bewaar((p) => p.setString(taalKey, t.name));
  }
}
