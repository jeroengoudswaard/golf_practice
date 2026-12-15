import 'package:shared_preferences/shared_preferences.dart';
enum StorageChoice { local, google }
class StorageChoiceService {
  static const key = 'shot_wizard_opslag_modus_v1';
  Future<StorageChoice?> load() async {
    final value = (await SharedPreferences.getInstance()).getString(key);
    if (value == 'local') return StorageChoice.local;
    if (value == 'google') return StorageChoice.google;
    return null;
  }
  Future<void> save(StorageChoice choice) async {
    final ok = await (await SharedPreferences.getInstance()).setString(key, choice.name);
    if (!ok) throw StateError('Could not save storage preference');
  }
}
