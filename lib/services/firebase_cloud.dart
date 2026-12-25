import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart' as gsi;

import '../models/drill_levels.dart';
import '../models/practice_session.dart';
import '../storage/practice_repository.dart';
import 'cloud.dart';
import 'session_merge.dart';

/// [CloudGateway] on the strokes_gained Firebase project. Practice lives in
/// users/{uid}/shotWizardSessions (one document per session); the
/// strokes_gained rounds are read from users/{uid}/rondes.
class FirebaseCloud implements CloudGateway {
  FirebaseCloud({FirebaseFirestore? firestore, FirebaseAuth? auth})
      : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;
  bool _busy = false;
  bool _googleReady = false;

  static const String _serverClientId =
      '1005673927948-j757a2js01ruameonek6mpmairran0jr.apps.googleusercontent.com';

  User _googleUser() {
    final user = _auth.currentUser;
    if (user == null || user.isAnonymous) {
      throw StateError('Google sign-in is required for cloud storage');
    }
    return user;
  }

  @override
  Future<void> signIn() async {
    if (kIsWeb) {
      await _auth.signInWithPopup(GoogleAuthProvider());
      return;
    }
    if (defaultTargetPlatform != TargetPlatform.android) {
      throw UnsupportedError('Google sign-in works on Android and the web');
    }
    final google = gsi.GoogleSignIn.instance;
    // initialize() may be called only once per app run; a second call
    // gives undefined behaviour, so a retry after a failure broke too.
    if (!_googleReady) {
      await google.initialize(serverClientId: _serverClientId);
      _googleReady = true;
    }
    final account = await google.authenticate();
    final token = account.authentication.idToken;
    if (token == null) throw StateError('No Google ID token');
    await _auth
        .signInWithCredential(GoogleAuthProvider.credential(idToken: token));
  }

  @override
  Future<void> signOut() async {
    await _auth.signOut();
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        await gsi.GoogleSignIn.instance.signOut();
      } catch (_) {
        // Firebase is signed out; the Google account picker is a detail.
      }
    }
  }

  @override
  Future<bool> synchronize(PracticeRepository repository) async {
    final user = _googleUser();
    if (_busy) return false;
    _busy = true;
    try {
      final ref = _firestore
          .collection('users')
          .doc(user.uid)
          .collection('shotWizardSessions');
      final snapshot = await ref.get(const GetOptions(source: Source.server));
      final cloud = <String, PracticeSession>{};
      for (final doc in snapshot.docs) {
        try {
          final data = doc.data()['session'];
          if (data is Map) {
            final s = PracticeSession.fromJson(Map<String, dynamic>.from(data));
            if (s.id == doc.id) cloud[doc.id] = s;
          }
        } catch (_) {
          // A damaged cloud record is left alone for manual review.
        }
      }
      final plan = SyncPlan.make(await repository.load(), cloud);
      for (final s in plan.toLocal) {
        await repository.upsert(s);
      }
      for (final s in plan.toCloud) {
        await ref.doc(s.id).set({'session': s.toJson()});
      }
      return true;
    } finally {
      _busy = false;
    }
  }

  @override
  Future<List<Map<String, dynamic>>> loadStrokesGainedRounds() async {
    final user = _googleUser();
    final snapshot = await _firestore
        .collection('users')
        .doc(user.uid)
        .collection('rondes')
        .get();
    final rounds = <Map<String, dynamic>>[];
    for (final doc in snapshot.docs) {
      final data = doc.data()['ronde'];
      if (data is Map) rounds.add(Map<String, dynamic>.from(data));
    }
    return rounds;
  }

  @override
  Future<double?> loadStrokesGainedHandicap() async {
    final user = _googleUser();
    final doc = await _firestore
        .collection('users')
        .doc(user.uid)
        .collection('profiel')
        .doc('speler')
        .get();
    final value = doc.data()?['berekend'];
    if (value is! num || !value.isFinite) return null;
    final h = value.toDouble();
    if (h < DrillLevels.minHandicap || h > DrillLevels.maxHandicap) return null;
    return h;
  }
}
