import 'package:flutter/material.dart';

import '../../app_config.dart';
import '../../l10n/app_strings.dart';
import '../../services/backup.dart';
import '../../services/backup_file.dart';
import '../../services/practice_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common/card_container.dart';
import '../../widgets/common/dialogs.dart';

/// More → Backup: make a backup file, or restore one (merge or replace).
/// Same flow as strokes_gained.
class BackupScreen extends StatelessWidget {
  const BackupScreen({
    super.key,
    required this.config,
    required this.service,
    this.kiesBestand = BackupFile.pick,
    this.bewaarBestand = BackupFile.save,
  });

  final AppConfig config;
  final PracticeService service;

  /// Replaceable in tests.
  final Future<String?> Function() kiesBestand;
  final Future<SaveResult> Function(String json) bewaarBestand;

  Future<void> _maken(BuildContext context) async {
    final s = config.strings;
    String json;
    try {
      json = await service.buildBackup(
          modus: config.modus.name, taal: config.taal.name, yards: config.yards);
    } catch (_) {
      if (context.mounted) toonMelding(context, s.backupMislukt);
      return;
    }
    final uitkomst = await bewaarBestand(json);
    if (!context.mounted) return;
    switch (uitkomst) {
      case SaveResult.savedToFolder:
        toonMelding(context,
            s.backupOpgeslagenIn('${BackupFile.lastFolder}/${Backup.fileName}'));
      case SaveResult.failed:
        toonMelding(context, s.backupMislukt);
      case SaveResult.shared:
        break;
    }
  }

  Future<void> _terugzetten(BuildContext context) async {
    final s = config.strings;
    String? tekst;
    try {
      tekst = await kiesBestand();
    } catch (_) {
      if (context.mounted) toonMelding(context, s.bestandLezenMislukt);
      return;
    }
    if (tekst == null || tekst.trim().isEmpty || !context.mounted) return;

    // First read and check everything; nothing is changed yet.
    BackupData data;
    try {
      data = Backup.parse(tekst);
    } on FormatException {
      toonMelding(context, s.ongeldigBestand);
      return;
    }
    final vervangen = await _vraagModus(context, data);
    if (vervangen == null || !context.mounted) return;
    try {
      await service.restoreBackup(data, replace: vervangen);
      // Display settings follow the file only on replace.
      final st = data.settings;
      if (vervangen) {
        for (final m in AppModus.values) {
          if (m.name == st.modus) await config.setModus(m);
        }
        for (final t in AppTaal.values) {
          if (t.name == st.taal) await config.setTaal(t);
        }
        if (st.yards != null) await config.setYards(st.yards!);
      }
      if (context.mounted) toonMelding(context, config.strings.backupTeruggezet);
    } catch (_) {
      if (context.mounted) toonMelding(context, s.terugzettenMislukt);
    }
  }

  /// true = replace, false = merge, null = cancel.
  Future<bool?> _vraagModus(BuildContext context, BackupData data) {
    final s = config.strings;
    final d = config.isDonker;
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppKleuren.kaart(d),
        title: Text(s.backupTerugzetten),
        content: Text(
          s.terugzettenUitleg(data.sessions.where((x) => !x.deleted).length,
              data.skipped, service.sessions.length),
          style: TextStyle(color: AppKleuren.tekstZacht(d)),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: Text(s.annuleren)),
          TextButton(
            key: const Key('backup_vervangen'),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(s.vervangen,
                style: TextStyle(color: AppKleuren.gevaar(d))),
          ),
          FilledButton(
            key: const Key('backup_samenvoegen'),
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(s.samenvoegen),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([config, service]),
      builder: (context, _) {
        final d = config.isDonker;
        final s = config.strings;
        Widget rij(
                {required Key key,
                required IconData icoon,
                required String titel,
                required String uitleg,
                required VoidCallback? onTap}) =>
            ListTile(
              key: key,
              leading: Icon(icoon, color: AppKleuren.accent(d)),
              title: Text(titel,
                  style: TextStyle(
                      color: AppKleuren.tekst(d), fontWeight: FontWeight.w600)),
              subtitle: Text(uitleg,
                  style: TextStyle(color: AppKleuren.tekstZacht(d))),
              trailing:
                  Icon(Icons.chevron_right, color: AppKleuren.tekstMos(d)),
              onTap: onTap,
            );
        return Scaffold(
          appBar: AppBar(title: Text(s.backupKop)),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              CardContainer(
                donker: d,
                padding: EdgeInsets.zero,
                child: Column(children: [
                  rij(
                    key: const Key('backup_maken'),
                    icoon: Icons.file_upload_outlined,
                    titel: s.backupMaken,
                    uitleg: s.backupMakenUitleg,
                    onTap: service.busy ? null : () => _maken(context),
                  ),
                  Divider(height: 1, color: AppKleuren.kaartRand(d)),
                  rij(
                    key: const Key('backup_terugzetten'),
                    icoon: Icons.file_download_outlined,
                    titel: s.backupTerugzetten,
                    uitleg: s.backupTerugzettenUitleg,
                    onTap: service.busy ? null : () => _terugzetten(context),
                  ),
                ]),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppKleuren.kaart2(d),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppKleuren.kaartRand(d)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.warning_amber_rounded,
                        size: 16, color: AppKleuren.gevaar(d)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(s.backupWaarschuwing,
                          style: TextStyle(
                              color: AppKleuren.tekstMos(d),
                              fontSize: AppMaten.fsKlein)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
