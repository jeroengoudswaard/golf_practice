import 'storage_backend.dart';
import 'backend_factory_stub.dart' if (dart.library.io) 'backend_factory_io.dart' as platform;
StorageBackend makeStorageBackend()=>platform.makeBackend();
