import 'package:flutter/material.dart';

import '../../app_config.dart';
import '../../l10n/app_strings.dart';
import '../../models/club.dart';
import '../../models/drill.dart';
import '../../models/practice_session.dart';
import '../../models/practice_shot.dart';
import '../../models/shot_shape.dart';
import '../../services/practice_service.dart';
import '../../services/practice_stats.dart';
import '../../services/shot_logic.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common/buttons.dart';
import '../../widgets/common/dialogs.dart';
import '../../widgets/common/tikbaar.dart';
import '../../widgets/club_strip.dart';
import '../../widgets/leave_buttons.dart';
import '../../widgets/shape_miss_row.dart';

/// Edit or delete one shot (also in a finished session). Deleting offers
/// undo in a SnackBar.
Future<void> toonSlagSheet(
  BuildContext context, {
  required AppConfig config,
  required PracticeService service,
  required PracticeSession sessie,
  required PracticeShot slag,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final s = config.strings;
  final verwijderd = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => _SlagSheet(
      config: config,
      service: service,
      sessie: sessie,
      slag: slag,
    ),
  );
  if (verwijderd == true) {
    final weg = await service.removeShot(sessie.id, slag.id);
    if (weg == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(s.slagVerwijderd),
          // With an action a SnackBar stays until dismissed; close it after 5 s.
          persist: false,
          duration: const Duration(seconds: 5),
          action: SnackBarAction(
            label: s.ongedaanMaken,
            onPressed: () => service.restoreShot(sessie.id, weg),
          ),
        ),
      );
  }
}

class _SlagSheet extends StatefulWidget {
  const _SlagSheet({
    required this.config,
    required this.service,
    required this.sessie,
    required this.slag,
  });

  final AppConfig config;
  final PracticeService service;
  final PracticeSession sessie;
  final PracticeShot slag;

  @override
  State<_SlagSheet> createState() => _SlagSheetState();
}

class _SlagSheetState extends State<_SlagSheet> {
  late final TextEditingController _afstand = TextEditingController(
    text: widget.slag.measuredMeters == null
        ? ''
        : LeaveButtons.appliesTo(widget.sessie.drill)
            // Buttons work in meters; the text field in the display unit.
            ? '${widget.slag.measuredMeters!}'
            : widget.config.strings.afstandGetal(widget.slag.measuredMeters!),
  );
  late bool _raak = widget.slag.success ?? true;
  late Contact? _contact = widget.slag.contact;
  late ShapeMiss? _vormMis = widget.slag.shapeMiss;
  late String _club = widget.slag.clubId;
  String? _fout;

  @override
  void dispose() {
    _afstand.dispose();
    super.dispose();
  }

  /// Save is only possible with a valid distance, so no error text is needed.
  bool get _geldig =>
      !widget.sessie.drill.isMeasured ||
      ShotScoring.parseMeters(_afstand.text) != null;

  Future<void> _opslaan() async {
    final drill = widget.sessie.drill;
    final uitkomst = await widget.service.editShot(
      widget.sessie.id,
      widget.slag.id,
      measured: !drill.isMeasured
          ? null
          : LeaveButtons.appliesTo(drill)
              ? _afstand.text
              : widget.config.strings.invoerNaarMeters(_afstand.text),
      hit: drill.isMeasured ? null : _raak,
      miss: _raak ? null : _vormMis,
      contact: _contact,
      clearContact: _contact == null,
      clubId: _club,
    );
    if (!mounted) return;
    switch (uitkomst) {
      case ShotOutcome.saved:
        Navigator.pop(context, false);
      case ShotOutcome.invalidMeasurement:
        break; // Save stays disabled until the distance is valid.
      default:
        setState(() => _fout = widget.config.strings.opslaanMislukt);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.config.isDonker;
    final s = widget.config.strings;
    final drill = widget.sessie.drill;
    final clubs = GolfClubs.ordered({...widget.service.bag, _club});
    final nr = widget.sessie.shots.indexOf(widget.slag) + 1;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${s.slagWijzigen} $nr',
              style: TextStyle(
                color: AppKleuren.tekst(d),
                fontSize: AppMaten.fsTitel,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              widget.slag.shape != null
                  ? s.vorm(widget.slag.shape!)
                  : '${s.doel}: ${s.meters(widget.slag.targetMeters,
                      green: AppStrings.doelOpGreen(drill))}',
              style: TextStyle(color: AppKleuren.tekstZacht(d)),
            ),
            const SizedBox(height: 16),
            if (LeaveButtons.appliesTo(drill)) ...[
              Text(
                s.restVraag,
                style: TextStyle(
                  color: AppKleuren.tekstZacht(d),
                  fontSize: AppMaten.fsKlein,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              LeaveButtonsGrid(
                donker: d,
                strings: s,
                gekozen: ShotScoring.parseMeters(_afstand.text),
                onKies: (v) => setState(() => _afstand.text = '$v'),
              ),
            ] else if (drill.isMeasured)
              TextField(
                controller: _afstand,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: drill.measurement == MeasurementType.proximity
                      ? s.restVraag
                      : s.carryVraag,
                  errorText: _fout,
                ),
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _geldig ? _opslaan() : null,
              )
            else ...[
              SegmentedButton<bool>(
                segments: [
                  ButtonSegment(
                    value: true,
                    label: Text(
                      drill.measurement == MeasurementType.make
                          ? s.erin
                          : s.raak,
                    ),
                  ),
                  ButtonSegment(value: false, label: Text(s.mis)),
                ],
                selected: {_raak},
                onSelectionChanged: (v) => setState(() => _raak = v.first),
              ),
              if (!_raak && (widget.slag.shape?.curves ?? false)) ...[
                const SizedBox(height: 10),
                ShapeMissRow(
                  donker: d,
                  strings: s,
                  gekozen: _vormMis,
                  onKies: (m) => setState(
                      () => _vormMis = _vormMis == m ? null : m),
                ),
              ],
              if (_fout != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    _fout!,
                    style: TextStyle(color: AppKleuren.gevaar(d)),
                  ),
                ),
            ],
            const SizedBox(height: 16),
            Text(
              s.clubLabel,
              style: TextStyle(
                color: AppKleuren.tekstZacht(d),
                fontSize: AppMaten.fsKlein,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            ClubStrip(
              bag: clubs,
              gekozen: _club,
              donker: d,
              meerLabel: s.meerClubs,
              gemiddelden: ClubCarry.of(widget.service.allSessions),
              onKies: (c) => setState(() => _club = c),
            ),
            const SizedBox(height: 16),
            Text(
              s.contactLabel,
              style: TextStyle(color: AppKleuren.tekstZacht(d)),
            ),
            const SizedBox(height: 6),
            ContactKeuze(
              config: widget.config,
              waarde: _contact,
              onChanged: (c) => setState(() => _contact = c),
            ),
            const SizedBox(height: 20),
            PrimaryButton(
              donker: d,
              breed: true,
              tekst: s.opslaan,
              icoon: Icons.check,
              onPressed: _geldig ? _opslaan : null,
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: AppKleuren.gevaar(d),
              ),
              onPressed: () => Navigator.pop(context, true),
              icon: const Icon(Icons.delete_outline),
              label: Text(s.verwijderen),
            ),
          ],
        ),
      ),
    );
  }
}

/// Optional contact tag: tap again to clear.
class ContactKeuze extends StatelessWidget {
  const ContactKeuze({
    super.key,
    required this.config,
    required this.waarde,
    required this.onChanged,
  });

  final AppConfig config;
  final Contact? waarde;
  final ValueChanged<Contact?> onChanged;

  @override
  Widget build(BuildContext context) {
    final s = config.strings;
    final d = config.isDonker;
    // One row of equal buttons, in the same style as the club strip.
    return Row(
      children: [
        for (final c in Contact.values)
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(right: c == Contact.values.last ? 0 : 6),
              child: Tikbaar(
                key: Key('contact_${c.name}'),
                label: s.contact(c),
                onTap: () => onChanged(waarde == c ? null : c),
                minSize: const Size(0, 40),
                child: Container(
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: waarde == c
                        ? AppKleuren.accent(d).withValues(alpha: 0.18)
                        : AppKleuren.kaart2(d),
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(
                        color: waarde == c
                            ? AppKleuren.accent(d)
                            : AppKleuren.kaartRand(d)),
                  ),
                  child: Text(s.contact(c),
                      maxLines: 1,
                      overflow: TextOverflow.fade,
                      softWrap: false,
                      style: TextStyle(
                          color: waarde == c
                              ? AppKleuren.accent(d)
                              : AppKleuren.tekst(d),
                          fontSize: AppMaten.fsBasis,
                          fontWeight: FontWeight.w600)),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Used by the ⋮ menu of the session screen.
Future<bool> bevestigAfbreken(BuildContext context, AppConfig config) =>
    bevestig(
      context,
      s: config.strings,
      donker: config.isDonker,
      titel: config.strings.afbrekenVraag,
      tekst: config.strings.afbrekenUitleg,
      jaTekst: config.strings.afbreken,
      gevaarlijk: true,
    );
