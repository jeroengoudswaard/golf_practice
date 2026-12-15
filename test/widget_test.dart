import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:golf_practice/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    // Simulate a fresh installation.
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
    'Shot Wizard shows storage choice on first launch',
    (WidgetTester tester) async {
      await tester.pumpWidget(const ShotWizardApp());

      // Allow the asynchronous storage preference lookup to finish.
      await tester.pumpAndSettle();

      // Verify the first-launch screen.
      expect(
        find.text('Where should your practice be saved?'),
        findsOneWidget,
      );

      expect(find.text('Local only'), findsOneWidget);
      expect(find.text('Google cloud'), findsOneWidget);

      // Settings must be available.
      expect(
        find.byIcon(Icons.settings_outlined),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Shot Wizard can close without Firebase initialization',
    (WidgetTester tester) async {
      await tester.pumpWidget(const ShotWizardApp());

      await tester.pumpAndSettle();

      // Remove the application from the widget tree.
      await tester.pumpWidget(const SizedBox.shrink());

      await tester.pumpAndSettle();

      // Disposing the app must not initialize Firebase.
      expect(tester.takeException(), isNull);
    },
  );
}