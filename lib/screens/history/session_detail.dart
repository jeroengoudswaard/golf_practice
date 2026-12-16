import 'package:flutter/material.dart';

import '../../app_config.dart';
import '../../models/practice_session.dart';
import '../../services/practice_service.dart';
import '../../services/practice_stats.dart';
import '../../services/session_summary.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common/buttons.dart';
import '../../widgets/common/card_container.dart';
import '../../widgets/common/dialogs.dart';
import '../../widgets/drill_icon.dart';
import '../practice/session_view.dart';

/// One session: result in a few numbers and every shot (tap = correct it).
/// With [samenvatting] it is the "session done" screen after finishing.
class SessionDetail extends StatelessWidget {
  const SessionDetail({
    super.key,
    required this.config,
    required this.service,
    required this.sessieId,
    this.samenvatting = false,
  });

  final AppConfig config;
  final PracticeService service;
  final String sessieId;
  final bool samenvatting;

  PracticeSession? _sessie() {
    for (final s in service.allSessions) {
      if (s.id == sessieId) return s;
    }
    return null;
  }

  Future<void> _verwijder(BuildContext context, PracticeSession sessie) async {
    final s = config.strings;
    final ok = await bevestig(context,
        s: s,
        donker: config.isDonker,
        titel: s.sessieVerwijderen,
        jaTekst: s.verwijderen,
        gevaarlijk: true);
    if (!ok || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.pop(context);
    await service.deleteSession(sessie.id);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(s.sessieVerwijderd),
        // With an action a SnackBar stays until dismissed; close it after 5 s.
        persist: false,
        duration: const Duration(seconds: 5),
        action: SnackBarAction(
          label: s.ongedaanMaken,
          onPressed: () => service.restoreSession(sessie.id),
        ),
      ));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([config, service]),
      builder: (context, _) {
        final d = config.isDonker;
        final s = config.strings;
        final sessie = _sessie();
        if (sessie == null || sessie.deleted) {
          return Scaffold(appBar: AppBar());
        }
        final sum = SessionSummary.of(sessie);
        final nieuw = samenvatting
            ? PracticeStats.newLevel(sessie.drill, service.finished, sessie.id)
            : null;
        return Scaffold(
          appBar: AppBar(
            title: Text(samenvatting ? s.sessieKlaar : s.drillNaam(sessie.drill)),
            actions: [
              if (!sessie.isActive)
                IconButton(
                  tooltip: s.sessieVerwijderen,
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => _verwijder(context, sessie),
                ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            children: [
              CardContainer(
                donker: d,
                child: Row(
                  children: [
                    DrillIcoon(area: sessie.drill.area, donker: d),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(s.drillNaam(sessie.drill),
                              style: TextStyle(
                                  color: AppKleuren.tekst(d),
                                  fontSize: AppMaten.fsHero,
                                  fontWeight: FontWeight.w800)),
                          Text(
                            '${s.datum(sessie.startedAt)} · '
                            '${s.tijd(sessie.startedAt)}'
                            '${sum.duration == null ? '' : ' · ${s.duur(sum.duration!)}'}',
                            style: TextStyle(color: AppKleuren.tekstZacht(d)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (samenvatting && nieuw != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: CardContainer(
                    key: const Key('nieuw_niveau'),
                    donker: d,
                    child: Row(
                      children: [
                        Icon(Icons.emoji_events_outlined,
                            color: AppKleuren.accent(d)),
                        const SizedBox(width: 12),
                        Text(s.nieuwNiveau(nieuw),
                            style: TextStyle(
                                color: AppKleuren.tekst(d),
                                fontSize: AppMaten.fsGroot,
                                fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                ),
              SectieKop(donker: d, tekst: s.resultaat),
              _Cijfers(config: config, sum: sum),
              SectieKop(donker: d, tekst: s.slagenKop),
              if (sessie.shots.isEmpty)
                Text(s.slagen(0),
                    style: TextStyle(color: AppKleuren.tekstMos(d)))
              else
                SlagenLijst(config: config, service: service, sessie: sessie),
              if (samenvatting) ...[
                const SizedBox(height: 20),
                PrimaryButton(
                  donker: d,
                  breed: true,
                  tekst: s.klaar,
                  icoon: Icons.check,
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// Three numbers side by side, tabular figures.
class _Cijfers extends StatelessWidget {
  const _Cijfers({required this.config, required this.sum});

  final AppConfig config;
  final SessionSummary sum;

  @override
  Widget build(BuildContext context) {
    final d = config.isDonker;
    final s = config.strings;
    final tegels = <(String, String)>[
      if (sum.averageLeave != null)
        (s.gemiddeldeRest, s.meters(sum.averageLeave!, green: true))
      else if (sum.averageMiss != null)
        (s.gemiddeldeAfwijking, s.meters(sum.averageMiss!)),
      (s.trefkans, sum.shots == 0 ? '–' : '${sum.hits}/${sum.shots}'),
      (s.mishits, '${sum.mishits}'),
      if (sum.clubs.isNotEmpty) (s.clubLabel, sum.clubs.map(s.club).join(', ')),
    ];
    return CardContainer(
      donker: d,
      child: Wrap(
        spacing: 24,
        runSpacing: 12,
        children: [
          for (final t in tegels)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t.$2,
                    style: TextStyle(
                        color: AppKleuren.tekst(d),
                        fontSize: AppMaten.fsTitel,
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [FontFeature.tabularFigures()])),
                Text(t.$1,
                    style: TextStyle(
                        color: AppKleuren.tekstMos(d),
                        fontSize: AppMaten.fsKlein)),
              ],
            ),
        ],
      ),
    );
  }
}
