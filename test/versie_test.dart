import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:golf_practice/app_versie.dart';

void main() {
  test('kAppVersie equals the pubspec version', () {
    final line = File('pubspec.yaml')
        .readAsLinesSync()
        .firstWhere((l) => l.startsWith('version:'));
    final version = line.split(':')[1].trim().split('+').first;
    expect(kAppVersie, version);
  });
}
