import '../models/drill.dart';

/// The four strokes gained categories of the strokes_gained app.
enum SgCategory { offTee, approach, shortGame, putting }

/// Strokes gained per round, per category, over the player's latest rounds
/// in strokes_gained. Read from the same Firebase project
/// (users/{uid}/rondes); each shot there already carries its own
/// strokesGained and categorie, so nothing is recalculated here.
class SgProfile {
  const SgProfile({required this.rounds, required this.perRound, this.handicap});

  /// Handicap index of the latest round that has one.
  final double? handicap;

  /// Number of rounds the averages are based on.
  final int rounds;

  /// Average strokes gained per round. Negative = strokes lost.
  final Map<SgCategory, double> perRound;

  /// Below this many rounds the averages are too noisy to steer practice.
  static const int minRounds = 3;

  static const Map<String, SgCategory> _keys = {
    'off_tee': SgCategory.offTee,
    'approach': SgCategory.approach,
    'short_game': SgCategory.shortGame,
    'putting': SgCategory.putting,
  };

  static SgCategory categoryFor(PracticeArea area) => switch (area) {
        PracticeArea.driver || PracticeArea.woods => SgCategory.offTee,
        PracticeArea.longIrons || PracticeArea.wedges => SgCategory.approach,
        PracticeArea.chipping => SgCategory.shortGame,
        PracticeArea.putting => SgCategory.putting,
      };

  /// Strokes lost per round in the area's category, or null when there is
  /// too little data or the category does not cost strokes.
  double? lossFor(PracticeArea area) {
    if (rounds < minRounds) return null;
    final value = perRound[categoryFor(area)];
    if (value == null || value >= 0) return null;
    return value;
  }

  /// [rondes] are strokes_gained round JSON maps. Damaged rounds are
  /// skipped. Only the latest [maxRounds] (by 'datum') count.
  factory SgProfile.fromRounds(List<Map<String, dynamic>> rondes,
      {int maxRounds = 10}) {
    final parsed = <(String, Map<SgCategory, double>)>[];
    String? hcpDatum;
    double? handicap;
    for (final r in rondes) {
      try {
        final h = r['handicapIndex'];
        final datum = r['datum'] as String;
        if (h is num && h.isFinite &&
            (hcpDatum == null || datum.compareTo(hcpDatum) > 0)) {
          hcpDatum = datum;
          handicap = h.toDouble();
        }
      } catch (_) {}
      try {
        final datum = r['datum'] as String;
        final totals = {for (final c in SgCategory.values) c: 0.0};
        for (final hole in r['holes'] as List) {
          for (final slag in (hole as Map)['slagen'] as List) {
            final m = slag as Map;
            final cat = _keys[m['categorie'] as String? ?? 'approach'] ??
                SgCategory.approach;
            totals[cat] = totals[cat]! + (m['strokesGained'] as num).toDouble();
          }
        }
        parsed.add((datum, totals));
      } catch (_) {
        // A round this app cannot read is left out.
      }
    }
    parsed.sort((a, b) => b.$1.compareTo(a.$1));
    final latest = parsed.take(maxRounds).toList();
    final perRound = {
      for (final c in SgCategory.values)
        c: latest.isEmpty
            ? 0.0
            : latest.map((r) => r.$2[c]!).reduce((a, b) => a + b) /
                latest.length,
    };
    return SgProfile(rounds: latest.length, perRound: perRound, handicap: handicap);
  }

  Map<String, dynamic> toJson() => {
        'rounds': rounds,
        'perRound': {for (final e in perRound.entries) e.key.name: e.value},
        if (handicap != null) 'handicap': handicap,
      };

  factory SgProfile.fromJson(Map<String, dynamic> j) => SgProfile(
        rounds: j['rounds'] as int,
        perRound: {
          for (final e in (j['perRound'] as Map).entries)
            SgCategory.values.byName(e.key as String):
                (e.value as num).toDouble(),
        },
        handicap: (j['handicap'] as num?)?.toDouble(),
      );
}
