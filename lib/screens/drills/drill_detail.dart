import 'package:flutter/material.dart';

import '../../app_config.dart';
import '../../l10n/app_strings.dart';
import '../../models/drill.dart';
import '../../models/drill_goals.dart';
import '../../models/drill_levels.dart';
import '../../services/practice_service.dart';
import '../../services/practice_stats.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common/buttons.dart';
import '../../widgets/common/card_container.dart';
import '../../widgets/common/dialogs.dart';
import '../practice/practice_screen.dart';
import '../progress/drill_progress.dart';
import 'drill_editor.dart';

/// One drill: how it works, your numbers, your goal and the Start button.
class DrillDetail extends StatefulWidget {
  const DrillDetail({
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
  State<DrillDetail> createState() => _DrillDetailState();
}

class _DrillDetailState extends State<DrillDetail> {
  final TextEditingController _doel = TextEditingController();
  final TextEditingController _afstand = TextEditingController();
  bool _gevuld = false;

  @override
  void dispose() {
    _doel.dispose();
    _afstand.dispose();
    super.dispose();
  }

  String _afstandTekst(Drill drill) => widget.config.strings.afstandGetal(
    drill.minDistance,
    green: AppStrings.doelOpGreen(drill),
  );

  double? _leesAfstand(Drill drill, String tekst) {
    final v = double.tryParse(tekst.trim().replaceAll(',', '.'));
    if (v == null || !v.isFinite || v <= 0) return null;
    final m = widget.config.strings.naarMeters(
      v,
      green: AppStrings.doelOpGreen(drill),
    );
    return m > 500 ? null : m;
  }

  Future<void> _bewaarAfstand(Drill drill) async {
    final m = _leesAfstand(drill, _afstand.text);
    if (m == null) return;
    await widget.service.setFixedDistance(drill.id, m);
    if (mounted) FocusScope.of(context).unfocus();
  }

  Future<void> _standaardAfstand(Drill drill) async {
    await widget.service.setFixedDistance(drill.id, null);
    final nieuw = widget.service.drillById(drill.id);
    if (mounted && nieuw != null) _afstand.text = _afstandTekst(nieuw);
  }

  double? _leesDoel(Drill drill, String tekst) {
    final v = double.tryParse(tekst.trim().replaceAll(',', '.'));
    if (v == null) return null;
    final waarde = drill.isMeasured
        ? widget.config.strings.naarMeters(
            v,
            green: AppStrings.uitslagOpGreen(drill),
          )
        : v / 100;
    if (!waarde.isFinite || waarde <= 0 || (!drill.isMeasured && waarde > 1)) {
      return null;
    }
    return waarde;
  }

  String _doelTekst(Drill drill) {
    final g = DrillGoals.goalFor(drill);
    final s = widget.config.strings;
    return drill.isMeasured
        ? s.afstandGetal(g, green: AppStrings.uitslagOpGreen(drill))
        : '${(g * 100).round()}';
  }

  Future<void> _bewaarDoel(Drill drill) async {
    final waarde = _leesDoel(drill, _doel.text);
    if (waarde == null) return;
    await widget.service.setGoal(drill.id, waarde);
    if (mounted) FocusScope.of(context).unfocus();
  }

  Future<void> _standaard(Drill drill) async {
    await widget.service.setGoal(drill.id, null);
    if (!mounted) return;
    _doel.text = _doelTekst(drill);
  }

  Future<void> _verwijder(Drill drill) async {
    final s = widget.config.strings;
    final ok = await bevestig(
      context,
      s: s,
      donker: widget.config.isDonker,
      titel: s.drillVerwijderen,
      tekst: s.drillVerwijderenUitleg,
      jaTekst: s.verwijderen,
      gevaarlijk: true,
    );
    if (!ok || !mounted) return;
    Navigator.pop(context);
    await widget.service.deleteCustomDrill(drill.id);
  }

  Future<void> _start(Drill drill) async {
    final nav = Navigator.of(context);
    if (await startDrill(context, widget.config, widget.service, drill)) {
      nav.popUntil((r) => r.isFirst);
      widget.onGestart();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([widget.config, widget.service]),
      builder: (context, _) {
        final drill = widget.service.drillById(widget.drillId);
        if (drill == null) return Scaffold(appBar: AppBar());
        if (!_gevuld) {
          _gevuld = true;
          _doel.text = _doelTekst(drill);
          _afstand.text = _afstandTekst(drill);
        }
        final d = widget.config.isDonker;
        final s = widget.config.strings;
        final sessies = widget.service.allSessions;
        final stats = PracticeStats.forDrill(
          sessies.where((x) => x.isFinished),
          drill.id,
        );
        final voortgang = PracticeStats.progress(drill, stats);
        final trend = PracticeStats.trendFor(sessies, drill.id);
        final niveaus = DrillLevels.targets(drill.id, DrillGoals.handicap);
        final sterren = voortgang == null || niveaus == null
            ? null
            : DrillLevels.stars(drill.id, voortgang.value, DrillGoals.handicap);

        return Scaffold(
          appBar: AppBar(
            title: Text(s.gebied(drill.area)),
            actions: [
              if (drill.isCustom) ...[
                IconButton(
                  tooltip: s.bewerken,
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => DrillEditor(
                        config: widget.config,
                        service: widget.service,
                        drill: drill,
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: s.verwijderen,
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => _verwijder(drill),
                ),
              ],
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            children: [
              // The full name as the page heading: the bar above only says
              // where you are (the area), so long names are never cut off.
              Text(
                s.drillNaam(drill),
                style: TextStyle(
                  color: AppKleuren.tekst(d),
                  fontSize: AppMaten.fsTitel,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${s.drillMeta(drill)} · ${s.drillModus(drill)}',
                style: TextStyle(color: AppKleuren.tekstZacht(d)),
              ),
              const SizedBox(height: 16),
              PrimaryButton(
                donker: d,
                breed: true,
                tekst: s.start,
                icoon: Icons.play_arrow_rounded,
                onPressed: widget.service.busy ? null : () => _start(drill),
              ),
              SectieKop(donker: d, tekst: s.regelKop),
              if (s.drillUitleg(drill) != null) ...[
                Text(
                  s.drillUitleg(drill)!,
                  style: TextStyle(
                    color: AppKleuren.tekst(d),
                    fontSize: AppMaten.fsGroot,
                  ),
                ),
                const SizedBox(height: 6),
              ],
              Text(
                s.regel(drill),
                style: TextStyle(color: AppKleuren.tekstZacht(d)),
              ),
              if (s.teMakkelijk(drill) != null) ...[
                const SizedBox(height: 6),
                Text(
                  s.teMakkelijk(drill)!,
                  key: const Key('te_makkelijk'),
                  style: TextStyle(
                    color: AppKleuren.tekstZacht(d),
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
              SectieKop(donker: d, tekst: s.jouwCijfers),
              CardContainer(
                donker: d,
                padding: EdgeInsets.zero,
                onTap: stats.sessions == 0
                    ? null
                    : () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => DrillProgress(
                            config: widget.config,
                            service: widget.service,
                            drillId: drill.id,
                            onGestart: widget.onGestart,
                          ),
                        ),
                      ),
                child: ListTile(
                  title: Text(
                    voortgang == null
                        ? s.nogTeWeinig(stats.shots)
                        : sterren == null
                            ? s.metriek(voortgang)
                            : '${s.metriek(voortgang)}  ${s.sterren(sterren)}',
                    style: TextStyle(
                      color: AppKleuren.tekst(d),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text(
                    [
                      '${s.sessies(stats.sessions)} · ${s.trend(trend.trend)}',
                      if (niveaus != null)
                        '${s.niveausVoor(DrillGoals.handicap)}: ${s.niveauRij(drill, niveaus)}',
                      if (niveaus != null &&
                          widget.service.handicapSource == HandicapSource.assumed)
                        s.hcpInvullenHint,
                    ].join('\n'),
                    style: TextStyle(color: AppKleuren.tekstZacht(d)),
                  ),
                  trailing: stats.sessions == 0
                      ? null
                      : Icon(
                          Icons.chevron_right,
                          color: AppKleuren.tekstMos(d),
                        ),
                ),
              ),
              if (PracticeService.canSetDistance(drill)) ...[
                SectieKop(
                  donker: d,
                  tekst: s.vasteAfstand,
                  actie: widget.service.fixedDistances.containsKey(drill.id)
                      ? TextButton(
                          onPressed: () => _standaardAfstand(drill),
                          child: Text(s.standaardAfstand),
                        )
                      : null,
                ),
                _InstelRij(
                  veldKey: const Key('vaste_afstand'),
                  controller: _afstand,
                  donker: d,
                  opslaanTekst: s.opslaan,
                  helper: s.vasteAfstandUitleg(drill),
                  suffix: s.eenheid(green: AppStrings.doelOpGreen(drill)),
                  geldig: (t) => _leesAfstand(drill, t) != null,
                  onOpslaan: () => _bewaarAfstand(drill),
                ),
              ],
              SectieKop(
                donker: d,
                tekst: s.mijnDoel,
                actie: DrillGoals.hasCustom(drill.id)
                    ? TextButton(
                        onPressed: () => _standaard(drill),
                        child: Text(s.standaardDoel),
                      )
                    : null,
              ),
              _InstelRij(
                veldKey: const Key('mijn_doel'),
                controller: _doel,
                donker: d,
                opslaanTekst: s.opslaan,
                helper: s.doelUitleg(drill),
                suffix: drill.isMeasured
                    ? s.eenheid(green: AppStrings.uitslagOpGreen(drill))
                    : '%',
                geldig: (t) => _leesDoel(drill, t) != null,
                onOpslaan: () => _bewaarDoel(drill),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// A number field with Save. Save is only active with a valid value, so
/// no error text is needed.
class _InstelRij extends StatelessWidget {
  const _InstelRij({
    required this.veldKey,
    required this.controller,
    required this.donker,
    required this.opslaanTekst,
    required this.helper,
    required this.suffix,
    required this.geldig,
    required this.onOpslaan,
  });

  final Key veldKey;
  final TextEditingController controller;
  final bool donker;
  final String opslaanTekst, helper, suffix;
  final bool Function(String) geldig;
  final VoidCallback onOpslaan;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, waarde, _) {
        final ok = geldig(waarde.text);
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextField(
                key: veldKey,
                controller: controller,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  helperText: helper,
                  helperMaxLines: 2,
                  suffixText: suffix,
                ),
                onSubmitted: (_) => ok ? onOpslaan() : null,
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              height: 56,
              child: SecondaryButton(
                donker: donker,
                tekst: opslaanTekst,
                onPressed: ok ? onOpslaan : null,
              ),
            ),
          ],
        );
      },
    );
  }
}
