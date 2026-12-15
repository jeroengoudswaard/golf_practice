import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:golf_practice/theme.dart';

/// Nothing in the app may be smaller than 16 px.
void main() {
  test('every explicit fontSize in lib/ is at least 16', () {
    final pattern = RegExp(r'fontSize:\s*([0-9]+(?:\.[0-9]+)?)');
    final problems = <String>[];
    var checked = 0;

    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final lines = entity.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        for (final match in pattern.allMatches(lines[i])) {
          checked++;
          final size = double.parse(match.group(1)!);
          if (size < 16) {
            problems.add('${entity.path}:${i + 1} has fontSize $size');
          }
        }
      }
    }

    expect(checked, greaterThan(20), reason: 'the scan found no font sizes');
    expect(problems, isEmpty, reason: problems.join('\n'));
  });

  testWidgets('every text style in the theme is at least 16', (tester) async {
    late TextTheme textTheme;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildShotWizardTheme(),
        home: Builder(
          builder: (context) {
            textTheme = Theme.of(context).textTheme;
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    final styles = <String, TextStyle?>{
      'displayLarge': textTheme.displayLarge,
      'displayMedium': textTheme.displayMedium,
      'displaySmall': textTheme.displaySmall,
      'headlineLarge': textTheme.headlineLarge,
      'headlineMedium': textTheme.headlineMedium,
      'headlineSmall': textTheme.headlineSmall,
      'titleLarge': textTheme.titleLarge,
      'titleMedium': textTheme.titleMedium,
      'titleSmall': textTheme.titleSmall,
      'bodyLarge': textTheme.bodyLarge,
      'bodyMedium': textTheme.bodyMedium,
      'bodySmall': textTheme.bodySmall,
      'labelLarge': textTheme.labelLarge,
      'labelMedium': textTheme.labelMedium,
      'labelSmall': textTheme.labelSmall,
    };

    final problems = <String>[];
    styles.forEach((name, style) {
      final size = style?.fontSize;
      if (size == null || size < 16) {
        problems.add('$name is $size');
      }
    });
    expect(problems, isEmpty, reason: problems.join('\n'));
  });
}
