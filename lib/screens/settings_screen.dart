import 'package:flutter/material.dart';

import '../models/club.dart';
import '../services/club_bag.dart';
import '../services/storage_choice.dart';

/// My bag (club picker) and storage choice in one place.
/// Bag changes are saved immediately; there is no Save button.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.storage,
    required this.onSelectStorage,
  });

  final StorageChoice? storage;

  /// Returns true when the storage choice was changed.
  final Future<bool> Function(StorageChoice choice) onSelectStorage;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  List<String> bag = <String>[];
  bool loaded = false;
  bool busy = false;
  StorageChoice? storage;
  String bagMessage = '';
  String storageMessage = '';

  @override
  void initState() {
    super.initState();
    storage = widget.storage;
    _load();
  }

  Future<void> _load() async {
    final stored = await ClubBagService.load();
    if (!mounted) return;
    setState(() {
      bag = stored;
      loaded = true;
    });
  }

  Future<void> _toggle(String id, bool selected) async {
    final next = selected
        ? <String>[...bag, id]
        : bag.where((c) => c != id).toList();
    if (next.isEmpty) {
      setState(() => bagMessage = 'Keep at least one club in your bag');
      return;
    }
    try {
      await ClubBagService.save(next);
      if (!mounted) return;
      setState(() {
        bag = GolfClubs.ordered(next);
        bagMessage = '';
      });
    } catch (e) {
      if (mounted) setState(() => bagMessage = 'Could not save bag: $e');
    }
  }

  Future<void> _chooseStorage(StorageChoice choice) async {
    if (busy || choice == storage) return;
    setState(() {
      busy = true;
      storageMessage = '';
    });
    final ok = await widget.onSelectStorage(choice);
    if (!mounted) return;
    setState(() {
      busy = false;
      if (ok) {
        storage = choice;
      } else {
        storageMessage = 'Storage was not changed';
      }
    });
  }

  Widget _group(String title, List<String> ids) {
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final id in ids)
                FilterChip(
                  label: Text(id, style: const TextStyle(fontSize: 18)),
                  selected: bag.contains(id),
                  showCheckmark: true,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                  onSelected: (value) => _toggle(id, value),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _storageTile(StorageChoice choice, String title, String subtitle) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      minVerticalPadding: 12,
      title: Text(title, style: const TextStyle(fontSize: 18)),
      subtitle: Text(subtitle, style: const TextStyle(fontSize: 16)),
      trailing: storage == choice ? const Icon(Icons.check_circle) : null,
      onTap: busy ? null : () => _chooseStorage(choice),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Color errorColor = Theme.of(context).colorScheme.error;
    final String bagInfo = loaded
        ? '${bag.length} clubs. Same club IDs as strokes_gained. '
            'The two apps do not sync bags yet, so set it in both.'
        : 'Loading...';

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'My bag',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(bagInfo, style: const TextStyle(fontSize: 16)),
          // Shown at the top, next to the chips it refers to.
          if (bagMessage.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                bagMessage,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: errorColor,
                ),
              ),
            ),
          if (loaded)
            for (final entry in GolfClubs.groups.entries)
              _group(entry.key, entry.value),
          const SizedBox(height: 24),
          const Text(
            'Storage',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          _storageTile(
            StorageChoice.local,
            'Local only',
            'Stays on this device',
          ),
          _storageTile(
            StorageChoice.google,
            'Google cloud',
            'Needs Google sign-in. Use "Sync now" on the home screen.',
          ),
          if (storageMessage.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                storageMessage,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: errorColor,
                ),
              ),
            ),
        ],
      ),
    );
  }
}