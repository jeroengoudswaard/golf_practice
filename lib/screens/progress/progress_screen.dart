import 'package:flutter/material.dart';

import '../../app_config.dart';
import '../../services/practice_recommendations.dart';
import '../../services/practice_service.dart';
import '../../services/practice_stats.dart';
import '../../services/sg_profile.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common/buttons.dart';
import '../../widgets/common/card_container.dart';
import '../../widgets/drill_icon.dart';
import '../history/history_screen.dart';
import '../practice/practice_screen.dart';
import 'consistentie_kaart.dart';
import 'drill_progress.dart';

/// Tab 3: all statistics in one place. Consistency first, then the one
/// drill to work on, then each drill against its own goal (tap = chart
/// and sessions), then strokes gained on the course when linked.
class ProgressScreen extends StatelessWidget {
  const ProgressScreen({
    super.key,
    required this.config,
    required this.service,
    required this.onGestart,
  });

  final AppConfig config;
  final PracticeService service;
  final VoidCallback onGestart;

  @override
  Widget build(BuildContext context) {
    final d = config.isDonker;
    final s = config.strings;
    final sessies = service.allSessions;
    final reports = PracticeStats.reports(sessies);

    return Scaffold(
      appBar: AppBar(
        title: Text(s.tabProgress),
        actions: [
          IconButton(
            tooltip: s.geschiedenis,
            icon: const Icon(Icons.history),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                  builder: (_) =>
                      HistoryScreen(config: config, service: service)),
            ),
          ),
        ],
      ),
      body: reports.isEmpty
          ? ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              children: [
                const SizedBox(height: 40),
                LegeStaat(
                  donker: d,
                  icoon: Icons.insights,
                  titel: s.geenData,
                  uitleg: s.geenDataUitleg,
                ),
                if (service.sg != null) _SgKaart(config: config, sg: service.sg!),
              ],
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              children: [
                SectieKop(donker: d, tekst: s.consistentie),
                ConsistentieKaart(config: config, sessies: sessies),
                SectieKop(donker: d, tekst: s.eerstAanWerken),
                _FocusKaart(
                    config: config,
                    service: service,
                    reports: reports,
                    onGestart: onGestart),
                SectieKop(donker: d, tekst: s.perDrill),
                CardContainer(
                  donker: d,
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (var i = 0; i < reports.length; i++) ...[
                        if (i > 0)
                          Divider(height: 1, color: AppKleuren.kaartRand(d)),
                        _DrillRij(
                            config: config,
                            service: service,
                            report: reports[i],
                            onGestart: onGestart),
                      ],
                    ],
                  ),
                ),
                if (service.sg != null) ...[
                  SectieKop(donker: d, tekst: s.opDeBaan),
                  _SgKaart(config: config, sg: service.sg!),
                ],
              ],
            ),
    );
  }
}

class _FocusKaart extends StatelessWidget {
  const _FocusKaart({
    required this.config,
    required this.service,
    required this.reports,
    required this.onGestart,
  });

  final AppConfig config;
  final PracticeService service;
  final List<DrillReport> reports;
  final VoidCallback onGestart;

  @override
  Widget build(BuildContext context) {
    final d = config.isDonker;
    final s = config.strings;
    PracticeRecommendation? eerste;
    for (final r in service.recommendations) {
      if (r.belowGoal) {
        eerste = r;
        break;
      }
    }
    if (eerste == null) {
      final heeftOordeel = reports.any((r) => r.progress != null);
      return CardContainer(
        donker: d,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(heeftOordeel ? s.alleOpDoel : s.teWeinigData,
                style: TextStyle(
                    color: AppKleuren.tekst(d),
                    fontSize: AppMaten.fsHero,
                    fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(heeftOordeel ? s.alleOpDoelUitleg : s.teWeinigDataUitleg,
                style: TextStyle(color: AppKleuren.tekstZacht(d))),
          ],
        ),
      );
    }
    final rec = eerste;
    return CardContainer(
      donker: d,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              DrillIcoon(area: rec.drill.area, donker: d),
              const SizedBox(width: 12),
              Expanded(
                child: Text(s.drillNaam(rec.drill),
                    style: TextStyle(
                        color: AppKleuren.tekst(d),
                        fontSize: AppMaten.fsHero,
                        fontWeight: FontWeight.w800)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(s.bewijs(rec), style: TextStyle(color: AppKleuren.tekstZacht(d))),
          const SizedBox(height: 12),
          PrimaryButton(
            donker: d,
            breed: true,
            tekst: s.oefenDit,
            icoon: Icons.play_arrow_rounded,
            onPressed: service.busy
                ? null
                : () async {
                    if (await startDrill(context, config, service, rec.drill)) {
                      onGestart();
                    }
                  },
          ),
        ],
      ),
    );
  }
}

/// Icon and words together, so a trend is readable without colour.
IconData trendIcoon(Trend t) => switch (t) {
      Trend.improving => Icons.trending_up,
      Trend.stable => Icons.trending_flat,
      Trend.declining => Icons.trending_down,
      Trend.insufficient => Icons.hourglass_empty,
    };

class _DrillRij extends StatelessWidget {
  const _DrillRij({
    required this.config,
    required this.service,
    required this.report,
    required this.onGestart,
  });

  final AppConfig config;
  final PracticeService service;
  final DrillReport report;
  final VoidCallback onGestart;

  @override
  Widget build(BuildContext context) {
    final d = config.isDonker;
    final s = config.strings;
    final p = report.progress;
    final onder = p != null && p.belowGoal;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      leading: DrillIcoon(area: report.drill.area, donker: d),
      title: Text(s.drillNaam(report.drill),
          style:
              TextStyle(color: AppKleuren.tekst(d), fontWeight: FontWeight.w700)),
      subtitle: Text(
        p == null ? s.nogTeWeinig(report.stats.shots) : s.metriek(p),
        style: TextStyle(
            color: onder ? AppKleuren.gevaar(d) : AppKleuren.tekstZacht(d)),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(trendIcoon(report.trend.trend),
              size: 20, color: AppKleuren.tekstZacht(d)),
          Icon(Icons.chevron_right, color: AppKleuren.tekstMos(d)),
        ],
      ),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => DrillProgress(
              config: config,
              service: service,
              drillId: report.drill.id,
              onGestart: onGestart),
        ),
      ),
    );
  }
}

/// Strokes gained per round per category, from strokes_gained.
class _SgKaart extends StatelessWidget {
  const _SgKaart({required this.config, required this.sg});

  final AppConfig config;
  final SgProfile sg;

  @override
  Widget build(BuildContext context) {
    final d = config.isDonker;
    final s = config.strings;
    return CardContainer(
      donker: d,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final c in SgCategory.values)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(s.sgCategorie(c),
                        style: TextStyle(color: AppKleuren.tekst(d))),
                  ),
                  Text(
                    s.sg(sg.perRound[c] ?? 0),
                    style: TextStyle(
                      color: (sg.perRound[c] ?? 0) < 0
                          ? AppKleuren.gevaar(d)
                          : AppKleuren.succes(d),
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 6),
          Text(s.opDeBaanUitleg(sg.rounds),
              style: TextStyle(
                  color: AppKleuren.tekstMos(d), fontSize: AppMaten.fsKlein)),
        ],
      ),
    );
  }
}
