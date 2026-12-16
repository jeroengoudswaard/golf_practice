import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'backup.dart';

/// How a backup file was saved.
enum SaveResult { shared, savedToFolder, failed }

/// Saving and picking the backup file, as in strokes_gained: the share
/// menu on phones, a download on the web, and the Downloads folder on
/// Windows and Linux (where the share menu does not work for files).
class BackupFile {
  const BackupFile._();

  static bool get _desktop =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.windows ||
          defaultTargetPlatform == TargetPlatform.linux);

  /// Folder the file went to on desktop, for the message.
  static String? lastFolder;

  static Future<SaveResult> save(String json) async {
    try {
      if (_desktop) {
        final dir = await getDownloadsDirectory() ??
            await getApplicationDocumentsDirectory();
        await File('${dir.path}${Platform.pathSeparator}${Backup.fileName}')
            .writeAsString(json);
        lastFolder = dir.path;
        return SaveResult.savedToFolder;
      }
      if (kIsWeb) {
        await SharePlus.instance.share(ShareParams(
          files: [
            XFile.fromData(utf8.encode(json),
                mimeType: 'application/json', name: Backup.fileName)
          ],
          subject: 'Shot Wizard backup',
        ));
        return SaveResult.shared;
      }
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/${Backup.fileName}');
      await file.writeAsString(json);
      await SharePlus.instance.share(ShareParams(
        files: [XFile(file.path, mimeType: 'application/json')],
        subject: 'Shot Wizard backup',
      ));
      return SaveResult.shared;
    } catch (e) {
      debugPrint('BackupFile.save: $e');
      return SaveResult.failed;
    }
  }

  /// The chosen file as text, null when cancelled. Throws when the file
  /// picker or the file cannot be used.
  static Future<String?> pick() async {
    final f = await FilePicker.pickFile(type: FileType.any);
    if (f == null) return null;
    // utf8.decode, not String.fromCharCodes: names with ë or é must survive.
    return utf8.decode(await f.readAsBytes());
  }
}
