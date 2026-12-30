import 'package:flutter/material.dart';

import '../../app_config.dart';
import '../../l10n/app_strings.dart';
import '../../models/drill_goals.dart';
import '../../models/drill_levels.dart';
import '../../models/shot_shape.dart';
import '../../services/practice_service.dart';
import '../../services/practice_stats.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common/buttons.dart';
import '../../widgets/common/card_container.dart';
import '../history/session_card.dart';
import '../practice/practice_screen.dart';
import 'drill_chart.dart';
import 'progress_screen.dart';

/// One drill over time: where you stand against your goal, the trend, a
/// chart per session and the sessions themselves.
class DrillProgress extends StatelessWidget {
  const DrillProgress({
    super.key,
    required this.config,
    required this.service,
    required this.drillId,
    required this.onGestart,
  });

  final AppConfig config;
  final PracticeService service;
  final String drillId;
  final VoidCallback onGestart;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([config, service]),
      builder: (context, _) {
        final d = config.isDonker;
        final s = config.strings;
        final alle = service.allSessions;
        final sessies =
            service.finished.where((x) => x.drill.id == drillId).toList();
        final drill = service.drillById(drillId) ??
            (sessies.isEmpty ? null : sessies.first.drill);
        if (drill == null) return Scaffold(appBar: AppBar());
        final stats = PracticeStats.forDrill(sessies, drillId);
        final p = PracticeStats.progress(drill, stats);
        final trend = PracticeStats.trendFor(alle, drillId);
        final punten = PracticeStats.sessionPoints(alle, drillId);
        final niveaus = DrillLevels.targets(drillId, DrillGoals.handicap);
        final sterren = p == null || niveaus == null
            ? null
            : DrillLevels.stars(drillId, p.value, DrillGoals.handicap);
        final perClub = ClubStats.appliesTo(drill)
            ? ClubStats.of(sessies, drillId)
            : const <String, ClubResult>{};
        final vormen = drill.shape
            ? ShapeStats.of(sessies, drillId)
            : const <ShotShape, ShapeResult>{};

        return Scaffold(
          appBar: AppBar(title: Text(s.tabProgress)),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            children: [
              Text(s.drillNaam(drill),
                  style: TextStyle(
                      color: AppKleuren.tekst(d),
                      fontSize: AppMaten.fsTitel,
                      fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),
              CardContainer(
                donker: d,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                              p == null ? s.nogTeWeinig(stats.shots) : s.metriek(p),
                              style: TextStyle(
                                  color: AppKleuren.tekst(d),
                                  fontSize: AppMaten.fsTitel,
                                  fontWeight: FontWeight.w800)),
                        ),
                        if (sterren != null)
                          Text(s.sterren(sterren),
                              key: const Key('sterren'),
                              style: TextStyle(
                                  color: AppKleuren.accent(d),
                                  fontSize: AppMaten.fsTitel,
                                  letterSpacing: 2)),
                      ],
                    ),
                    if (sterren != null)
                      Text(
                          s.volgendNiveau(drill, sterren,
                              niveaus![sterren.clamp(0, 2)], DrillGoals.handicap),
                          style: TextStyle(color: AppKleuren.tekstZacht(d))),
                    if (p != null)
                      Text(s.doelTekst(p),
                          style: TextStyle(
                              color: p.belowGoal
                                  ? AppKleuren.gevaar(d)
                                  : AppKleuren.succes(d),
                              fontWeight: FontWeight.w600)),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(trendIcoon(trend.trend),
                            size: 20, color: AppKleuren.tekstZacht(d)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                              '${s.trend(trend.trend)} · ${s.trendDetail(trend, green: AppStrings.uitslagOpGreen(drill))}',
                              style:
                                  TextStyle(color: AppKleuren.tekstZacht(d))),
                        ),
                      ],
                    ),
                    Text(
                        '${s.slagen(stats.shots)} · ${s.sessies(stats.sessions)}',
                        style: TextStyle(
                            color: AppKleuren.tekstMos(d),
                            fontSize: AppMaten.fsKlein)),
                  ],
                ),
              ),
              SectieKop(donker: d, tekst: s.perSessie),
              CardContainer(
                donker: d,
                padding: const EdgeInsets.fromLTRB(8, 16, 16, 8),
                child: DrillChart(
                  punten: punten,
                  meters: drill.isMeasured,
                  green: AppStrings.uitslagOpGreen(drill),
                  doel: DrillGoals.goalFor(drill),
                  donker: d,
                  s: s,
                ),
              ),
              if (perClub.isNotEmpty) ...[
                SectieKop(donker: d, tekst: s.perClubKop),
                CardContainer(
                  key: const Key('per_club'),
                  donker: d,
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (final e in perClub.entries) ...[
                        if (e.key != perClub.keys.first)
                          Divider(height: 1, color: AppKleuren.kaartRand(d)),
                        ListTile(
                          dense: true,
                          title: Text(s.club(e.key),
                              style: TextStyle(
                                  color: AppKleuren.tekst(d),
                                  fontSize: AppMaten.fsGroot,
                                  fontWeight: FontWeight.w600)),
                          subtitle: Text(
                              e.value.averageMiss == null
                                  ? s.slagen(e.value.shots)
                                  : '${s.gemiddeldeAfwijking}: ${s.meters(e.value.averageMiss!)}',
                              style: TextStyle(color: AppKleuren.tekstMos(d))),
                          trailing: Text(
                              s.raakVan(e.value.hits, e.value.shots),
                              style: TextStyle(
                                  color: AppKleuren.tekstZacht(d),
                                  fontFeatures: const [
                                    FontFeature.tabularFigures()
                                  ])),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
              if (vormen.isNotEmpty) ...[
                SectieKop(donker: d, tekst: s.perVormKop),
                CardContainer(
                  key: const Key('per_vorm'),
                  donker: d,
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (final e in vormen.entries) ...[
                        if (e.key != vormen.keys.first)
                          Divider(height: 1, color: AppKleuren.kaartRand(d)),
                        ListTile(
                          dense: true,
                          title: Text(s.vorm(e.key),
                              style: TextStyle(
                                  color: AppKleuren.tekst(d),
                                  fontSize: AppMaten.fsGroot,
                                  fontWeight: FontWeight.w600)),
                          subtitle: e.value.mostCommonMiss == null
                              ? null
                              : Text(s.vaakstMis(e.value.mostCommonMiss!),
                                  style: TextStyle(
                                      color: AppKleuren.tekstMos(d))),
                          trailing: Text(
                              s.raakVan(e.value.hits, e.value.shots),
                              style: TextStyle(
                                  color: AppKleuren.tekstZacht(d),
                                  fontFeatures: const [
                                    FontFeature.tabularFigures()
                                  ])),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),
              PrimaryButton(
                donker: d,
                breed: true,
                tekst: s.oefenDit,
                icoon: Icons.play_arrow_rounded,
                onPressed: service.busy
                    ? null
                    : () async {
                        final nav = Navigator.of(context);
                        if (await startDrill(context, config, service, drill)) {
                          nav.popUntil((r) => r.isFirst);
                          onGestart();
                        }
                      },
              ),
              SectieKop(donker: d, tekst: s.alleSessies),
              for (final sessie in sessies) ...[
                SessionCard(config: config, service: service, sessie: sessie),
                const SizedBox(height: 10),
              ],
            ],
          ),
        );
      },
    );
  }
}
