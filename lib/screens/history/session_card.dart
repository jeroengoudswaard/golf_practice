import 'package:flutter/material.dart';

import '../../app_config.dart';
import '../../l10n/app_strings.dart';
import '../../models/practice_session.dart';
import '../../services/practice_service.dart';
import '../../services/practice_stats.dart';
import '../../services/session_summary.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common/card_container.dart';
import '../../widgets/drill_icon.dart';
import 'session_detail.dart';

/// The result of a session in one line: "9 van 12 raak", "gem. 2,4 m van
/// de hole" or "gem. 4 m naast".
String sessieResultaat(AppStrings s, PracticeSession sessie) {
  final sum = SessionSummary.of(sessie);
  if (sum.shots == 0) return s.slagen(0);
  final leave = sum.averageLeave, miss = sum.averageMiss;
  if (leave != null) return '${s.gemiddeldeRest}: ${s.meters(leave, green: true)}';
  if (miss != null) return '${s.gemiddeldeAfwijking}: ${s.meters(miss)}';
  return s.raakVan(sum.hits, sum.shots);
}

/// One session in a list: icon, drill, date and result. Tap = detail.
class SessionCard extends StatelessWidget {
  const SessionCard({
    super.key,
    required this.config,
    required this.service,
    required this.sessie,
  });

  final AppConfig config;
  final PracticeService service;
  final PracticeSession sessie;

  @override
  Widget build(BuildContext context) {
    final d = config.isDonker;
    final s = config.strings;
    final sum = SessionSummary.of(sessie);
    return CardContainer(
      donker: d,
      padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => SessionDetail(
              config: config, service: service, sessieId: sessie.id),
        ),
      ),
      child: Row(
        children: [
          DrillIcoon(area: sessie.drill.area, donker: d),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.drillNaam(sessie.drill),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppKleuren.tekst(d),
                    fontSize: AppMaten.fsGroot,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    s.datum(sessie.startedAt),
                    s.slagen(sum.shots),
                    // Which club(s), so two sessions of the same drill with
                    // different clubs are easy to tell apart.
                    if (ClubStats.appliesTo(sessie.drill) && sum.clubs.isNotEmpty)
                      sum.clubs.map(s.club).join(', '),
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      color: AppKleuren.tekstMos(d), fontSize: AppMaten.fsKlein),
                ),
                const SizedBox(height: 2),
                Text(
                  sessie.isActive ? s.lopend : sessieResultaat(s, sessie),
                  style: TextStyle(
                      color: AppKleuren.tekstZacht(d),
                      fontSize: AppMaten.fsBasis),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right, color: AppKleuren.tekstMos(d)),
        ],
      ),
    );
  }
}
