import 'package:flutter/material.dart';

import '../../app_config.dart';
import '../../l10n/app_strings.dart';
import '../../models/drill.dart';
import '../../models/drill_goals.dart';
import '../../services/practice_service.dart';
import '../../services/practice_stats.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common/buttons.dart';
import '../../widgets/common/card_container.dart';
import '../../widgets/common/dialogs.dart';
import '../../widgets/drill_icon.dart';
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
  String? _doelFout;

  @override
  void dispose() {
    _doel.dispose();
    super.dispose();
  }

  String _doelTekst(Drill drill) {
    final g = DrillGoals.goalFor(drill);
    final s = widget.config.strings;
    return drill.isMeasured
        ? s.afstandGetal(g, green: AppStrings.uitslagOpGreen(drill))
        : '${(g * 100).round()}';
  }

  Future<void> _bewaarDoel(Drill drill) async {
    final s = widget.config.strings;
    final v = double.tryParse(_doel.text.trim().replaceAll(',', '.'));
    final waarde = v == null
        ? null
        : (drill.isMeasured
            ? s.naarMeters(v, green: AppStrings.uitslagOpGreen(drill))
            : v / 100);
    if (waarde == null ||
        !waarde.isFinite ||
        waarde <= 0 ||
        (!drill.isMeasured && waarde > 1)) {
      setState(() => _doelFout = s.ongeldigDoel);
      return;
    }
    await widget.service.setGoal(drill.id, waarde);
    if (!mounted) return;
    setState(() => _doelFout = null);
    FocusScope.of(context).unfocus();
  }

  Future<void> _standaard(Drill drill) async {
    await widget.service.setGoal(drill.id, null);
    if (!mounted) return;
    setState(() {
      _doelFout = null;
      _doel.text = _doelTekst(drill);
    });
  }

  Future<void> _verwijder(Drill drill) async {
    final s = widget.config.strings;
    final ok = await bevestig(context,
        s: s,
        donker: widget.config.isDonker,
        titel: s.drillVerwijderen,
        tekst: s.drillVerwijderenUitleg,
        jaTekst: s.verwijderen,
        gevaarlijk: true);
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
        if (_doel.text.isEmpty && _doelFout == null) {
          _doel.text = _doelTekst(drill);
        }
        final d = widget.config.isDonker;
        final s = widget.config.strings;
        final sessies = widget.service.allSessions;
        final stats = PracticeStats.forDrill(
            sessies.where((x) => x.isFinished), drill.id);
        final voortgang = PracticeStats.progress(drill, stats);
        final trend = PracticeStats.trendFor(sessies, drill.id);

        return Scaffold(
          appBar: AppBar(
            title: Text(s.drillNaam(drill)),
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
                          drill: drill),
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
              CardContainer(
                donker: d,
                child: Row(
                  children: [
                    DrillIcoon(area: drill.area, donker: d),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(s.gebied(drill.area),
                              style: TextStyle(
                                  color: AppKleuren.tekst(d),
                                  fontWeight: FontWeight.w700)),
                          Text(
                              '${s.drillMeta(drill)} · ${s.doelModus(drill.mode)}',
                              style:
                                  TextStyle(color: AppKleuren.tekstZacht(d))),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              SectieKop(donker: d, tekst: s.regelKop),
              Text(s.regel(drill), style: TextStyle(color: AppKleuren.tekst(d))),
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
                                onGestart: widget.onGestart),
                          ),
                        ),
                child: ListTile(
                  title: Text(
                    voortgang == null
                        ? s.nogTeWeinig(stats.shots)
                        : s.metriek(voortgang),
                    style: TextStyle(
                        color: AppKleuren.tekst(d),
                        fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    '${s.sessies(stats.sessions)} · ${s.trend(trend.trend)}',
                    style: TextStyle(color: AppKleuren.tekstZacht(d)),
                  ),
                  trailing: stats.sessions == 0
                      ? null
                      : Icon(Icons.chevron_right,
                          color: AppKleuren.tekstMos(d)),
                ),
              ),
              SectieKop(
                donker: d,
                tekst: s.mijnDoel,
                actie: DrillGoals.hasCustom(drill.id)
                    ? TextButton(
                        onPressed: () => _standaard(drill),
                        child: Text(s.standaardDoel))
                    : null,
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _doel,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        helperText: s.doelUitleg(drill),
                        helperMaxLines: 2,
                        errorText: _doelFout,
                        suffixText: drill.isMeasured
                            ? s.eenheid(green: AppStrings.uitslagOpGreen(drill))
                            : '%',
                      ),
                      onSubmitted: (_) => _bewaarDoel(drill),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    height: 56,
                    child: SecondaryButton(
                      donker: d,
                      tekst: s.opslaan,
                      onPressed: () => _bewaarDoel(drill),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              PrimaryButton(
                donker: d,
                breed: true,
                tekst: s.start,
                icoon: Icons.play_arrow_rounded,
                onPressed: widget.service.busy ? null : () => _start(drill),
              ),
            ],
          ),
        );
      },
    );
  }
}
