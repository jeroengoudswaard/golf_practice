import 'package:flutter_test/flutter_test.dart';
import 'package:golf_practice/models/drill.dart';
import 'package:golf_practice/services/practice_recommendations.dart';
import 'package:golf_practice/services/sg_profile.dart';

/// A strokes_gained round as stored in Firestore under 'ronde'.
Map<String, dynamic> ronde(String datum, Map<String, double> sgPerCategorie) => {
      'id': datum,
      'datum': datum,
      'holes': [
        {
          'nummer': 1,
          'par': 4,
          'slagen': [
            for (final e in sgPerCategorie.entries)
              {'categorie': e.key, 'strokesGained': e.value},
          ],
        },
      ],
    };

void main() {
  test('averages strokes gained per category per round', () {
    final profile = SgProfile.fromRounds([
      ronde('2026-12-01', {'putting': -2.0, 'off_tee': 0.5}),
      ronde('2026-12-02', {'putting': -1.0, 'off_tee': -0.5}),
      ronde('2026-12-03', {'putting': 0.0, 'off_tee': 0.0}),
    ]);
    expect(profile.rounds, 3);
    expect(profile.perRound[SgCategory.putting], closeTo(-1.0, 1e-9));
    expect(profile.perRound[SgCategory.offTee], closeTo(0.0, 1e-9));
    expect(profile.perRound[SgCategory.approach], closeTo(0.0, 1e-9));
  });

  test('only the latest rounds count', () {
    final rounds = [
      for (var i = 1; i <= 12; i++)
        ronde('2026-11-${i.toString().padLeft(2, '0')}',
            {'putting': i <= 2 ? -10.0 : -1.0}),
    ];
    final profile = SgProfile.fromRounds(rounds, maxRounds: 10);
    expect(profile.rounds, 10);
    expect(profile.perRound[SgCategory.putting], closeTo(-1.0, 1e-9));
  });

  test('damaged rounds are skipped, not fatal', () {
    final profile = SgProfile.fromRounds([
      {'datum': 'x'},
      {'holes': 'nonsense'},
      ronde('2026-12-01', {'putting': -1.0}),
    ]);
    expect(profile.rounds, 1);
  });

  test('categories map to practice areas', () {
    expect(SgProfile.categoryFor(PracticeArea.driver), SgCategory.offTee);
    expect(SgProfile.categoryFor(PracticeArea.woods), SgCategory.offTee);
    expect(SgProfile.categoryFor(PracticeArea.longIrons), SgCategory.approach);
    expect(SgProfile.categoryFor(PracticeArea.wedges), SgCategory.approach);
    expect(SgProfile.categoryFor(PracticeArea.chipping), SgCategory.shortGame);
    expect(SgProfile.categoryFor(PracticeArea.putting), SgCategory.putting);
  });

  test('fewer than 3 rounds gives no loss signal', () {
    final profile =
        SgProfile.fromRounds([ronde('2026-12-01', {'putting': -3.0})]);
    expect(profile.lossFor(PracticeArea.putting), isNull);
  });

  test('a category that costs strokes moves its drills up', () {
    final profile = SgProfile.fromRounds([
      for (var i = 1; i <= 3; i++)
        ronde('2026-12-0$i', {'putting': -2.0, 'off_tee': 1.0}),
    ]);
    expect(profile.lossFor(PracticeArea.putting), closeTo(-2.0, 1e-9));
    expect(profile.lossFor(PracticeArea.driver), isNull); // gains, no loss

    final ranked = PracticeRecommendations.rank(const [], sg: profile,
        now: DateTime.utc(2026, 12, 15));
    expect(ranked.first.drill.area, PracticeArea.putting);
    expect(ranked.first.sgPerRound, closeTo(-2.0, 1e-9));
  });

  test('profile survives a JSON round trip', () {
    final profile = SgProfile.fromRounds([
      for (var i = 1; i <= 3; i++) ronde('2026-12-0$i', {'approach': -1.5}),
    ]);
    final copy = SgProfile.fromJson(profile.toJson());
    expect(copy.rounds, 3);
    expect(copy.perRound[SgCategory.approach], closeTo(-1.5, 1e-9));
  });
}
