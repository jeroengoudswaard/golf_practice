import 'package:flutter/material.dart';

const Color shotWizardPurple = Color(0xFF9370DB);

/// One place for text sizes and button heights.
/// Rule: nothing in the app may be smaller than 16 px
/// (enforced by test/text_size_test.dart).
ThemeData buildShotWizardTheme() {
  return ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(seedColor: shotWizardPurple),
    textTheme: const TextTheme(
      titleLarge: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
      titleMedium: TextStyle(fontSize: 18),
      titleSmall: TextStyle(fontSize: 16),
      bodyLarge: TextStyle(fontSize: 18),
      bodyMedium: TextStyle(fontSize: 18),
      bodySmall: TextStyle(fontSize: 16),
      labelLarge: TextStyle(fontSize: 18),
      labelMedium: TextStyle(fontSize: 16),
      labelSmall: TextStyle(fontSize: 16),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 52),
        textStyle: const TextStyle(fontSize: 18),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 52),
        textStyle: const TextStyle(fontSize: 18),
      ),
    ),
  );
}
