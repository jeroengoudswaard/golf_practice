import 'package:flutter_test/flutter_test.dart';
import 'package:golf_practice/models/club.dart';
import 'package:golf_practice/models/drill.dart';
import 'package:golf_practice/services/club_bag.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('catalogue, groups and default bag match strokes_gained', () {
    expect(GolfClubs.catalog.length, 21);
    expect(GolfClubs.defaultBag.length, 13);
    expect(GolfClubs.defaultBag.every(GolfClubs.valid), isTrue);
    expect(
      GolfClubs.groups.values.expand((g) => g).toList(),
      GolfClubs.catalog,
    );
  });

  test('ordered() keeps catalogue order, drops unknown IDs and duplicates', () {
    expect(
      GolfClubs.ordered(<String>['PW', 'D', 'driver', '5i', 'D']),
      <String>['D', '5i', 'PW'],
    );
  });

  test('no stored bag gives the default bag', () async {
    expect(await ClubBagService.load(), GolfClubs.defaultBag);
  });

  test('bag is saved under the strokes_gained key in catalogue order',
      () async {
    await ClubBagService.save(<String>['PW', 'D', '5i']);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('club_bag_v1'), <String>['D', '5i', 'PW']);
    expect(await ClubBagService.load(), <String>['D', '5i', 'PW']);
  });

  test('a bag stored by strokes_gained is read correctly', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'club_bag_v1': <String>['SW', '7i', 'D', 'P'],
    });
    expect(await ClubBagService.load(), <String>['D', '7i', 'SW', 'P']);
  });

  test('unknown IDs are ignored when loading', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'club_bag_v1': <String>['D', 'driver', '7i'],
    });
    expect(await ClubBagService.load(), <String>['D', '7i']);
  });

  test('a stored bag with no valid clubs falls back to the default',
      () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'club_bag_v1': <String>['x', 'y'],
    });
    expect(await ClubBagService.load(), GolfClubs.defaultBag);
  });

  test('an empty bag cannot be saved', () async {
    await expectLater(ClubBagService.save(<String>[]), throwsArgumentError);
    await expectLater(
      ClubBagService.save(<String>['not-a-club']),
      throwsArgumentError,
    );
  });

  test('default club per area comes from the bag', () {
    final bag = GolfClubs.defaultBag;
    expect(ClubBagService.defaultClubFor(PracticeArea.driver, bag), 'D');
    expect(ClubBagService.defaultClubFor(PracticeArea.woods, bag), '3W');
    expect(ClubBagService.defaultClubFor(PracticeArea.longIrons, bag), '5i');
    expect(ClubBagService.defaultClubFor(PracticeArea.wedges, bag), 'GW');
    expect(ClubBagService.defaultClubFor(PracticeArea.chipping, bag), 'PW');
    expect(ClubBagService.defaultClubFor(PracticeArea.putting, bag), 'P');
  });

  test('default club skips clubs that are not in the bag', () {
    final bag = <String>['D', '4i', 'SW'];
    expect(ClubBagService.defaultClubFor(PracticeArea.longIrons, bag), '4i');
    expect(ClubBagService.defaultClubFor(PracticeArea.wedges, bag), 'SW');
  });

  test('last used club per area is remembered while it is in the bag',
      () async {
    await ClubBagService.rememberClub(PracticeArea.chipping, '9i');
    expect(
      await ClubBagService.clubFor(PracticeArea.chipping, GolfClubs.defaultBag),
      '9i',
    );
    // 9i is not in this bag, so the area default is used.
    expect(
      await ClubBagService.clubFor(
        PracticeArea.chipping,
        <String>['PW', 'GW'],
      ),
      'PW',
    );
  });

  test('club labels', () {
    expect(GolfClubs.label('D'), 'Driver');
    expect(GolfClubs.label('5W'), '5 wood');
    expect(GolfClubs.label('4H'), '4-hybrid');
    expect(GolfClubs.label('7i'), '7 iron');
    expect(GolfClubs.label('GW'), 'GW');
    expect(GolfClubs.label('P'), 'Putter');
  });
}
