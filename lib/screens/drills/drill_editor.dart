import 'package:flutter/material.dart';

import '../../app_config.dart';
import '../../models/drill.dart';
import '../../services/practice_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common/buttons.dart';

/// Create or change an own drill. One Save, at the bottom.
class DrillEditor extends StatefulWidget {
  const DrillEditor({
    super.key,
    required this.config,
    required this.service,
    this.drill,
  });

  final AppConfig config;
  final PracticeService service;

  /// Null = new drill.
  final Drill? drill;

  @override
  State<DrillEditor> createState() => _DrillEditorState();
}

class _DrillEditorState extends State<DrillEditor> {
  late final Drill _basis =
      widget.drill ?? widget.service.newCustomDrill(name: '-');
  late final TextEditingController _naam =
      TextEditingController(text: widget.drill?.name ?? '');
  late final TextEditingController _van =
      TextEditingController(text: _getal(_basis.minDistance, _doelGreen));
  late final TextEditingController _tot =
      TextEditingController(text: _getal(_basis.maxDistance, _doelGreen));
  late final TextEditingController _marge =
      TextEditingController(text: _getal(_basis.tolerance, _margeGreen));
  late final TextEditingController _slagen =
      TextEditingController(text: '${_basis.maxShots}');
  late PracticeArea _gebied = _basis.area;
  late MeasurementType _meten = _basis.measurement;
  late TargetMode _modus = _basis.mode;
  String? _fout;

  String _getal(double v, bool green) =>
      widget.config.strings.afstandGetal(v, green: green);

  // Units follow the choices in the form: feet on the green in yards mode.
  bool get _doelGreen => _gebied == PracticeArea.putting;
  bool get _margeGreen =>
      _meten == MeasurementType.proximity || _meten == MeasurementType.make;

  double? _lees(TextEditingController c) =>
      double.tryParse(c.text.trim().replaceAll(',', '.'));

  @override
  void dispose() {
    for (final c in [_naam, _van, _tot, _marge, _slagen]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _opslaan() async {
    final s = widget.config.strings;
    final naam = _naam.text.trim();
    if (naam.isEmpty) {
      setState(() => _fout = s.naamVerplicht);
      return;
    }
    final van = _lees(_van), tot = _lees(_tot), marge = _lees(_marge);
    final slagen = int.tryParse(_slagen.text.trim());
    final Drill drill;
    try {
      if (van == null || tot == null || marge == null || slagen == null) {
        throw ArgumentError('missing');
      }
      drill = _basis.copyWith(
        name: naam,
        area: _gebied,
        measurement: _meten,
        mode: van == tot ? TargetMode.fixed : _modus,
        minDistance: s.naarMeters(van, green: _doelGreen),
        maxDistance: s.naarMeters(tot, green: _doelGreen),
        tolerance: s.naarMeters(marge, green: _margeGreen),
        maxShots: slagen,
      )..validate();
    } catch (_) {
      setState(() => _fout = s.ongeldigeDrill);
      return;
    }
    try {
      await widget.service.saveCustomDrill(drill);
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) setState(() => _fout = s.opslaanMislukt);
    }
  }

  Widget _getalVeld(TextEditingController c, String label) => Expanded(
        child: TextField(
          controller: c,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: label),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final d = widget.config.isDonker;
    final s = widget.config.strings;
    return Scaffold(
      appBar: AppBar(
          title: Text(widget.drill == null ? s.nieuweDrill : s.drillBewerken)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          TextField(
            controller: _naam,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(labelText: s.naam),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<PracticeArea>(
            initialValue: _gebied,
            decoration: InputDecoration(labelText: s.gebiedLabel),
            items: [
              for (final a in PracticeArea.values)
                DropdownMenuItem(value: a, child: Text(s.gebied(a))),
            ],
            onChanged: (v) => setState(() => _gebied = v ?? _gebied),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<MeasurementType>(
            initialValue: _meten,
            decoration: InputDecoration(labelText: s.meetwijzeLabel),
            items: [
              for (final m in MeasurementType.values)
                DropdownMenuItem(value: m, child: Text(s.meetwijze(m))),
            ],
            onChanged: (v) => setState(() => _meten = v ?? _meten),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<TargetMode>(
            initialValue: _modus,
            decoration: InputDecoration(labelText: s.doelLabel),
            items: [
              for (final m in TargetMode.values)
                DropdownMenuItem(value: m, child: Text(s.doelModus(m))),
            ],
            onChanged: (v) => setState(() => _modus = v ?? _modus),
          ),
          const SizedBox(height: 12),
          Row(children: [
            _getalVeld(_van, s.vanAf(green: _doelGreen)),
            const SizedBox(width: 12),
            _getalVeld(_tot, s.totAan(green: _doelGreen)),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            _getalVeld(_marge, s.margeLabel(green: _margeGreen)),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _slagen,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: s.aantalSlagen),
              ),
            ),
          ]),
          if (_fout != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(_fout!,
                  style: TextStyle(
                      color: AppKleuren.gevaar(d), fontWeight: FontWeight.w600)),
            ),
          const SizedBox(height: 24),
          PrimaryButton(
            donker: d,
            breed: true,
            tekst: s.opslaan,
            icoon: Icons.check,
            onPressed: _opslaan,
          ),
        ],
      ),
    );
  }
}
