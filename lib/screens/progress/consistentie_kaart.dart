import 'package:flutter/material.dart';

import '../../app_config.dart';
import '../../models/practice_session.dart';
import '../../services/consistency.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common/card_container.dart';

double _alpha(int n, int meest) => 0.25 + 0.75 * n / meest;

/// Consistency: sessions and shots in 30 days, weeks in a row and a strip
/// with the number of sessions per week over the last 12 weeks. Same card
/// as gym_tracker.
class ConsistentieKaart extends StatelessWidget {
  const ConsistentieKaart(
      {super.key, required this.config, required this.sessies});

  final AppConfig config;
  final List<PracticeSession> sessies;

  @override
  Widget build(BuildContext context) {
    final d = config.isDonker;
    final s = config.strings;
    final nu = DateTime.now();
    final grens = nu.subtract(const Duration(days: 30));
    final weken = Consistency.perWeek(sessies, nu);
    final meest = weken.fold<int>(1, (m, w) => w > m ? w : m);
    final start = Consistency.weekStart(nu);

    Widget getal(String waarde, String label) => Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(waarde,
                  style: TextStyle(
                      color: AppKleuren.tekst(d),
                      fontSize: AppMaten.fsTitel,
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()])),
              Text(label,
                  style: TextStyle(
                      color: AppKleuren.tekstZacht(d),
                      fontSize: AppMaten.fsKlein)),
            ],
          ),
        );

    return CardContainer(
      donker: d,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            getal('${Consistency.sessionsSince(sessies, grens)}', s.sessies30),
            getal('${Consistency.shotsSince(sessies, grens)}', s.slagen30),
            getal('${Consistency.weekStreak(sessies, nu)}', s.wekenOpRij),
          ]),
          const SizedBox(height: 16),
          // One box per week: the fuller, the more sessions. The number is
          // inside, so it does not rely on colour alone.
          Semantics(
            label: s.laatste12Weken,
            value: weken.join(', '),
            child: ExcludeSemantics(
              child: Row(
                children: [
                  for (var i = 0; i < weken.length; i++) ...[
                    if (i > 0) const SizedBox(width: 4),
                    Expanded(
                      child: Tooltip(
                        message:
                            '${s.datumKort(start.subtract(Duration(days: 7 * (weken.length - 1 - i))))}: ${s.sessies(weken[i])}',
                        child: AspectRatio(
                          aspectRatio: 1,
                          child: Container(
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(6),
                              color: weken[i] == 0
                                  ? null
                                  : AppKleuren.accent(d).withValues(
                                      alpha: _alpha(weken[i], meest)),
                              border: weken[i] == 0
                                  ? Border.all(color: AppKleuren.kaartRand(d))
                                  : null,
                            ),
                            child: weken[i] == 0
                                ? null
                                : Text('${weken[i]}',
                                    style: TextStyle(
                                        color: _alpha(weken[i], meest) > 0.6
                                            ? AppKleuren.opAccent(d)
                                            : AppKleuren.tekst(d),
                                        fontSize: AppMaten.fsKlein,
                                        fontWeight: FontWeight.w800)),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(s.laatste12Weken,
              style: TextStyle(
                  color: AppKleuren.tekstMos(d), fontSize: AppMaten.fsKlein)),
        ],
      ),
    );
  }
}
