import 'package:flutter/material.dart';

import '../../app_config.dart';
import '../../models/drill.dart';
import '../../services/consistency.dart';
import '../../services/practice_recommendations.dart';
import '../../services/practice_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common/tab_app_bar.dart';
import '../../widgets/common/buttons.dart';
import '../../widgets/common/card_container.dart';
import '../../widgets/common/dialogs.dart';
import '../../widgets/drill_icon.dart';
import '../history/history_screen.dart';
import '../drills/drill_detail.dart';
import '../history/session_card.dart';
import 'session_view.dart';

/// Tab 1. A running session is shown here directly (full screen);
/// otherwise a start screen that answers one question: what do I do now?
class PracticeScreen extends StatelessWidget {
  const PracticeScreen({
    super.key,
    required this.config,
    required this.service,
    required this.onAlleDrills,
  });

  final AppConfig config;
  final PracticeService service;
  final VoidCallback onAlleDrills;

  @override
  Widget build(BuildContext context) {
    if (service.active != null) {
      return SessionView(config: config, service: service);
    }
    return _StartScherm(
      config: config,
      service: service,
      onAlleDrills: onAlleDrills,
    );
  }
}

/// Starts [drill] and reports a failure. Shared by every Start button.
Future<bool> startDrill(
  BuildContext context,
  AppConfig config,
  PracticeService service,
  Drill drill,
) async {
  final s = config.strings;
  if (service.active != null) {
    toonMelding(context, s.eersteSessieKlaar);
    return false;
  }
  try {
    await service.start(drill);
    return true;
  } catch (_) {
    if (context.mounted) toonMelding(context, s.opslaanMislukt);
    return false;
  }
}

class _StartScherm extends StatelessWidget {
  const _StartScherm({
    required this.config,
    required this.service,
    required this.onAlleDrills,
  });

  final AppConfig config;
  final PracticeService service;
  final VoidCallback onAlleDrills;

  @override
  Widget build(BuildContext context) {
    final d = config.isDonker;
    final s = config.strings;
    if (service.loadError != null) {
      return Scaffold(
        appBar: tabAppBar(s.tabOefenen),
        body: LegeStaat(
          donker: d,
          icoon: Icons.error_outline,
          titel: s.laadFout(service.loadError!),
        ),
      );
    }
    final recs = service.recommendations;
    final volgend = recs.first;
    final anderen = recs.skip(1).take(3).toList();
    final now = DateTime.now();
    final weekRegel = s.weekRegel(
      Consistency.sessionsSince(
        service.allSessions,
        Consistency.weekStart(now),
      ),
      Consistency.weekStreak(service.allSessions, now),
    );
    final recent = service.finished.take(3).toList();

    return Scaffold(
      appBar: tabAppBar(s.tabOefenen),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          if (weekRegel != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                weekRegel,
                style: TextStyle(color: AppKleuren.tekstZacht(d)),
              ),
            ),
          _VolgendeKaart(config: config, service: service, rec: volgend),
          if (anderen.isNotEmpty) ...[
            SectieKop(donker: d, tekst: s.ookGoed),
            CardContainer(
              donker: d,
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < anderen.length; i++) ...[
                    if (i > 0)
                      Divider(height: 1, color: AppKleuren.kaartRand(d)),
                    _AanbevelingRij(
                      config: config,
                      service: service,
                      rec: anderen[i],
                    ),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: onAlleDrills,
              icon: const Icon(Icons.list_alt),
              label: Text(s.alleDrills),
            ),
          ),
          if (recent.isNotEmpty) ...[
            SectieKop(
              donker: d,
              tekst: s.recenteSessies,
              actie: TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        HistoryScreen(config: config, service: service),
                  ),
                ),
                child: Text(s.alleSessies),
              ),
            ),
            for (final sessie in recent) ...[
              SessionCard(config: config, service: service, sessie: sessie),
              const SizedBox(height: 10),
            ],
          ],
        ],
      ),
    );
  }
}

/// The one drill that is up now, with the one Start button of this screen.
class _VolgendeKaart extends StatelessWidget {
  const _VolgendeKaart({
    required this.config,
    required this.service,
    required this.rec,
  });

  final AppConfig config;
  final PracticeService service;
  final PracticeRecommendation rec;

  @override
  Widget build(BuildContext context) {
    final d = config.isDonker;
    final s = config.strings;
    final drill = rec.drill;
    final opvallend =
        rec.kind == RecommendationKind.belowGoal || rec.sgPerRound != null;
    return CardContainer(
      donker: d,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            s.volgendeOefening.toUpperCase(),
            style: TextStyle(
              color: AppKleuren.accent(d),
              fontSize: AppMaten.fsKlein,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              DrillIcoon(area: drill.area, donker: d),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.drillNaam(drill),
                      style: TextStyle(
                        color: AppKleuren.tekst(d),
                        fontSize: AppMaten.fsTitel,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      '${s.gebied(drill.area)} · ${s.drillMeta(drill)}',
                      style: TextStyle(color: AppKleuren.tekstZacht(d)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: Pil(
              tekst: s.reden(rec),
              kleur: opvallend ? AppKleuren.accent(d) : AppKleuren.info(d),
              icoon: opvallend ? Icons.priority_high : Icons.info_outline,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            s.bewijs(rec),
            style: TextStyle(
              color: AppKleuren.tekstZacht(d),
              fontSize: AppMaten.fsBasis,
            ),
          ),
          const SizedBox(height: 16),
          PrimaryButton(
            donker: d,
            breed: true,
            tekst: s.start,
            icoon: Icons.play_arrow_rounded,
            onPressed: service.busy
                ? null
                : () => startDrill(context, config, service, drill),
          ),
        ],
      ),
    );
  }
}

/// A quiet row: tap = the drill page.
class _AanbevelingRij extends StatelessWidget {
  const _AanbevelingRij({
    required this.config,
    required this.service,
    required this.rec,
  });

  final AppConfig config;
  final PracticeService service;
  final PracticeRecommendation rec;

  @override
  Widget build(BuildContext context) {
    final d = config.isDonker;
    final s = config.strings;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      leading: DrillIcoon(area: rec.drill.area, donker: d),
      title: Text(
        s.drillNaam(rec.drill),
        style: TextStyle(
          color: AppKleuren.tekst(d),
          fontWeight: FontWeight.w700,
        ),
      ),
      subtitle: Text(
        s.reden(rec),
        style: TextStyle(color: AppKleuren.tekstZacht(d)),
      ),
      // Rows open a page everywhere in the app; only buttons start things.
      trailing: Icon(Icons.chevron_right, color: AppKleuren.tekstMos(d)),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => DrillDetail(
              config: config,
              service: service,
              drillId: rec.drill.id,
              onGestart: () {}),
        ),
      ),
    );
  }
}
