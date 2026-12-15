import 'storage_backend.dart';
class MemoryBackend implements StorageBackend {
  String? current, backup;
  bool failWrites=false;
  @override Future<String?> read() async=>current;
  @override Future<String?> readBackup() async=>backup;
  @override Future<void> write(String value) async {
    if(failWrites)throw StateError('Simulated storage failure');
    backup=current;
    current=value;
  }
}
