import 'package:flutter/material.dart';

import '../models/drill.dart';
import '../theme/app_theme.dart';

/// One icon language (Material) for the six practice areas.
IconData gebiedIcoon(PracticeArea a) => switch (a) {
      PracticeArea.driver => Icons.sports_golf,
      PracticeArea.woods => Icons.forest_outlined,
      PracticeArea.longIrons => Icons.straighten,
      PracticeArea.wedges => Icons.flag_outlined,
      PracticeArea.chipping => Icons.grass,
      PracticeArea.putting => Icons.adjust,
    };

/// Area icon in a quiet grey tile, fixed width so names line up. Purple is
/// kept for things you can act on.
class DrillIcoon extends StatelessWidget {
  const DrillIcoon({super.key, required this.area, required this.donker});

  final PracticeArea area;
  final bool donker;

  @override
  Widget build(BuildContext context) {
    final kleur = AppKleuren.tekstZacht(donker);
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: AppKleuren.kaart2(donker),
        borderRadius: BorderRadius.circular(AppMaten.radiusMiddel),
      ),
      child: Icon(gebiedIcoon(area), size: 22, color: kleur),
    );
  }
}
