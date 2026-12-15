import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../models/shot_shape.dart';
import '../theme/app_theme.dart';
import 'common/tikbaar.dart';

/// One row of equal buttons for the type of miss in a shape drill, in the
/// same style as the contact row. [gekozen] marks a choice (edit sheet);
/// in the session one tap saves the shot.
class ShapeMissRow extends StatelessWidget {
  const ShapeMissRow({
    super.key,
    required this.donker,
    required this.strings,
    required this.onKies,
    this.gekozen,
  });

  final bool donker;
  final AppStrings strings;
  final ShapeMiss? gekozen;
  final ValueChanged<ShapeMiss>? onKies;

  @override
  Widget build(BuildContext context) {
    final d = donker;
    return Row(
      children: [
        for (final m in ShapeMiss.values)
          Expanded(
            child: Padding(
              padding:
                  EdgeInsets.only(right: m == ShapeMiss.values.last ? 0 : 6),
              child: Tikbaar(
                key: Key('vorm_mis_${m.name}'),
                label: strings.vormMis(m),
                onTap: onKies == null ? null : () => onKies!(m),
                minSize: const Size(0, 48),
                child: Container(
                  height: 48,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    color: gekozen == m
                        ? AppKleuren.accent(d).withValues(alpha: 0.18)
                        : AppKleuren.kaart2(d),
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(
                        color: gekozen == m
                            ? AppKleuren.accent(d)
                            : AppKleuren.kaartRand(d)),
                  ),
                  child: Text(
                    strings.vormMis(m),
                    maxLines: 2,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: gekozen == m
                          ? AppKleuren.accent(d)
                          : AppKleuren.tekst(d),
                      fontSize: AppMaten.fsBasis,
                      fontWeight: FontWeight.w600,
                      height: 1.1,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
