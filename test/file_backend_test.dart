import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:golf_practice/storage/file_backend.dart';
void main(){
  test('file backend writes and keeps prior backup',() async {
    final tmp=await Directory.systemTemp.createTemp('shot_wizard_test_');
    try{
      final backend=FileBackend(overrideDirectory:tmp);
      await backend.write('first');await backend.write('second');
      expect(await backend.read(),'second');expect(await backend.readBackup(),'first');
    }finally{await tmp.delete(recursive:true);}
  });
}
