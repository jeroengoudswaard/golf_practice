import 'package:flutter/material.dart';

import '../../app_config.dart';
import '../../app_versie.dart';
import '../../l10n/app_strings.dart';
import '../../services/practice_service.dart';
import '../../services/storage_choice.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common/tab_app_bar.dart';
import '../../widgets/common/card_container.dart';
import '../../widgets/common/dialogs.dart';
import '../../models/drill_levels.dart';
import 'backup_screen.dart';
import 'bag_screen.dart';

/// Tab 4: bag, display, storage and sync, about. One place for settings.
class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key, required this.config, required this.service});

  final AppConfig config;
  final PracticeService service;

  Future<void> _kiesOpslag(BuildContext context, StorageChoice keuze) async {
    final s = config.strings;
    final ok = await service.chooseStorage(keuze);
    if (!ok && context.mounted) {
      final fout = service.lastStorageError;
      toonMelding(
          context,
          !service.cloudAvailable
              ? s.cloudNietBeschikbaar
              : fout == null
                  ? s.opslagNietGewijzigd
                  : '${s.opslagNietGewijzigd}: $fout');
    }
  }

  Future<void> _sync(BuildContext context) async {
    final s = config.strings;
    final uitkomst = await service.syncNow();
    if (!context.mounted) return;
    toonMelding(
        context,
        switch (uitkomst) {
          SyncOutcome.done => s.syncKlaar,
          SyncOutcome.alreadyRunning => s.syncBezig,
          SyncOutcome.failed || SyncOutcome.notCloud => s.syncMislukt,
        });
  }

  /// Opens the handicap dialog. Returns true when a handicap was saved.
  Future<bool> _handicap(BuildContext context) async {
    final s = config.strings;
    final d = config.isDonker;
    final veld = TextEditingController(
        text: service.manualHandicap == null ? '' : s.hcp(service.manualHandicap!));
    final uitkomst = await showDialog<(bool, double?)>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppKleuren.kaart(d),
        title: Text(s.handicapVraag),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(s.handicapDialoogUitleg,
                style: TextStyle(color: AppKleuren.tekstZacht(d))),
            const SizedBox(height: 12),
            TextField(
              key: const Key('handicap_veld'),
              controller: veld,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                  decimal: true, signed: true),
              decoration: InputDecoration(
                  labelText: s.handicapLabel, hintText: s.handicapHint),
            ),
          ],
        ),
        actions: [
          if (service.manualHandicap != null)
            TextButton(
                onPressed: () => Navigator.pop(ctx, (true, null)),
                child: Text(s.wissen)),
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: Text(s.annuleren)),
          // Save is only active with a valid handicap: no error text needed.
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: veld,
            builder: (_, v, _) {
              final h = DrillLevels.parseHandicap(v.text);
              return FilledButton(
                key: const Key('handicap_opslaan'),
                onPressed: h == null ? null : () => Navigator.pop(ctx, (true, h)),
                child: Text(s.opslaan),
              );
            },
          ),
        ],
      ),
    );
    if (uitkomst == null) return false;
    // Clearing also turns "Choose my own handicap" off.
    await service.setHandicap(uitkomst.$2);
    return uitkomst.$2 != null;
  }

  Future<void> _zetHandicapZelf(BuildContext context, bool aan) async {
    if (aan && service.manualHandicap == null) {
      // Without a typed handicap, ask for one first; cancel keeps it off.
      if (!await _handicap(context)) return;
    }
    await service.setHandicapZelf(aan);
  }

  Widget _rij(
    bool d, {
    required IconData icoon,
    required String titel,
    String? uitleg,
    Widget? rechts,
    VoidCallback? onTap,
  }) =>
      ListTile(
        leading: Icon(icoon, color: AppKleuren.accent(d)),
        title: Text(titel,
            style: TextStyle(
                color: AppKleuren.tekst(d), fontWeight: FontWeight.w600)),
        subtitle: uitleg == null
            ? null
            : Text(uitleg, style: TextStyle(color: AppKleuren.tekstZacht(d))),
        trailing: rechts,
        onTap: onTap,
      );

  @override
  Widget build(BuildContext context) {
    final d = config.isDonker;
    final s = config.strings;
    final cloud = service.storage == StorageChoice.google;

    Widget kaart(List<Widget> rijen) => CardContainer(
          donker: d,
          padding: EdgeInsets.zero,
          child: Column(children: [
            for (var i = 0; i < rijen.length; i++) ...[
              if (i > 0) Divider(height: 1, color: AppKleuren.kaartRand(d)),
              rijen[i],
            ],
          ]),
        );

    return Scaffold(
      appBar: tabAppBar(s.tabMeer),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          kaart([
            _rij(d,
                icoon: Icons.golf_course,
                titel: s.mijnTas,
                uitleg: '${service.bag.length} clubs',
                rechts: Icon(Icons.chevron_right, color: AppKleuren.tekstMos(d)),
                onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                          builder: (_) =>
                              BagScreen(config: config, service: service)),
                    )),
            () {
              // With the switch off, a handicap from strokes_gained is shown
              // but not editable; the typed handicap stays saved.
              final bewerkbaar =
                  service.handicapZelf || !service.hasStrokesGainedHandicap;
              return _rij(d,
                  icoon: Icons.emoji_events_outlined,
                  titel: s.handicapLabel,
                  uitleg: s.handicapUitleg(
                      service.handicap, service.handicapSource),
                  rechts: bewerkbaar
                      ? Icon(Icons.chevron_right, color: AppKleuren.tekstMos(d))
                      : null,
                  onTap: bewerkbaar ? () => _handicap(context) : null);
            }(),
            SwitchListTile(
              key: const Key('handicap_zelf'),
              secondary: Icon(Icons.edit_outlined, color: AppKleuren.accent(d)),
              title: Text(s.handicapZelfLabel,
                  style: TextStyle(
                      color: AppKleuren.tekst(d), fontWeight: FontWeight.w600)),
              subtitle: Text(s.handicapZelfUitleg,
                  style: TextStyle(color: AppKleuren.tekstZacht(d))),
              value: service.handicapZelf,
              onChanged: (v) => _zetHandicapZelf(context, v),
            ),
          ]),
          SectieKop(donker: d, tekst: s.weergave),
          CardContainer(
            donker: d,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(s.thema, style: TextStyle(color: AppKleuren.tekstZacht(d))),
                const SizedBox(height: 6),
                SegmentedButton<AppModus>(
                  segments: [
                    ButtonSegment(value: AppModus.licht, label: Text(s.licht)),
                    ButtonSegment(value: AppModus.donker, label: Text(s.donker)),
                    ButtonSegment(value: AppModus.systeem, label: Text(s.systeem)),
                  ],
                  selected: {config.modus},
                  showSelectedIcon: false,
                  onSelectionChanged: (v) => config.setModus(v.first),
                ),
                const SizedBox(height: 14),
                Text(s.taalLabel, style: TextStyle(color: AppKleuren.tekstZacht(d))),
                const SizedBox(height: 6),
                SegmentedButton<AppTaal>(
                  segments: const [
                    ButtonSegment(value: AppTaal.nederlands, label: Text('Nederlands')),
                    ButtonSegment(value: AppTaal.engels, label: Text('English')),
                  ],
                  selected: {config.taal},
                  showSelectedIcon: false,
                  onSelectionChanged: (v) => config.setTaal(v.first),
                ),
                const SizedBox(height: 14),
                Text(s.eenhedenLabel,
                    style: TextStyle(color: AppKleuren.tekstZacht(d))),
                const SizedBox(height: 6),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('Meters')),
                    ButtonSegment(value: true, label: Text('Yards/ft')),
                  ],
                  selected: {config.yards},
                  showSelectedIcon: false,
                  onSelectionChanged: (v) => config.setYards(v.first),
                ),
              ],
            ),
          ),
          SectieKop(donker: d, tekst: s.opslagKop),
          kaart([
            _rij(d,
                icoon: Icons.phone_android,
                titel: s.lokaal,
                uitleg: s.lokaalUitleg,
                rechts: cloud
                    ? null
                    : Icon(Icons.check_circle, color: AppKleuren.accent(d)),
                onTap: service.busy
                    ? null
                    : () => _kiesOpslag(context, StorageChoice.local)),
            _rij(d,
                icoon: Icons.cloud_outlined,
                titel: s.googleCloud,
                uitleg: service.cloudAvailable
                    ? s.googleUitleg
                    : s.cloudNietBeschikbaar,
                rechts: cloud
                    ? Icon(Icons.check_circle, color: AppKleuren.accent(d))
                    : null,
                onTap: service.busy || !service.cloudAvailable
                    ? null
                    : () => _kiesOpslag(context, StorageChoice.google)),
            if (cloud)
              _rij(d,
                  icoon: Icons.sync,
                  titel: s.nuSynchroniseren,
                  uitleg: s.laatsteSync(service.lastSync),
                  onTap: service.busy ? null : () => _sync(context)),
            _rij(d,
                icoon: Icons.save_alt,
                titel: s.backupKop,
                uitleg: s.backupMakenUitleg,
                rechts: Icon(Icons.chevron_right, color: AppKleuren.tekstMos(d)),
                onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                          builder: (_) =>
                              BackupScreen(config: config, service: service)),
                    )),
          ]),
          SectieKop(donker: d, tekst: s.over),
          kaart([
            _rij(d,
                icoon: Icons.info_outline,
                titel: s.appNaam,
                uitleg: s.versie(kAppVersie)),
          ]),
        ],
      ),
    );
  }
}
