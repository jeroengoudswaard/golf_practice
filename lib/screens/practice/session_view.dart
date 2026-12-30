import 'package:flutter/material.dart';

import '../../app_config.dart';
import '../../l10n/app_strings.dart';
import '../../models/club.dart';
import '../../models/corridor.dart';
import '../../models/drill.dart';
import '../../models/practice_session.dart';
import '../../models/shot_shape.dart';
import '../../services/practice_service.dart';
import '../../services/practice_stats.dart';
import '../../services/shot_logic.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common/buttons.dart';
import '../../widgets/common/card_container.dart';
import '../../widgets/club_strip.dart';
import '../../widgets/leave_buttons.dart';
import '../../widgets/shape_miss_row.dart';
import '../history/session_card.dart';
import '../history/session_detail.dart';
import 'shot_sheet.dart';

/// The running session, full screen. Scrolling content (target, club,
/// contact, shots) and a fixed bottom panel that always shows one thing:
/// the input for the next shot, or Finish when all shots are done. Extra
/// actions are in the ⋮ menu. Same layout as the workout screen of
/// gym_tracker.
class SessionView extends StatefulWidget {
  const SessionView({super.key, required this.config, required this.service});

  final AppConfig config;
  final PracticeService service;

  @override
  State<SessionView> createState() => _SessionViewState();
}

class _SessionViewState extends State<SessionView> {
  final TextEditingController _afstand = TextEditingController();
  final FocusNode _afstandFocus = FocusNode();
  String? _fout;

  PracticeService get service => widget.service;

  @override
  void dispose() {
    _afstand.dispose();
    _afstandFocus.dispose();
    super.dispose();
  }

  Future<void> _slag({bool hit = true, double? meters, ShapeMiss? miss}) async {
    final s = widget.config.strings;
    final uitkomst = await service.recordShot(
      hit: hit,
      miss: miss,
      measured: meters != null
            ? '$meters'
            : s.invoerNaarMeters(_afstand.text,
                green: AppStrings.uitslagOpGreen(service.active!.drill)),
    );
    if (!mounted) return;
    setState(() {
      switch (uitkomst) {
        case ShotOutcome.saved:
          _fout = null;
          _afstand.clear();
        case ShotOutcome.invalidMeasurement:
          _fout = null; // Save stays disabled until the distance is valid.
        case ShotOutcome.limitReached:
          _fout = s.limietBereikt;
        case ShotOutcome.noSession:
          _fout = null;
        case ShotOutcome.failed:
          _fout = s.opslaanMislukt;
      }
    });
    final drill = service.active?.drill;
    if (uitkomst == ShotOutcome.saved &&
        drill != null &&
        drill.isMeasured &&
        !LeaveButtons.appliesTo(drill)) {
      _afstandFocus.requestFocus();
    }
  }

  Future<void> _afronden() async {
    final nav = Navigator.of(context);
    final klaar = await service.finish();
    if (klaar == null) return;
    nav.push(
      MaterialPageRoute<void>(
        builder: (_) => SessionDetail(
          config: widget.config,
          service: service,
          sessieId: klaar.id,
          samenvatting: true,
        ),
      ),
    );
  }

  Future<void> _afbreken() async {
    if (await bevestigAfbreken(context, widget.config)) {
      await service.abort();
    }
  }

  @override
  Widget build(BuildContext context) {
    final sessie = service.active;
    if (sessie == null) return const SizedBox.shrink();
    final d = widget.config.isDonker;
    final s = widget.config.strings;
    final drill = sessie.drill;
    final aantal = sessie.shots.length;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              s.drillNaam(drill),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              sessie.limitReached
                  ? s.limietBereikt
                  : s.slagVan(aantal + 1, drill.maxShots),
              style: TextStyle(
                color: AppKleuren.tekstZacht(d),
                fontSize: AppMaten.fsBasis,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            onSelected: (v) {
              if (v == 'afronden') _afronden();
              if (v == 'afbreken') _afbreken();
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'afronden',
                child: ListTile(
                  leading: const Icon(Icons.flag_outlined),
                  title: Text(s.afronden),
                ),
              ),
              PopupMenuItem(
                value: 'afbreken',
                child: ListTile(
                  leading: Icon(Icons.close, color: AppKleuren.gevaar(d)),
                  title: Text(
                    s.afbreken,
                    style: TextStyle(color: AppKleuren.gevaar(d)),
                  ),
                ),
              ),
            ],
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(4),
          child: LinearProgressIndicator(
            value: aantal / drill.maxShots,
            minHeight: 4,
            color: AppKleuren.accent(d),
            backgroundColor: AppKleuren.kaart2(d),
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
              children: [
                _DoelKaart(
                    config: widget.config,
                    sessie: sessie,
                    club: service.club,
                    corridorDoel: Corridor.appliesTo(sessie.drill)
                        ? service.corridorTarget(service.club)
                        : null,
                    vorm: service.nextShape),
                const SizedBox(height: 12),
                ClubStrip(
                  bag: GolfClubs.ordered({...service.bag, service.club}),
                  gekozen: service.club,
                  donker: d,
                  meerLabel: s.meerClubs,
                  gemiddelden: ClubCarry.of(service.allSessions),
                  onKies: service.selectClub,
                ),
                const SizedBox(height: 12),
                Text(
                  s.contactLabel,
                  style: TextStyle(
                    color: AppKleuren.tekstZacht(d),
                    fontSize: AppMaten.fsBasis,
                  ),
                ),
                const SizedBox(height: 6),
                ContactKeuze(
                  config: widget.config,
                  waarde: service.contact,
                  onChanged: service.setContact,
                ),
                SectieKop(
                  donker: d,
                  tekst: s.slagenKop,
                  actie: aantal == 0
                      ? null
                      : Text(
                          sessieResultaat(s, sessie),
                          style: TextStyle(
                            color: AppKleuren.tekstZacht(d),
                            fontSize: AppMaten.fsKlein,
                          ),
                        ),
                ),
                if (aantal == 0)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      s.slagen0,
                      style: TextStyle(color: AppKleuren.tekstMos(d)),
                    ),
                  )
                else
                  SlagenLijst(
                    config: widget.config,
                    service: service,
                    sessie: sessie,
                  ),
              ],
            ),
          ),
          _OnderPaneel(
            config: widget.config,
            sessie: sessie,
            vorm: service.nextShape,
            busy: service.busy,
            afstand: _afstand,
            afstandFocus: _afstandFocus,
            fout: _fout,
            onSlag: _slag,
            onAfronden: _afronden,
          ),
        ],
      ),
    );
  }
}

/// The target, big. Measured drills also show the tolerance; Hit/Miss
/// drills show the rule instead of a meaningless margin.
class _DoelKaart extends StatelessWidget {
  const _DoelKaart(
      {required this.config,
      required this.sessie,
      required this.club,
      this.corridorDoel,
      this.vorm});

  final AppConfig config;
  final PracticeSession sessie;

  /// The chosen club: a corridor drill shows that club's corridor.
  final String club;

  /// The target in a corridor drill: the chosen club's carry.
  final double? corridorDoel;

  /// The called shape in a shape drill, shown instead of a distance.
  final ShotShape? vorm;

  @override
  Widget build(BuildContext context) {
    final d = config.isDonker;
    final s = config.strings;
    final drill = sessie.drill;
    final doel = corridorDoel ?? sessie.nextTarget ?? drill.minDistance;
    final String onder = vorm != null ? s.vormHint(vorm!) : switch (drill.measurement) {
      MeasurementType.carry => 'Carry ${s.marge(drill.tolerance)}',
      MeasurementType.proximity => s.binnen(drill.tolerance),
      _ when Corridor.appliesTo(drill) => s.corridorRegel(club),
      _ => s.regel(drill),
    };
    return CardContainer(
      donker: d,
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
      child: Column(
        children: [
          Text(
            (vorm != null ? s.vormKop : s.doel).toUpperCase(),
            style: TextStyle(
              color: AppKleuren.tekstMos(d),
              fontSize: AppMaten.fsKlein,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.1,
            ),
          ),
          Text(
            sessie.limitReached
                ? '✓'
                : vorm != null
                    ? s.vorm(vorm!).toUpperCase()
                    : s.meters(doel, green: AppStrings.doelOpGreen(sessie.drill)),
            key: const Key('doel'),
            style: TextStyle(
              color: AppKleuren.accent(d),
              fontSize: AppMaten.fsDoel,
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          Text(
            onder,
            textAlign: TextAlign.center,
            style: TextStyle(color: AppKleuren.tekstZacht(d)),
          ),
        ],
      ),
    );
  }
}

/// Shots, newest first. Tap = edit or delete.
class SlagenLijst extends StatelessWidget {
  const SlagenLijst({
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
    final slagen = sessie.shots.reversed.toList();
    return CardContainer(
      donker: d,
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < slagen.length; i++) ...[
            if (i > 0) Divider(height: 1, color: AppKleuren.kaartRand(d)),
            ListTile(
              dense: true,
              leading: Icon(
                slagen[i].success == true
                    ? Icons.check_circle
                    : Icons.radio_button_unchecked,
                color: slagen[i].success == true
                    ? AppKleuren.succes(d)
                    : AppKleuren.tekstMos(d),
              ),
              title: Text(
                s.slagUitslag(sessie.drill, slagen[i]),
                style: TextStyle(
                  color: AppKleuren.tekst(d),
                  fontSize: AppMaten.fsGroot,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              subtitle: Text(
                [
                  '#${sessie.shots.length - i}',
                  if (slagen[i].shape != null)
                    s.vorm(slagen[i].shape!)
                  else
                    '${s.doel} ${s.meters(slagen[i].targetMeters,
                        green: AppStrings.doelOpGreen(sessie.drill))}',
                  s.club(slagen[i].clubId),
                  if (slagen[i].contact != null) s.contact(slagen[i].contact!),
                ].join(' · '),
                style: TextStyle(color: AppKleuren.tekstMos(d)),
              ),
              trailing: Icon(
                Icons.edit_outlined,
                size: 18,
                color: AppKleuren.tekstMos(d),
              ),
              onTap: () => toonSlagSheet(
                context,
                config: config,
                service: service,
                sessie: sessie,
                slag: slagen[i],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _OnderPaneel extends StatelessWidget {
  const _OnderPaneel({
    required this.config,
    required this.sessie,
    this.vorm,
    required this.busy,
    required this.afstand,
    required this.afstandFocus,
    required this.fout,
    required this.onSlag,
    required this.onAfronden,
  });

  final AppConfig config;
  final PracticeSession sessie;
  final ShotShape? vorm;
  final bool busy;
  final TextEditingController afstand;
  final FocusNode afstandFocus;
  final String? fout;
  final Future<void> Function({bool hit, double? meters, ShapeMiss? miss})
      onSlag;
  final VoidCallback onAfronden;

  @override
  Widget build(BuildContext context) {
    final d = config.isDonker;
    final s = config.strings;
    final drill = sessie.drill;

    Widget hoofd;
    if (sessie.limitReached) {
      hoofd = PrimaryButton(
        donker: d,
        breed: true,
        tekst: s.afronden,
        icoon: Icons.flag,
        onPressed: busy ? null : onAfronden,
      );
    } else if (vorm != null) {
      // One tap per ball: Hit, or what went wrong (a plain Miss for straight).
      hoofd = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (vorm!.curves) ...[
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 4),
              child: Text(
                s.wasMisVraag,
                style: TextStyle(
                  color: AppKleuren.tekstZacht(d),
                  fontSize: AppMaten.fsKlein,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            ShapeMissRow(
              donker: d,
              strings: s,
              onKies: busy ? null : (m) => onSlag(hit: false, miss: m),
            ),
            const SizedBox(height: 10),
            PrimaryButton(
              key: const Key('vorm_raak'),
              donker: d,
              breed: true,
              tekst: s.raak,
              icoon: Icons.check,
              onPressed: busy ? null : () => onSlag(hit: true),
            ),
          ] else
            Row(
              children: [
                Expanded(
                  child: SecondaryButton(
                    donker: d,
                    breed: true,
                    tekst: s.mis,
                    icoon: Icons.close,
                    onPressed: busy ? null : () => onSlag(hit: false),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: PrimaryButton(
                    key: const Key('vorm_raak'),
                    donker: d,
                    breed: true,
                    tekst: s.raak,
                    icoon: Icons.check,
                    onPressed: busy ? null : () => onSlag(hit: true),
                  ),
                ),
              ],
            ),
        ],
      );
    } else if (LeaveButtons.appliesTo(drill)) {
      hoofd = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 4),
            child: Text(
              s.restVraag,
              style: TextStyle(
                color: AppKleuren.tekstZacht(d),
                fontSize: AppMaten.fsKlein,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          LeaveButtonsGrid(
            donker: d,
            strings: s,
            onKies: busy ? null : (v) => onSlag(meters: v),
          ),
        ],
      );
    } else if (drill.isMeasured) {
      // Save is only active with a valid distance, so no error text is needed.
      hoofd = ValueListenableBuilder<TextEditingValue>(
        valueListenable: afstand,
        builder: (context, waarde, _) {
          final geldig = ShotScoring.parseMeters(waarde.text) != null;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextField(
                  key: const Key('afstand'),
                  controller: afstand,
                  focusNode: afstandFocus,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  textInputAction: TextInputAction.done,
                  style: const TextStyle(
                    fontSize: AppMaten.fsHero,
                    fontWeight: FontWeight.w700,
                  ),
                  decoration: InputDecoration(
                    labelText: drill.measurement == MeasurementType.proximity
                        ? s.restVraag
                        : s.carryVraag,
                    suffixText: s.eenheid(green: AppStrings.uitslagOpGreen(drill)),
                  ),
                  onSubmitted: (_) => geldig ? onSlag() : null,
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                height: 56,
                child: PrimaryButton(
                  donker: d,
                  tekst: s.opslaan,
                  icoon: Icons.check,
                  onPressed: busy || !geldig ? null : () => onSlag(),
                ),
              ),
            ],
          );
        },
      );
    } else {
      hoofd = Row(
        children: [
          Expanded(
            child: SecondaryButton(
              donker: d,
              breed: true,
              tekst: s.mis,
              icoon: Icons.close,
              onPressed: busy ? null : () => onSlag(hit: false),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: PrimaryButton(
              donker: d,
              breed: true,
              tekst: drill.measurement == MeasurementType.make
                  ? s.erin
                  : s.raak,
              icoon: Icons.check,
              onPressed: busy ? null : () => onSlag(hit: true),
            ),
          ),
        ],
      );
    }

    return Material(
      color: AppKleuren.achtergrond2(d),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (fout != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    fout!,
                    style: TextStyle(
                      color: AppKleuren.gevaar(d),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              hoofd,
            ],
          ),
        ),
      ),
    );
  }
}
