import 'package:flutter/material.dart';

import 'app_config.dart';
import 'main_nav.dart';
import 'services/cloud.dart';
import 'services/practice_service.dart';
import 'storage/backend_factory.dart';
import 'storage/practice_repository.dart';
import 'theme/app_theme.dart';

/// Root widget. Owns [AppConfig] and [PracticeService], loads both and
/// rebuilds the MaterialApp when a setting changes.
class ShotWizardApp extends StatefulWidget {
  const ShotWizardApp({super.key, this.cloud, this.service});

  /// Creates the cloud gateway; null when Firebase is not available.
  final CloudGateway Function()? cloud;

  /// For tests: a ready-made service.
  final PracticeService? service;

  @override
  State<ShotWizardApp> createState() => _ShotWizardAppState();
}

class _ShotWizardAppState extends State<ShotWizardApp>
    with WidgetsBindingObserver {
  final AppConfig _config = AppConfig();
  late final PracticeService _service = widget.service ??
      PracticeService(
        repository: PracticeRepository(makeStorageBackend()),
        cloud: widget.cloud,
      );
  late final MainNav _nav = MainNav(config: _config, service: _service);
  bool _klaar = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _config.zetSysteemHelderheid(
        WidgetsBinding.instance.platformDispatcher.platformBrightness);
    _start();
  }

  void _volgEenheden() => _service.yards = _config.yards;

  Future<void> _start() async {
    await _config.laad();
    _volgEenheden();
    _config.addListener(_volgEenheden);
    await _service.load();
    if (mounted) setState(() => _klaar = true);
  }

  @override
  void didChangePlatformBrightness() {
    _config.zetSysteemHelderheid(
        WidgetsBinding.instance.platformDispatcher.platformBrightness);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _config.removeListener(_volgEenheden);
    _config.dispose();
    if (widget.service == null) _service.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _config,
      builder: (context, _) {
        final d = _config.isDonker;
        return MaterialApp(
          title: 'Shot Wizard',
          debugShowCheckedModeBanner: false,
          theme: bouwThema(d),
          // Limit text scaling (same reason as gym_tracker).
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: MediaQuery.of(context)
                  .textScaler
                  .clamp(minScaleFactor: 1.0, maxScaleFactor: 1.3),
            ),
            child: child!,
          ),
          home: _klaar
              ? _nav
              : Scaffold(
                  backgroundColor: AppKleuren.achtergrond1(d),
                  body: const Center(child: CircularProgressIndicator()),
                ),
        );
      },
    );
  }
}
