abstract class StorageBackend {
  Future<String?> read();
  Future<String?> readBackup();
  Future<void> write(String value);
}
