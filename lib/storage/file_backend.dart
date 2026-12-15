import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'storage_backend.dart';
class FileBackend implements StorageBackend {
  final Directory? overrideDirectory;
  FileBackend({this.overrideDirectory});
  Future<Directory> get directory async {
    final base=overrideDirectory??await getApplicationDocumentsDirectory();
    final dir=Directory('${base.path}/shot_wizard');
    await dir.create(recursive:true);
    return dir;
  }
  Future<File> file(String suffix) async=>File('${(await directory).path}/sessions_v1.$suffix');
  @override Future<String?> read() async {final f=await file('json');return f.existsSync()?f.readAsString():null;}
  @override Future<String?> readBackup() async {final f=await file('bak');return f.existsSync()?f.readAsString():null;}
  @override Future<void> write(String value) async {
    final main=await file('json'),tmp=await file('tmp'),bak=await file('bak');
    await tmp.writeAsString(value,flush:true);
    // A valid previous version is retained for recovery.
    if(await main.exists()) {await main.copy(bak.path);}
    try {await tmp.rename(main.path);} on FileSystemException {
      // Some platforms do not replace an existing destination with rename.
      // Copy is a fallback; the backup remains available.
      await tmp.copy(main.path);await tmp.delete();
    }
  }
}
