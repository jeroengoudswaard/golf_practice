import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:golf_practice/app.dart';
import 'package:golf_practice/app_config.dart';
import 'package:golf_practice/screens/more/backup_screen.dart';
import 'package:golf_practice/services/backup_file.dart';
import 'package:golf_practice/models/drill_catalog.dart';
import 'package:golf_practice/models/shot_shape.dart';
import 'package:golf_practice/models/drill_goals.dart';
import 'package:golf_practice/services/practice_service.dart';
import 'package:golf_practice/storage/memory_backend.dart';
import 'package:golf_practice/storage/practice_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late PracticeService service;

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'shot_wizard_taal': 'nederlands',
      'shot_wizard_modus': 'licht',
    });
    DrillGoals.custom.clear();
  });

  /// Runs a service call from a widget test. Awaiting it directly would
  /// hang: the fake test clock only moves while frames are pumped.
  Future<T> doe<T>(WidgetTester tester, Future<T> future) async {
    late T result;
    var klaar = false;
    future.then((v) {
      result = v;
      klaar = true;
    });
    for (var i = 0; i < 200 && !klaar; i++) {
      await tester.pump(const Duration(milliseconds: 10));
    }
    expect(klaar, isTrue, reason: 'service call did not finish');
    await tester.pumpAndSettle();
    return result;
  }

  Future<void> pump(WidgetTester tester, {Size size = const Size(400, 860)}) async {
    tester.view.physicalSize = size * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    // Created inside the test: its futures must live in the test's fake
    // async zone, or awaiting them from the test hangs.
    service = PracticeService(
      repository: PracticeRepository(MemoryBackend()),
      random: Random(1),
    );
    await tester.pumpWidget(ShotWizardApp(service: service));
    await tester.pumpAndSettle();
  }

  testWidgets('starts on Oefenen with four tabs and one Start button',
      (tester) async {
    await pump(tester);
    expect(find.byType(NavigationBar), findsOneWidget);
    for (final tab in ['Oefenen', 'Drills', 'Voortgang', 'Meer']) {
      expect(find.text(tab), findsWidgets);
    }
    expect(find.text('VOLGENDE OEFENING'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Start'), findsOneWidget);
  });

  testWidgets('a wide screen uses a side rail', (tester) async {
    await pump(tester, size: const Size(1000, 700));
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets('session: full screen, invalid distance refused, shot saved',
      (tester) async {
    await pump(tester);
    await doe(tester, service.start(DrillCatalog.byId('woods_carry')));
    await tester.pumpAndSettle();

    // Full screen: no tab bar while practising.
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.text('165 m'), findsOneWidget);
    expect(find.text('Slag 1 van 15'), findsOneWidget);

    // Save stays disabled until the distance is valid; no error text.
    final opslaan = find.widgetWithText(FilledButton, 'Opslaan');
    expect(tester.widget<FilledButton>(opslaan).onPressed, isNull);
    await tester.enterText(find.byKey(const Key('afstand')), 'abc');
    await tester.pump();
    expect(tester.widget<FilledButton>(opslaan).onPressed, isNull);
    expect(find.textContaining('tussen 0 en 500'), findsNothing);
    expect(service.active!.shots, isEmpty);

    await tester.enterText(find.byKey(const Key('afstand')), '2,5');
    await tester.pump();
    expect(tester.widget<FilledButton>(opslaan).onPressed, isNotNull);
    await tester.tap(find.widgetWithText(FilledButton, 'Opslaan'));
    await tester.pumpAndSettle();
    expect(service.active!.shots.single.measuredMeters, 2.5);
    expect(find.text('Slag 2 van 15'), findsOneWidget);
    expect(find.textContaining('2,5 m'), findsWidgets);
  });

  testWidgets('distance to the hole: one tap on a button saves the shot',
      (tester) async {
    await pump(tester);
    await doe(tester, service.start(DrillCatalog.byId('putt_random')));
    await tester.pumpAndSettle();

    // Buttons instead of a text field.
    expect(find.byKey(const Key('afstand')), findsNothing);
    for (final t in ['0', '0,5', '1', '1,5', '2', '3', '4', '5+']) {
      expect(find.text(t), findsWidgets, reason: t);
    }

    await tester.tap(find.byKey(const Key('rest_1.5')));
    await tester.pumpAndSettle();
    expect(service.active!.shots.single.measuredMeters, 1.5);
    expect(service.active!.shots.single.success, isFalse); // goal: within 1 m

    await tester.tap(find.byKey(const Key('rest_5.0')));
    await tester.pumpAndSettle();
    expect(service.active!.shots.last.measuredMeters, 5);
    expect(find.text('Slag 3 van 20'), findsOneWidget);

    // Editing a shot uses the same buttons.
    await tester.tap(find.text('1,5 m').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('rest_0.5')).last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Opslaan').last);
    await tester.pumpAndSettle();
    expect(service.active!.shots.first.measuredMeters, 0.5);
    expect(service.active!.shots.first.success, isTrue);
  });

  testWidgets('club strip as in strokes_gained: five clubs, more shows all',
      (tester) async {
    await pump(tester);
    await doe(tester, service.start(DrillCatalog.byId('irons_carry')));
    await tester.pumpAndSettle();
    final start = service.club;
    expect(find.byKey(Key('club_$start')), findsOneWidget);
    expect(find.byKey(const Key('club_D')), findsNothing); // outside the window
    await tester.ensureVisible(find.byKey(const Key('club_meer')));
    await tester.tap(find.byKey(const Key('club_meer')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('club_D')));
    await tester.tap(find.byKey(const Key('club_D')));
    await tester.pumpAndSettle();
    expect(service.club, 'D');
    expect(find.byKey(const Key('club_meer')), findsOneWidget);
  });

  testWidgets('yards mode: feet buttons on the green, stored in meters',
      (tester) async {
    await pump(tester);
    await tester.tap(find.text('Meer'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Yards/ft'), 200);
    await tester.tap(find.text('Yards/ft'));
    await tester.pumpAndSettle();
    await doe(tester, service.start(DrillCatalog.byId('putt_random')));
    await tester.tap(find.text('Oefenen'));
    await tester.pumpAndSettle();
    expect(find.text('16+'), findsOneWidget);
    await tester.tap(find.byKey(const Key('rest_ft_3.0')));
    await tester.pumpAndSettle();
    expect(service.active!.shots.single.measuredMeters, closeTo(0.9144, 0.001));
    expect(find.textContaining('3 ft'), findsWidgets);
  });

  testWidgets('Hit/Miss drill shows no tolerance but the rule', (tester) async {
    await pump(tester);
    await doe(tester, service.start(DrillCatalog.byId('putt_pressure')));
    await tester.pumpAndSettle();
    expect(find.textContaining('±'), findsNothing);
    expect(find.text('Tik Erin of Mis na elke putt.'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Erin'));
    await tester.pumpAndSettle();
    expect(service.active!.shots.single.success, isTrue);
  });

  testWidgets('corridor: the width follows the chosen club', (tester) async {
    await pump(tester);
    await doe(tester, service.start(DrillCatalog.byId('irons_gate')));
    await doe(tester, service.selectClub('7i'));
    await tester.pumpAndSettle();
    expect(find.text('IJzers: corridor'), findsOneWidget);
    expect(find.textContaining('binnen 12 m links of rechts van je doellijn'),
        findsOneWidget);
    // No carry data yet: a typical carry for the club is the target.
    expect(tester.widget<Text>(find.byKey(const Key('doel'))).data, '130 m');
    await doe(tester, service.selectClub('PW'));
    await tester.pumpAndSettle();
    expect(find.textContaining('binnen 8 m links of rechts van je doellijn'),
        findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const Key('doel'))).data, '100 m');
  });

  testWidgets('Voortgang: results per club, and clubs on the session card',
      (tester) async {
    await pump(tester);
    await doe(tester, service.start(DrillCatalog.byId('irons_gate')));
    await doe(tester, service.selectClub('7i'));
    for (var i = 0; i < 3; i++) {
      await doe(tester, service.recordShot(hit: true));
    }
    await doe(tester, service.selectClub('5i'));
    await doe(tester, service.recordShot(hit: false));
    await doe(tester, service.finish());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Voortgang').last);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('IJzers: corridor'), 200);
    await tester.tap(find.text('IJzers: corridor'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.byKey(const Key('per_club')), 200);
    final kaart = find.byKey(const Key('per_club'));
    expect(find.descendant(of: kaart, matching: find.text('3 van 3 raak')),
        findsOneWidget);
    expect(find.descendant(of: kaart, matching: find.text('0 van 1 raak')),
        findsOneWidget);
    // Bag order: the 5 iron before the 7 iron.
    final rijen = tester
        .widgetList<ListTile>(
            find.descendant(of: kaart, matching: find.byType(ListTile)))
        .map((t) => (t.title as Text).data)
        .toList();
    expect(rijen, ['5-ijzer', '7-ijzer']);
    // The session card names the clubs, in order of first use.
    await tester.scrollUntilVisible(
        find.textContaining('4 slagen · 7-ijzer, 5-ijzer'), 200);
    expect(find.textContaining('4 slagen · 7-ijzer, 5-ijzer'), findsOneWidget);
  });

  testWidgets('shape ladder: the call replaces the distance, one tap per ball',
      (tester) async {
    await pump(tester);
    await doe(tester, service.start(DrillCatalog.byId('driver_shape_ladder')));
    await tester.pumpAndSettle();
    expect(find.text('VOLGENDE BAL'), findsOneWidget);
    expect(find.text('MAX FADE'), findsOneWidget);
    expect(find.text('Zo veel mogelijk bocht, eindig op je doel'), findsOneWidget);
    expect(find.text('210 m'), findsNothing);

    // A miss with its type is one tap.
    await tester.tap(find.byKey(const Key('vorm_mis_wrongWay')));
    await tester.pumpAndSettle();
    final eerste = service.active!.shots.single;
    expect(eerste.success, isFalse);
    expect(eerste.shapeMiss, ShapeMiss.wrongWay);
    expect(find.text('Mis · Verkeerde kant'), findsOneWidget);

    expect(find.text('FADE'), findsOneWidget);
    await tester.tap(find.byKey(const Key('vorm_raak')));
    await tester.pumpAndSettle();
    expect(service.active!.shots.last.success, isTrue);

    // Straight: no miss types, just Hit or Miss.
    expect(find.text('RECHT'), findsOneWidget);
    expect(find.byKey(const Key('vorm_mis_wrongWay')), findsNothing);
    await tester.tap(find.widgetWithText(OutlinedButton, 'Mis'));
    await tester.pumpAndSettle();
    expect(service.active!.shots.last.success, isFalse);
    expect(service.active!.shots.last.shapeMiss, isNull);

    // The miss type can be corrected afterwards.
    await tester.tap(find.text('Mis · Verkeerde kant'));
    await tester.pumpAndSettle();
    expect(find.text('Max fade'), findsWidgets);
    await tester.tap(find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byKey(const Key('vorm_mis_tooMuch'))));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Opslaan'));
    await tester.pumpAndSettle();
    expect(service.active!.shots.first.shapeMiss, ShapeMiss.tooMuch);
  });

  testWidgets('a shot can be deleted and the delete undone', (tester) async {
    await pump(tester);
    await doe(tester, service.start(DrillCatalog.byId('driver_corridor')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Raak'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();
    expect(find.text('Slag wijzigen 1'), findsOneWidget);
    await tester.tap(find.text('Verwijderen'));
    await tester.pumpAndSettle();
    expect(service.active!.shots, isEmpty);
    expect(find.text('Slag verwijderd'), findsOneWidget);
    await tester.tap(find.text('Ongedaan maken'));
    await tester.pumpAndSettle();
    expect(service.active!.shots.length, 1);
  });

  testWidgets('the undo message disappears by itself', (tester) async {
    await pump(tester);
    await doe(tester, service.start(DrillCatalog.byId('driver_corridor')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Raak'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Verwijderen'));
    await tester.pumpAndSettle();
    expect(find.text('Slag verwijderd'), findsOneWidget);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(find.text('Slag verwijderd'), findsNothing);
  });

  testWidgets('finish shows the summary; Klaar returns to the start screen',
      (tester) async {
    await pump(tester);
    await doe(tester, service.start(DrillCatalog.byId('driver_corridor')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Raak'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Afronden'));
    await tester.pumpAndSettle();
    expect(find.text('Sessie klaar'), findsOneWidget);
    expect(find.text('1/1'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Klaar'));
    await tester.pumpAndSettle();
    expect(find.text('VOLGENDE OEFENING'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('RECENTE SESSIES'), 200);
    expect(find.text('RECENTE SESSIES'), findsOneWidget);
  });

  testWidgets('abandon asks first and keeps nothing', (tester) async {
    await pump(tester);
    await doe(tester, service.start(DrillCatalog.byId('driver_corridor')));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sessie afbreken'));
    await tester.pumpAndSettle();
    expect(find.text('Sessie afbreken?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Sessie afbreken'));
    await tester.pumpAndSettle();
    expect(service.active, isNull);
    expect(service.sessions, isEmpty);
  });

  testWidgets('language and theme switch in Meer', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Meer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(find.text('More'), findsWidgets);
    expect(find.text('Practice'), findsOneWidget);
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    final scaffold = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(scaffold.theme!.brightness, Brightness.dark);
  });

  testWidgets('Drills: filter, detail and own goal', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Drills').last);
    await tester.pumpAndSettle();
    await kiesGebied(tester, 'Putten');
    expect(find.text('Wedge-ladder'), findsNothing);
    await tester.tap(find.text('Korte putts onder druk'));
    await tester.pumpAndSettle();
    expect(find.text('Tik Erin of Mis na elke putt.'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('mijn_doel')), '60');
    await tester.pump();
    await tester.ensureVisible(find.widgetWithText(OutlinedButton, 'Opslaan'));
    await tester.tap(find.widgetWithText(OutlinedButton, 'Opslaan'));
    await tester.pumpAndSettle();
    expect(DrillGoals.successGoal('putt_pressure'), 0.6);
    expect(find.text('Standaard'), findsOneWidget);
  });

  testWidgets('handicap in Meer: Save only with a valid handicap', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Meer'));
    await tester.pumpAndSettle();
    expect(find.text('Niet ingevuld · we gaan uit van 36'), findsOneWidget);
    await tester.tap(find.text('Handicap'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('handicap_veld')), '99');
    await tester.pump();
    expect(
        tester.widget<FilledButton>(find.byKey(const Key('handicap_opslaan'))).onPressed,
        isNull);
    await tester.enterText(find.byKey(const Key('handicap_veld')), '14,2');
    await tester.pump();
    await tester.tap(find.byKey(const Key('handicap_opslaan')));
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(service.manualHandicap, 14.2);
    expect(DrillGoals.handicap, 14.2);
    expect(find.text('14,2'), findsOneWidget);
    DrillGoals.handicap = 36;
  });

  testWidgets('"Zelf handicap kiezen": asks a handicap first, cancel keeps it off',
      (tester) async {
    await pump(tester);
    await tester.tap(find.text('Meer'));
    await tester.pumpAndSettle();
    Switch schakelaar() => tester.widget<Switch>(find.descendant(
        of: find.byKey(const Key('handicap_zelf')),
        matching: find.byType(Switch)));
    expect(schakelaar().value, isFalse);

    // No handicap yet: the dialog opens; cancel keeps the switch off.
    await tester.tap(find.byKey(const Key('handicap_zelf')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('handicap_veld')), findsOneWidget);
    await tester.tap(find.text('Annuleren'));
    await tester.pumpAndSettle();
    expect(schakelaar().value, isFalse);

    // Save a handicap: the switch turns on.
    await tester.tap(find.byKey(const Key('handicap_zelf')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('handicap_veld')), '18');
    await tester.pump();
    await tester.tap(find.byKey(const Key('handicap_opslaan')));
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(service.handicapZelf, isTrue);
    expect(schakelaar().value, isTrue);

    // Clear in the dialog: the switch goes off.
    await tester.tap(find.text('Handicap'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Wissen'));
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(service.manualHandicap, isNull);
    expect(schakelaar().value, isFalse);
    DrillGoals.handicap = 36;
  });

  testWidgets('drill detail: levels for your handicap and a "too easy" tip',
      (tester) async {
    await pump(tester);
    await tester.tap(find.text('Drills').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Driver: corridor'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('te_makkelijk')), findsOneWidget);
    expect(find.textContaining('Te makkelijk? Maak de corridor half zo breed.'),
        findsOneWidget);
    expect(find.textContaining('Niveaus voor HCP 36: ★\u00a035% · ★★\u00a039% · ★★★\u00a044%'),
        findsOneWidget);
    expect(find.textContaining('Vul je handicap in onder Meer'), findsOneWidget);
  });

  testWidgets('summary after a session that reaches a level', (tester) async {
    await pump(tester);
    await doe(tester, service.start(DrillCatalog.byId('driver_corridor')));
    for (var i = 0; i < 11; i++) {
      await doe(tester, service.recordShot(hit: true));
    }
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Raak'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Afronden'));
    await tester.pumpAndSettle();
    expect(find.text('Nieuw niveau: ★★★'), findsOneWidget);
  });

  testWidgets('backup: make a file, then restore it with merge', (tester) async {
    tester.view.physicalSize = const Size(400, 860) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    service = PracticeService(
        repository: PracticeRepository(MemoryBackend()), random: Random(1));
    final config = AppConfig();
    await doe(tester, service.load());
    String? bewaard;
    await tester.pumpWidget(MaterialApp(
      home: BackupScreen(
        config: config,
        service: service,
        bewaarBestand: (json) async {
          bewaard = json;
          return SaveResult.shared;
        },
        kiesBestand: () async => bewaard,
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Back-up maken'), findsOneWidget);
    expect(find.textContaining('zelf verantwoordelijk'), findsOneWidget);

    await doe(tester, service.start(DrillCatalog.byId('driver_corridor')));
    await doe(tester, service.recordShot(hit: true));
    await doe(tester, service.finish());
    await tester.tap(find.byKey(const Key('backup_maken')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(bewaard, contains('"app": "shot_wizard"'));

    // Remove the session, then bring it back with Replace: the file
    // (made before the delete) is what counts.
    await doe(tester, service.deleteSession(service.finished.single.id));
    expect(service.finished, isEmpty);
    await tester.tap(find.byKey(const Key('backup_terugzetten')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(find.text('Samenvoegen'), findsOneWidget);
    await tester.tap(find.byKey(const Key('backup_vervangen')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pumpAndSettle();
    expect(service.finished.length, 1);
    expect(find.text('Back-up teruggezet'), findsOneWidget);
  });

  testWidgets('backup: a wrong file changes nothing', (tester) async {
    service = PracticeService(
        repository: PracticeRepository(MemoryBackend()), random: Random(1));
    await doe(tester, service.load());
    await tester.pumpWidget(MaterialApp(
      home: BackupScreen(
        config: AppConfig(),
        service: service,
        kiesBestand: () async => '{"versie":1,"rondes":[]}',
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('backup_terugzetten')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(find.text('Ongeldig bestand — er is niets gewijzigd'), findsOneWidget);
  });

  testWidgets('Drills: a fixed distance can be set and reset', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Drills').last);
    await tester.pumpAndSettle();
    await kiesGebied(tester, 'Wedges');
    await tester.tap(find.text('Wedge naar vaste afstand'));
    await tester.pumpAndSettle();
    expect(find.textContaining('De afstand stel je hieronder in'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('vaste_afstand')), '85');
    await tester.pump();
    final opslaan = find.widgetWithText(OutlinedButton, 'Opslaan').first;
    await tester.ensureVisible(opslaan);
    await tester.tap(opslaan);
    await tester.pumpAndSettle();
    expect(service.drillById('wedge_three')!.minDistance, 85);
    expect(service.drillById('wedge_three')!.maxDistance, 85);
    await tester.ensureVisible(find.text('Standaard').first);
    await tester.tap(find.text('Standaard').first);
    await tester.pumpAndSettle();
    expect(service.drillById('wedge_three')!.minDistance, 70);
  });

  testWidgets('Drills: an own drill can be created', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Drills').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Nieuwe drill'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.widgetWithText(TextField, 'Naam'), 'Bunker 15 m');
    await tester.tap(find.widgetWithText(FilledButton, 'Opslaan'));
    await tester.pumpAndSettle();
    expect(service.customDrills.single.name, 'Bunker 15 m');
    await tester.scrollUntilVisible(find.text('Bunker 15 m'), 300,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('Bunker 15 m'), findsOneWidget);
    expect(find.text('Eigen drill'), findsOneWidget);
  });

  testWidgets('Progress is empty until a session is finished',
      (tester) async {
    await pump(tester);
    await tester.tap(find.text('Voortgang').last);
    await tester.pumpAndSettle();
    expect(find.text('Nog geen afgeronde sessies'), findsOneWidget);

    await doe(tester, service.start(DrillCatalog.byId('driver_corridor')));
    for (var i = 0; i < 12; i++) {
      await doe(tester, service.recordShot(hit: i.isEven));
    }
    await doe(tester, service.finish());
    await tester.pumpAndSettle();
    expect(find.text('CONSISTENTIE'), findsOneWidget);
    expect(find.text('50% raak'), findsOneWidget);
    expect(find.text('Onder je doel'), findsNothing);
  });

  testWidgets('bag: the last club cannot be removed', (tester) async {
    SharedPreferences.setMockInitialValues({
      'shot_wizard_taal': 'nederlands',
      'club_bag_v1': <String>['D'],
    });
    await pump(tester);
    await tester.tap(find.text('Meer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mijn tas'));
    await tester.pumpAndSettle();
    expect(find.text('1 van max. 14 clubs geselecteerd'), findsOneWidget);
    await tester.tap(find.byKey(const Key('tas_D')));
    await tester.pumpAndSettle();
    expect(find.text('Houd minstens één club in je tas'), findsOneWidget);
    await tester.tap(find.text('5W · 5-hout'));
    await tester.pumpAndSettle();
    expect(service.bag, ['D', '5W']);
  });

  testWidgets('without Firebase the cloud option is disabled', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Meer'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
        find.text('Cloud is op dit platform niet beschikbaar.'), 200);
    expect(find.text('Cloud is op dit platform niet beschikbaar.'),
        findsOneWidget);
  });
}

/// The area chips scroll sideways: bring one into view, then tap it.
Future<void> kiesGebied(WidgetTester tester, String naam) async {
  final chip = find.widgetWithText(ChoiceChip, naam);
  await tester.scrollUntilVisible(chip, 80,
      scrollable: find.byWidgetPredicate((w) =>
          w is Scrollable && w.axisDirection == AxisDirection.right));
  await tester.ensureVisible(chip);
  await tester.pumpAndSettle();
  await tester.tap(chip);
  await tester.pumpAndSettle();
}
