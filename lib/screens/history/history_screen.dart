import 'package:flutter/material.dart';

import '../../app_config.dart';
import '../../services/practice_service.dart';
import '../../widgets/common/card_container.dart';
import 'session_card.dart';

/// All finished sessions, newest first, grouped by month.
class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key, required this.config, required this.service});

  final AppConfig config;
  final PracticeService service;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([config, service]),
      builder: (context, _) {
        final d = config.isDonker;
        final s = config.strings;
        final sessies = service.finished;
        final kinderen = <Widget>[];
        String? maand;
        for (final sessie in sessies) {
          final dezeMaand = s.maand(sessie.startedAt);
          if (dezeMaand != maand) {
            maand = dezeMaand;
            kinderen.add(SectieKop(donker: d, tekst: dezeMaand));
          }
          kinderen.add(Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SessionCard(config: config, service: service, sessie: sessie),
          ));
        }
        return Scaffold(
          appBar: AppBar(title: Text(s.geschiedenis)),
          body: sessies.isEmpty
              ? LegeStaat(
                  donker: d,
                  icoon: Icons.history,
                  titel: s.geenSessies,
                  uitleg: s.geenSessiesUitleg,
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  children: kinderen,
                ),
        );
      },
    );
  }
}
