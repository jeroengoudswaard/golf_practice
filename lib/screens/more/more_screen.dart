import 'package:flutter/material.dart';

import '../../app_config.dart';
import '../../app_versie.dart';
import '../../l10n/app_strings.dart';
import '../../services/practice_service.dart';
import '../../services/storage_choice.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common/card_container.dart';
import '../../widgets/common/dialogs.dart';
import '../history/history_screen.dart';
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
      toonMelding(context,
          service.cloudAvailable ? s.opslagNietGewijzigd : s.cloudNietBeschikbaar);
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
      appBar: AppBar(title: Text(s.tabMeer)),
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
            _rij(d,
                icoon: Icons.history,
                titel: s.geschiedenis,
                rechts: Icon(Icons.chevron_right, color: AppKleuren.tekstMos(d)),
                onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                          builder: (_) =>
                              HistoryScreen(config: config, service: service)),
                    )),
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
