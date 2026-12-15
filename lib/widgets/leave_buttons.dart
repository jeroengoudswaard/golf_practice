import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../services/shot_logic.dart';
import '../theme/app_theme.dart';
import 'common/tikbaar.dart';

/// Two rows of four buttons for the distance left to the hole:
/// 0 · 0,5 · 1 · 1,5 / 2 · 3 · 4 · 5+.
class LeaveButtonsGrid extends StatelessWidget {
  const LeaveButtonsGrid({
    super.key,
    required this.donker,
    required this.strings,
    required this.onKies,
    this.gekozen,
  });

  final bool donker;
  final AppStrings strings;
  final ValueChanged<double>? onKies;

  /// Highlighted value (when editing a shot).
  final double? gekozen;

  // In yards mode the buttons are in feet; the value passed on is meters.
  List<double> get _waarden =>
      strings.yards ? LeaveButtons.feet : LeaveButtons.values;

  String _label(double v) =>
      v == _waarden.last ? '${strings.getal(v)}+' : strings.getal(v);

  double _naarMeters(double v) => strings.naarMeters(v, green: true);

  @override
  Widget build(BuildContext context) {
    final d = donker;
    Widget knop(double v) {
      final aan =
          gekozen != null && (gekozen! - v).abs() < 0.001 ||
          gekozen != null && v == LeaveButtons.plus && gekozen! > v;
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Semantics(
            button: true,
            selected: aan,
            label: '${_label(v)} ${strings.eenheid(green: true)}',
            child: Tikbaar(
              key: Key(strings.yards ? 'rest_ft_$v' : 'rest_$v'),
              onTap: onKies == null ? null : () => onKies!(_naarMeters(v)),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 120),
                height: 52,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: aan ? AppKleuren.accent(d) : AppKleuren.kaart(d),
                  borderRadius: BorderRadius.circular(AppMaten.radiusMiddel),
                  border: Border.all(
                    color: aan ? AppKleuren.accent(d) : AppKleuren.kaartRand(d),
                  ),
                ),
                child: Text(
                  _label(v),
                  style: TextStyle(
                    fontSize: AppMaten.fsHero,
                    fontWeight: FontWeight.w700,
                    color: aan ? AppKleuren.opAccent(d) : AppKleuren.tekst(d),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    final w = _waarden;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(children: [for (final v in w.take(4)) knop(v)]),
        Row(children: [for (final v in w.skip(4)) knop(v)]),
      ],
    );
  }
}
