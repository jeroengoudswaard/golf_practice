import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/practice_session.dart';
import '../storage/practice_repository.dart';

/// Explicit opt-in sync. Does not authenticate or upload in local mode.
/// Sessions use stable IDs and soft-delete tombstones.
class CloudSync {
  CloudSync(this.repository, {FirebaseFirestore? firestore, FirebaseAuth? auth})
      : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;
  final PracticeRepository repository;
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _listener;
  bool _busy = false;
  bool get active => _auth.currentUser != null && !_auth.currentUser!.isAnonymous;
  String? get uid => _auth.currentUser?.uid;
  CollectionReference<Map<String, dynamic>> _collection(String uid) =>
      _firestore.collection('users').doc(uid).collection('shotWizardSessions');

  /// Only call after Google sign-in and explicit cloud-storage selection.
  Future<void> start() async {
    final user = _auth.currentUser;
    if (user == null || user.isAnonymous) {
      throw StateError('Google sign-in is required for cloud storage');
    }
    await stop();
    await synchronize();
    // Manual sync for this increment. No listener until conflict handling is tested.
  }

  Future<void> synchronize() async {
    final user = _auth.currentUser;
    if (user == null || user.isAnonymous) throw StateError('Not signed in with Google');
    if (_busy) return;
    _busy = true;
    try {
      final ref = _collection(user.uid);
      final cloud = await ref.get(const GetOptions(source: Source.server));
      final remote = <String, PracticeSession>{};
      for (final doc in cloud.docs) {
        try {
          final data = doc.data()['session'];
          if (data is Map) {
            final session = PracticeSession.fromJson(Map<String, dynamic>.from(data));
            if (session.id == doc.id) remote[doc.id] = session;
          }
        } catch (_) { /* Keep malformed cloud records for manual review. */ }
      }
      final local = await repository.load();
      final localById = {for (final s in local) s.id: s};
      for (final entry in remote.entries) {
        final mine = localById[entry.key];
        if (mine == null || _remoteWins(entry.value, mine)) {
          await repository.upsert(entry.value);
          localById[entry.key] = entry.value;
        }
      }
      for (final session in localById.values) {
        final theirs = remote[session.id];
        if (theirs == null || _remoteWins(session, theirs)) {
          await ref.doc(session.id).set({'session': session.toJson()});
        }
      }
    } finally { _busy = false; }
  }

  // Same revision: later updatedAt wins, with stable ID as a deterministic tie.
  // Concurrent edits with equal revisions remain a limitation; see README.
  static bool _remoteWins(PracticeSession candidate, PracticeSession current) {
    if (candidate.revision != current.revision) return candidate.revision > current.revision;
    return candidate.updatedAt.isAfter(current.updatedAt);
  }
  Future<void> stop() async { await _listener?.cancel(); _listener = null; }
}
