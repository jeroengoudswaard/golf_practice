import 'package:flutter/material.dart';

import '../../app_config.dart';
import '../../models/club.dart';
import '../../services/practice_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common/tikbaar.dart';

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
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              Text(
                s.tasTeller(bag.length),
                style: TextStyle(
                  color: bag.length > 14
                      ? AppKleuren.gevaar(d)
                      : AppKleuren.tekstMos(d),
                  fontSize: AppMaten.fsKlein,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                s.tasUitleg(bag.length),
                style: TextStyle(
                  color: AppKleuren.tekstZacht(d),
                  fontSize: AppMaten.fsKlein,
                ),
              ),
              if (_melding.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    _melding,
                    style: TextStyle(
                      color: AppKleuren.gevaar(d),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              const SizedBox(height: 14),
              // Same chips as the bag in strokes_gained: one list, long to short.
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final c in GolfClubs.catalog)
                    IntrinsicWidth(
                      child: Tikbaar(
                        key: Key('tas_$c'),
                        label: s.club(c),
                        onTap: () => _wissel(c, !bag.contains(c)),
                        minSize: const Size(0, 32),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            color: bag.contains(c)
                                ? AppKleuren.accent(d).withValues(alpha: 0.18)
                                : AppKleuren.kaart2(d),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: bag.contains(c)
                                  ? AppKleuren.accent(d)
                                  : AppKleuren.kaartRand(d),
                            ),
                          ),
                          child: Text(
                            c == s.club(c) ? c : '$c · ${s.club(c)}',
                            style: TextStyle(
                              color: AppKleuren.tekst(d),
                              fontSize: AppMaten.fsKlein,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
