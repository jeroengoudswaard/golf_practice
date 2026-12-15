import 'dart:math';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import 'firebase_options.dart';
import 'models/drill.dart';
import 'models/drill_catalog.dart';
import 'models/practice_session.dart';
import 'models/practice_shot.dart';
import 'screens/library_screen.dart';
import 'screens/stats_screen.dart';
import 'services/cloud_sync.dart';
import 'services/google_auth.dart';
import 'services/practice_recommendations.dart';
import 'services/storage_choice.dart';
import 'storage/backend_factory.dart';
import 'storage/practice_repository.dart';

bool _firebaseReady = false;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Local practice must work even when Firebase is unavailable
  // (for example on a platform that is not configured).
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    _firebaseReady = true;
  } catch (e) {
    debugPrint('Firebase initialisation failed (cloud storage off): $e');
  }
  runApp(const ShotWizardApp());
}

class ShotWizardApp extends StatelessWidget {
  const ShotWizardApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Shot Wizard',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF9370DB)),
        textTheme: const TextTheme(
          bodyMedium: TextStyle(fontSize: 18),
          titleLarge: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size(64, 52),
            textStyle: const TextStyle(fontSize: 18),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(64, 52),
            textStyle: const TextStyle(fontSize: 18),
          ),
        ),
      ),
      home: const PracticeHome(),
    );
  }
}

class PracticeHome extends StatefulWidget {
  const PracticeHome({super.key});

  @override
  State<PracticeHome> createState() => _PracticeHomeState();
}

class _PracticeHomeState extends State<PracticeHome> {
  static const Color _brand = Color(0xFF9370DB);

  late final PracticeRepository repo =
      PracticeRepository(makeStorageBackend());
  final StorageChoiceService choiceService = StorageChoiceService();
  final Uuid uuid = const Uuid();
  final Random random = Random();
  final TextEditingController measuredController = TextEditingController();

  // Created only when cloud storage is used. Local mode and widget tests
  // must never touch Firebase.
  CloudSync? _sync;
  CloudSync get sync => _sync ??= CloudSync(repo);

  StorageChoice? choice;
  PracticeSession? active;
  Drill selectedDrill = DrillCatalog.byId('wedge_random');
  PracticeRecommendation? recommendation;
  Contact? contact;
  int savedSessions = 0;
  bool busy = false;
  String message = 'Loading...';

  // The target belongs to one specific shot of one specific session.
  double target = 70;
  String? _targetSessionId;
  int _targetShotIndex = -1;

  @override
  void initState() {
    super.initState();
    initialize();
  }

  @override
  void dispose() {
    measuredController.dispose();
    _sync?.stop();
    super.dispose();
  }

  Future<void> initialize() async {
    try {
      final stored = await choiceService.load();
      if (!mounted) return;
      setState(() => choice = stored);
      await reload();
    } catch (e) {
      if (mounted) setState(() => message = 'Load failed: $e');
    }
  }

  Future<void> reload() async {
    final sessions = await repo.load();
    if (!mounted) return;
    final unfinished = sessions
        .where((s) => !s.deleted && s.status == SessionStatus.inProgress)
        .toList();
    setState(() {
      savedSessions = sessions.where((s) => !s.deleted).length;
      active = unfinished.isEmpty ? null : unfinished.last;
      final session = active;
      if (session != null) {
        selectedDrill = session.drill;
        _ensureTarget(session);
      }
      message = 'Saved locally';
    });
  }

  /// Generates a new target only when the shot or session has changed.
  void _ensureTarget(PracticeSession session) {
    if (_targetSessionId == session.id &&
        _targetShotIndex == session.shots.length) {
      return;
    }
    target = _targetFor(session.drill, session.shots.length);
    _targetSessionId = session.id;
    _targetShotIndex = session.shots.length;
  }

  double _targetFor(Drill drill, int shotIndex) {
    if (drill.mode == TargetMode.fixed ||
        drill.minDistance == drill.maxDistance) {
      return drill.minDistance;
    }
    if (drill.mode == TargetMode.ladder) {
      final position = shotIndex % 10;
      final step = position <= 5 ? position : 10 - position;
      return drill.minDistance +
          (drill.maxDistance - drill.minDistance) * step / 5;
    }
    return drill.minDistance +
        random.nextDouble() * (drill.maxDistance - drill.minDistance);
  }

  String _defaultClub(PracticeArea area) {
    switch (area) {
      case PracticeArea.driver:
        return 'D';
      case PracticeArea.woods:
        return '5W';
      case PracticeArea.longIrons:
        return '5i';
      case PracticeArea.wedges:
        return 'GW';
      case PracticeArea.chipping:
        return 'PW';
      case PracticeArea.putting:
        return 'P';
    }
  }

  bool _isMeasured(Drill drill) =>
      drill.measurement == MeasurementType.carry ||
      drill.measurement == MeasurementType.proximity;

  Future<void> execute(Future<void> Function() action) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await action();
      await reload();
    } catch (e) {
      if (mounted) setState(() => message = 'Error: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> selectStorage(StorageChoice value) async {
    await execute(() async {
      if (value == StorageChoice.local) {
        await _sync?.stop();
      } else {
        if (!_firebaseReady) {
          throw StateError('Cloud storage is not available on this platform');
        }
        await ShotWizardAuth().signIn();
        await sync.start();
      }
      await choiceService.save(value);
      if (mounted) setState(() => choice = value);
    });
  }

  Future<void> startPractice() async {
    await execute(() async {
      final now = DateTime.now().toUtc();
      await repo.upsert(
        PracticeSession(
          id: uuid.v4(),
          drill: selectedDrill,
          startedAt: now,
          updatedAt: now,
        ),
      );
      measuredController.clear();
      contact = null;
    });
  }

  Future<void> recordShot(bool hit) async {
    final session = active;
    if (session == null) return;
    final drill = session.drill;
    final measuredDrill = _isMeasured(drill);

    double? measured;
    if (measuredDrill) {
      measured = double.tryParse(
        measuredController.text.trim().replaceAll(',', '.'),
      );
      if (measured == null ||
          !measured.isFinite ||
          measured < 0 ||
          measured > 500) {
        setState(() => message = 'Enter a valid distance (0-500 m)');
        return;
      }
    }

    final bool success;
    if (!measuredDrill) {
      success = hit;
    } else if (drill.measurement == MeasurementType.proximity) {
      success = measured! <= drill.tolerance;
    } else {
      success = (measured! - target).abs() <= drill.tolerance;
    }

    final shot = PracticeShot(
      id: uuid.v4(),
      index: session.shots.length,
      clubId: _defaultClub(drill.area),
      targetMeters: target,
      measuredMeters: measured,
      success: success,
      contact: contact,
    );

    await execute(() async {
      await repo.addShot(session.id, shot);
      measuredController.clear();
      contact = null;
    });
  }

  Future<void> finishPractice() async {
    final session = active;
    if (session == null) return;
    await execute(() async {
      await repo.finish(session.id);
      measuredController.clear();
      contact = null;
    });
  }

  Future<void> syncNow() async {
    await execute(() async {
      await sync.synchronize();
      if (mounted) setState(() => message = 'Cloud sync completed');
    });
  }

  Future<void> openLibrary() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (routeContext) => LibraryScreen(
          onSelect: (drill) {
            Navigator.of(routeContext).pop();
            if (active != null) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Finish the current session first'),
                ),
              );
              return;
            }
            setState(() {
              selectedDrill = drill;
              recommendation = null;
            });
          },
        ),
      ),
    );
  }

  Future<void> openStats() async {
    try {
      final sessions = await repo.load();
      if (!mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => StatsScreen(sessions: sessions),
        ),
      );
    } catch (e) {
      if (mounted) setState(() => message = 'Could not load stats: $e');
    }
  }

  Future<void> suggestPractice() async {
    try {
      final sessions = await repo.load();
      final suggestion = PracticeRecommendations.choose(sessions);
      if (mounted) setState(() => recommendation = suggestion);
    } catch (e) {
      if (mounted) setState(() => message = 'Recommendation failed: $e');
    }
  }

  Future<void> startSuggestion() async {
    final suggestion = recommendation;
    if (suggestion == null || active != null) return;
    setState(() => selectedDrill = suggestion.drill);
    await startPractice();
  }

  void showStorageSettings() {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Storage',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              ),
              ListTile(
                title: const Text('Local only'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  selectStorage(StorageChoice.local);
                },
              ),
              ListTile(
                title: const Text('Google cloud'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  selectStorage(StorageChoice.google);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- UI

  Widget _storageChoiceView() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 40),
        const Text(
          'Where should your practice be saved?',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: busy ? null : () => selectStorage(StorageChoice.local),
          child: const Text('Local only'),
        ),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: busy ? null : () => selectStorage(StorageChoice.google),
          child: const Text('Google cloud'),
        ),
      ],
    );
  }

  Widget _idleView(Drill drill) {
    final rec = recommendation;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        const Text(
          'Ready to practise',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 18),
        ),
        const SizedBox(height: 8),
        const Text(
          'Shot Wizard',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 48,
            fontWeight: FontWeight.bold,
            color: _brand,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          '${DrillCatalog.label(drill.id)}\n'
          '${drill.minDistance.round()}\u2013${drill.maxDistance.round()} m'
          ' \u00b7 ${drill.maxShots} shots',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 18),
        ),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: busy ? null : suggestPractice,
          icon: const Icon(Icons.auto_awesome),
          label: const Text('Suggest practice'),
        ),
        if (rec != null) ...[
          const SizedBox(height: 12),
          Text(
            DrillCatalog.label(rec.drill.id),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          Text(
            '${rec.reason}: ${rec.evidence}',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 16),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: busy ? null : startSuggestion,
            child: const Text('Start suggested drill'),
          ),
        ],
        const SizedBox(height: 12),
        FilledButton(
          onPressed: busy ? null : startPractice,
          child: const Text('Start practice'),
        ),
      ],
    );
  }

  Widget _activeView(PracticeSession session) {
    final drill = session.drill;
    final measuredDrill = _isMeasured(drill);
    final limitReached = session.shots.length >= drill.maxShots;
    final canRecord = !busy && !limitReached;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        Text(
          DrillCatalog.label(drill.id),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 18),
        ),
        Text(
          '${target.round()} m',
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 64,
            fontWeight: FontWeight.bold,
            color: _brand,
          ),
        ),
        Text(
          limitReached
              ? 'Shot limit reached \u00b7 finish the session'
              : '${_defaultClub(drill.area)} \u00b7 '
                  'Shot ${session.shots.length + 1} of ${drill.maxShots}'
                  ' \u00b7 \u00b1${drill.tolerance.toStringAsFixed(drill.tolerance < 1 ? 1 : 0)} m',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 18),
        ),
        const SizedBox(height: 20),
        if (measuredDrill) ...[
          TextField(
            controller: measuredController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: const TextStyle(fontSize: 18),
            decoration: InputDecoration(
              labelText: drill.measurement == MeasurementType.proximity
                  ? 'Distance remaining to hole (m)'
                  : 'Actual carry (m)',
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
        ],
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final value in Contact.values)
              ChoiceChip(
                label: Text(
                  value.name.toUpperCase(),
                  style: const TextStyle(fontSize: 16),
                ),
                selected: contact == value,
                onSelected: (_) => setState(() {
                  contact = contact == value ? null : value;
                }),
              ),
          ],
        ),
        const SizedBox(height: 16),
        if (measuredDrill)
          FilledButton(
            onPressed: canRecord ? () => recordShot(true) : null,
            child: const Text('Record shot'),
          )
        else
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: canRecord ? () => recordShot(true) : null,
                  child: const Text('Hit'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton(
                  onPressed: canRecord ? () => recordShot(false) : null,
                  child: const Text('Miss'),
                ),
              ),
            ],
          ),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: busy ? null : finishPractice,
          child: const Text('Finish session'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = active;
    final drill = session?.drill ?? selectedDrill;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Shot Wizard'),
        actions: [
          IconButton(
            tooltip: 'Library',
            icon: const Icon(Icons.menu_book_outlined),
            onPressed: openLibrary,
          ),
          IconButton(
            tooltip: 'Stats',
            icon: const Icon(Icons.bar_chart_outlined),
            onPressed: openStats,
          ),
          IconButton(
            tooltip: 'Storage settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: showStorageSettings,
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (choice == null)
                    _storageChoiceView()
                  else ...[
                    if (session == null)
                      _idleView(drill)
                    else
                      _activeView(session),
                    if (choice == StorageChoice.google)
                      TextButton(
                        onPressed: busy ? null : syncNow,
                        child: const Text('Sync now'),
                      ),
                    const SizedBox(height: 12),
                    Text(
                      '$savedSessions sessions \u00b7 ${choice!.name} storage',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 16),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 16),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
