import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:golf_practice/screens/settings_screen.dart';
import 'package:golf_practice/services/storage_choice.dart';
import 'package:golf_practice/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _screen({
  Future<bool> Function(StorageChoice choice)? onSelectStorage,
  StorageChoice? storage = StorageChoice.local,
}) {
  return MaterialApp(
    theme: buildShotWizardTheme(),
    home: SettingsScreen(
      storage: storage,
      onSelectStorage: onSelectStorage ?? (_) async => true,
    ),
  );
}

Future<void> _scrollTo(WidgetTester tester, Finder finder) {
  return tester.scrollUntilVisible(
    finder,
    200,
    scrollable: find.byType(Scrollable).first,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('bag editor saves changes and keeps at least one club',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'club_bag_v1': <String>['D'],
    });
    await tester.pumpWidget(_screen());
    await tester.pumpAndSettle();

    // The last club cannot be removed.
    await tester.tap(find.widgetWithText(FilterChip, 'D'));
    await tester.pumpAndSettle();
    expect(find.text('Keep at least one club in your bag'), findsOneWidget);
    var prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('club_bag_v1'), <String>['D']);

    // Adding a club saves immediately, in catalogue order,
    // and clears the message.
    await tester.tap(find.widgetWithText(FilterChip, '5W'));
    await tester.pumpAndSettle();
    prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('club_bag_v1'), <String>['D', '5W']);
    expect(find.text('Keep at least one club in your bag'), findsNothing);
  });

  testWidgets('removing a club saves the smaller bag', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'club_bag_v1': <String>['D', '5W', '7i'],
    });
    await tester.pumpWidget(_screen());
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilterChip, '5W'));
    await tester.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('club_bag_v1'), <String>['D', '7i']);
  });

  testWidgets('choosing storage calls back with the choice', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final List<StorageChoice> requested = <StorageChoice>[];
    await tester.pumpWidget(_screen(onSelectStorage: (choice) async {
      requested.add(choice);
      return true;
    }));
    await tester.pumpAndSettle();

    await _scrollTo(tester, find.text('Google cloud'));
    await tester.tap(find.text('Google cloud'));
    await tester.pumpAndSettle();
    expect(requested, <StorageChoice>[StorageChoice.google]);
  });

  testWidgets('a failed storage change is reported', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await tester.pumpWidget(_screen(onSelectStorage: (_) async => false));
    await tester.pumpAndSettle();

    await _scrollTo(tester, find.text('Google cloud'));
    await tester.tap(find.text('Google cloud'));
    await tester.pumpAndSettle();

    await _scrollTo(tester, find.text('Storage was not changed'));
    expect(find.text('Storage was not changed'), findsOneWidget);
  });
}