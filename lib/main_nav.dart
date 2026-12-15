import 'package:flutter/material.dart';

import 'app_config.dart';
import 'screens/drills/drills_screen.dart';
import 'screens/more/more_screen.dart';
import 'screens/practice/practice_screen.dart';
import 'screens/progress/progress_screen.dart';
import 'services/practice_service.dart';
import 'theme/app_theme.dart';

/// Main navigation: 4 tabs (Practice, Drills, Progress, More). Narrow
/// screen: bottom bar; wide (≥ 600 px): side rail. While a session runs the
/// Practice tab is full screen: only the session counts.
class MainNav extends StatefulWidget {
  const MainNav({
    super.key,
    required this.config,
    required this.service,
    this.beginTab = 0,
  });

  final AppConfig config;
  final PracticeService service;
  final int beginTab;

  @override
  State<MainNav> createState() => MainNavState();
}

class MainNavState extends State<MainNav> {
  late int _tab = widget.beginTab;
  final _stapelKey = GlobalKey();

  void gaNaarTab(int i) => setState(() => _tab = i);

  @override
  Widget build(BuildContext context) {
    final cfg = widget.config;
    final service = widget.service;
    return ListenableBuilder(
      listenable: Listenable.merge([cfg, service]),
      builder: (context, _) {
        final d = cfg.isDonker;
        final s = cfg.strings;
        final schermen = [
          PracticeScreen(
              config: cfg, service: service, onAlleDrills: () => gaNaarTab(1)),
          DrillsScreen(
              config: cfg, service: service, onGestart: () => gaNaarTab(0)),
          ProgressScreen(
              config: cfg, service: service, onGestart: () => gaNaarTab(0)),
          MoreScreen(config: cfg, service: service),
        ];
        final items = [
          (Icons.sports_golf_outlined, Icons.sports_golf, s.tabOefenen),
          (Icons.list_alt_outlined, Icons.list_alt, s.tabDrills),
          (Icons.insights_outlined, Icons.insights, s.tabProgress),
          (Icons.more_horiz, Icons.more_horiz, s.tabMeer),
        ];
        final breed = MediaQuery.sizeOf(context).width >= 600;
        final inhoud =
            IndexedStack(key: _stapelKey, index: _tab, children: schermen);

        if (service.active != null && _tab == 0) {
          return Scaffold(
            body: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: inhoud,
              ),
            ),
          );
        }

        // Badge on the Practice tab while a session runs.
        Widget icoon(int i, bool gekozen) {
          final ic = Icon(gekozen ? items[i].$2 : items[i].$1);
          if (i != 0) return ic;
          return Badge(
            isLabelVisible: service.active != null,
            backgroundColor: AppKleuren.accent(d),
            smallSize: 9,
            child: ic,
          );
        }

        if (breed) {
          return Scaffold(
            body: Row(
              children: [
                NavigationRail(
                  selectedIndex: _tab,
                  onDestinationSelected: gaNaarTab,
                  labelType: NavigationRailLabelType.all,
                  backgroundColor: AppKleuren.achtergrond2(d),
                  destinations: [
                    for (var i = 0; i < items.length; i++)
                      NavigationRailDestination(
                        icon: icoon(i, false),
                        selectedIcon: icoon(i, true),
                        label: Text(items[i].$3),
                      ),
                  ],
                ),
                Expanded(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 760),
                      child: inhoud,
                    ),
                  ),
                ),
              ],
            ),
          );
        }
        return Scaffold(
          body: inhoud,
          bottomNavigationBar: NavigationBar(
            selectedIndex: _tab,
            onDestinationSelected: gaNaarTab,
            backgroundColor: AppKleuren.achtergrond2(d),
            indicatorColor: AppKleuren.accent(d).withValues(alpha: 0.2),
            destinations: [
              for (var i = 0; i < items.length; i++)
                NavigationDestination(
                  icon: icoon(i, false),
                  selectedIcon: icoon(i, true),
                  label: items[i].$3,
                ),
            ],
          ),
        );
      },
    );
  }
}
