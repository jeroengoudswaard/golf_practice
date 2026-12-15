import 'package:flutter/material.dart';

import '../../app_config.dart';
import '../../models/drill.dart';
import '../../services/practice_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common/tab_app_bar.dart';
import '../../widgets/common/card_container.dart';
import 'drill_detail.dart';
import 'drill_editor.dart';

/// Tab 2: the drill library as a quiet list per area, with filter chips.
/// Tap = detail (rule, your numbers, goal, Start). "+" = own drill.
class DrillsScreen extends StatefulWidget {
  const DrillsScreen({
    super.key,
    required this.config,
    required this.service,
    required this.onGestart,
  });

  final AppConfig config;
  final PracticeService service;

  /// Called after a drill was started from its detail screen.
  final VoidCallback onGestart;

  @override
  State<DrillsScreen> createState() => _DrillsScreenState();
}

class _DrillsScreenState extends State<DrillsScreen> {
  PracticeArea? _filter;

  void _open(Drill drill) => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => DrillDetail(
        config: widget.config,
        service: widget.service,
        drillId: drill.id,
        onGestart: widget.onGestart,
      ),
    ),
  );

  void _nieuw() => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) =>
          DrillEditor(config: widget.config, service: widget.service),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final d = widget.config.isDonker;
    final s = widget.config.strings;
    final gebieden = _filter == null ? PracticeArea.values : [_filter!];
    return Scaffold(
      appBar: tabAppBar(
        s.tabDrills,
        actions: [
          IconButton(
            tooltip: s.nieuweDrill,
            icon: const Icon(Icons.add),
            onPressed: _nieuw,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          // One calm row that scrolls sideways, instead of three rows.
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                ChoiceChip(
                  label: Text(s.alles),
                  selected: _filter == null,
                  showCheckmark: false,
                  onSelected: (_) => setState(() => _filter = null),
                ),
                for (final a in PracticeArea.values)
                  ChoiceChip(
                    label: Text(s.gebied(a)),
                    selected: _filter == a,
                    showCheckmark: false,
                    onSelected: (_) => setState(() => _filter = a),
                  ),
              ].expand((w) => [w, const SizedBox(width: 8)]).toList(),
            ),
          ),
          for (final area in gebieden) ...[
            SectieKop(donker: d, tekst: s.gebied(area)),
            CardContainer(
              donker: d,
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (final (i, drill)
                      in widget.service.drills
                          .where((x) => x.area == area)
                          .indexed) ...[
                    if (i > 0)
                      Divider(height: 1, color: AppKleuren.kaartRand(d)),
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 2,
                      ),
                      title: Text(
                        s.drillNaam(drill),
                        style: TextStyle(
                          color: AppKleuren.tekst(d),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(
                        '${s.drillMeta(drill)} · ${s.meetwijze(drill.measurement)}',
                        style: TextStyle(color: AppKleuren.tekstZacht(d)),
                      ),
                      trailing: drill.isCustom
                          ? Pil(tekst: s.eigenDrill, kleur: AppKleuren.info(d))
                          : Icon(
                              Icons.chevron_right,
                              color: AppKleuren.tekstMos(d),
                            ),
                      onTap: () => _open(drill),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
