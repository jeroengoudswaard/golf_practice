import 'package:flutter/material.dart';

import '../../app_config.dart';
import '../../models/club.dart';
import '../../services/practice_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common/card_container.dart';

/// My bag: tap a club to add or remove it. Saved straight away (no Save
/// button), in the same format as strokes_gained.
class BagScreen extends StatefulWidget {
  const BagScreen({super.key, required this.config, required this.service});

  final AppConfig config;
  final PracticeService service;

  @override
  State<BagScreen> createState() => _BagScreenState();
}

class _BagScreenState extends State<BagScreen> {
  String _melding = '';

  Future<void> _wissel(String id, bool aan) async {
    final s = widget.config.strings;
    final bag = widget.service.bag;
    final next = aan ? [...bag, id] : bag.where((c) => c != id).toList();
    if (next.isEmpty) {
      setState(() => _melding = s.minstensEenClub);
      return;
    }
    try {
      await widget.service.saveBag(next);
      if (mounted) setState(() => _melding = '');
    } catch (_) {
      if (mounted) setState(() => _melding = s.opslaanMislukt);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([widget.config, widget.service]),
      builder: (context, _) {
        final d = widget.config.isDonker;
        final s = widget.config.strings;
        final bag = widget.service.bag;
        return Scaffold(
          appBar: AppBar(title: Text(s.mijnTas)),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            children: [
              Text(s.tasUitleg(bag.length),
                  style: TextStyle(color: AppKleuren.tekstZacht(d))),
              if (_melding.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(_melding,
                      style: TextStyle(
                          color: AppKleuren.gevaar(d),
                          fontWeight: FontWeight.w700)),
                ),
              for (final groep in GolfClubs.groups.entries) ...[
                SectieKop(donker: d, tekst: s.clubGroep(groep.key)),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final id in groep.value)
                      FilterChip(
                        label: Text(s.club(id)),
                        selected: bag.contains(id),
                        onSelected: (v) => _wissel(id, v),
                      ),
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
