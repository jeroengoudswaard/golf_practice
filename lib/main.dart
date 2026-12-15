import 'dart:math';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import 'firebase_options.dart';
import 'models/club.dart';
import 'models/drill.dart';
import 'models/drill_catalog.dart';
import 'models/practice_session.dart';
import 'models/practice_shot.dart';
import 'screens/library_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/stats_screen.dart';
import 'services/club_bag.dart';
import 'services/cloud_sync.dart';
import 'services/google_auth.dart';
import 'services/practice_recommendations.dart';
import 'services/storage_choice.dart';
import 'storage/backend_factory.dart';
import 'storage/practice_repository.dart';
import 'theme.dart';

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
      theme: buildShotWizardTheme(),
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
  static const Color _brand = shotWizardPurple;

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

  // Club bag and the club used for the next shots.
  List<String> bag = List<String>.of(GolfClubs.defaultBag);
  String club = 'GW';
  String? _clubArea;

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
      bag = await ClubBagService.load();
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
    await _ensureClub(active?.drill ?? selectedDrill);
  }

  /// Picks the club for the drill's area: the last one used there
  /// (if still in the bag), otherwise the default for that area.
  Future<void> _ensureClub(Drill drill) async {
    if (_clubArea == drill.area.name && (bag.contains(club) || club == 'P')) {
      return;
    }
    final resolved = await ClubBagService.clubFor(drill.area, bag);
    _clubArea = drill.area.name;
    if (mounted) setState(() => club = resolved);
  }

  Future<void> _selectClub(String value) async {
    final area = (active?.drill ?? selectedDrill).area;
    setState(() => club = value);
    await ClubBagService.rememberClub(area, value);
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

  bool _isMeasured(Drill drill) =>
      drill.measurement == MeasurementType.carry ||
      drill.measurement == MeasurementType.proximity;

  /// Runs an action, reloads, and reports whether it succeeded.
  Future<bool> execute(Future<void> Function() action) async {
    if (busy) return false;
    setState(() => busy = true);
    var ok = false;
    try {
      await action();
      await reload();
      ok = true;
    } catch (e) {
      if (mounted) setState(() => message = 'Error: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
    return ok;
  }

  Future<bool> selectStorage(StorageChoice value) {
    return execute(() async {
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
    await _ensureClub(selectedDrill);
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
      clubId: club,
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

  void _snack(String text) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text, style: const TextStyle(fontSize: 16))),
    );
  }

  Future<void> openLibrary() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (routeContext) => LibraryScreen(
          onSelect: (drill) {
            Navigator.of(routeContext).pop();
            if (active != null) {
              _snack('Finish the current session first');
              return;
            }
            setState(() {
              selectedDrill = drill;
              recommendation = null;
            });
            _ensureClub(drill);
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
          builder: (routeContext) => StatsScreen(
            sessions: sessions,
            onPractise: (drill) {
              Navigator.of(routeContext).pop();
              if (active != null) {
                _snack('Finish the current session first');
                return;
              }
              setState(() {
                selectedDrill = drill;
                recommendation = null;
              });
              startPractice();
            },
          ),
        ),
      );
    } catch (e) {
      if (mounted) setState(() => message = 'Could not load stats: $e');
    }
  }

  Future<void> openSettings() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => SettingsScreen(
          storage: choice,
          onSelectStorage: selectStorage,
        ),
      ),
    );
    final newBag = await ClubBagService.load();
    if (!mounted) return;
    bag = newBag;
    _clubArea = null; // check the club against the new bag
    await _ensureClub(active?.drill ?? selectedDrill);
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

  // ---------------------------------------------------------------- UI

  Widget _clubPicker() {
    final items = GolfClubs.ordered(<String>{...bag, club});
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Text('Club', style: TextStyle(fontSize: 18)),
        const SizedBox(width: 12),
        DropdownButton<String>(
          value: club,
          style: Theme.of(context).textTheme.titleMedium,
          items: [
            for (final id in items)
              DropdownMenuItem<String>(value: id, child: Text(id)),
          ],
          onChanged: busy
              ? null
              : (value) {
                  if (value != null) _selectClub(value);
                },
        ),
      ],
    );
  }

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
        const SizedBox(height: 12),
        _clubPicker(),
        const SizedBox(height: 16),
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
    final String tolerance =
        drill.tolerance.toStringAsFixed(drill.tolerance < 1 ? 1 : 0);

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
              : 'Shot ${session.shots.length + 1} of ${drill.maxShots}'
                  ' \u00b7 \u00b1$tolerance m',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 18),
        ),
        const SizedBox(height: 12),
        _clubPicker(),
        const SizedBox(height: 16),
        if (measuredDrill) ...[
          Text(
            drill.measurement == MeasurementType.proximity
                ? 'Distance remaining to hole (m)'
                : 'Actual carry (m)',
            style: const TextStyle(fontSize: 16),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: measuredController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: const TextStyle(fontSize: 18),
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              hintText: 'e.g. 72',
              hintStyle: TextStyle(fontSize: 16),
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
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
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
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: openSettings,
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
