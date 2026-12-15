import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'app.dart';
import 'firebase_options.dart';
import 'services/firebase_cloud.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Practice must work even when Firebase is unavailable (for example on a
  // platform that is not configured): then the cloud options are hidden.
  var firebaseReady = false;
  try {
    // Without a connection the web SDK can hang while loading; then the app
    // starts with local storage instead of showing a blank screen.
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    ).timeout(const Duration(seconds: 8));
    firebaseReady = true;
  } catch (e) {
    debugPrint('Firebase initialisation failed (cloud storage off): $e');
  }
  runApp(ShotWizardApp(cloud: firebaseReady ? FirebaseCloud.new : null));
}
