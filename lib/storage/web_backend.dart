import 'package:shared_preferences/shared_preferences.dart';
import 'storage_backend.dart';
class WebBackend implements StorageBackend {
  static const key='shot_wizard_sessions_v1',backupKey='shot_wizard_sessions_backup_v1';
  @override Future<String?> read() async=>(await SharedPreferences.getInstance()).getString(key);
  @override Future<String?> readBackup() async=>(await SharedPreferences.getInstance()).getString(backupKey);
  @override Future<void> write(String value) async {
    final p=await SharedPreferences.getInstance();
    final old=p.getString(key);
    if(old!=null && !await p.setString(backupKey,old))throw StateError('Backup failed');
    if(!await p.setString(key,value))throw StateError('Save failed');
  }
}
