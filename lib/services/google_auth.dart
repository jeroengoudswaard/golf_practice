import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart' as gsi;
class ShotWizardAuth {
  Future<UserCredential> signIn() async {
    if (kIsWeb) {
      return FirebaseAuth.instance.signInWithPopup(GoogleAuthProvider());
    }
    if (defaultTargetPlatform != TargetPlatform.android) {
      throw UnsupportedError('Google login currently supports Web and Android');
    }
    final google = gsi.GoogleSignIn.instance;
    await google.initialize(serverClientId:
        '1005673927948-j757a2js01ruameonek6mpmairran0jr.apps.googleusercontent.com');
    final account = await google.authenticate();
    final token = account.authentication.idToken;
    if (token == null) throw StateError('No Google ID token');
    return FirebaseAuth.instance.signInWithCredential(
      GoogleAuthProvider.credential(idToken: token));
  }
  Future<void> signOut() => FirebaseAuth.instance.signOut();
}
