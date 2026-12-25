import '../storage/practice_repository.dart';

/// Everything that needs Firebase, behind one interface. The app works
/// fully without it (local storage); tests use a fake.
abstract class CloudGateway {
  /// Google sign-in. Throws when it fails or is cancelled.
  Future<void> signIn();

  Future<void> signOut();

  /// Merges this device with the cloud, session by session and shot by
  /// shot. Returns false when a sync was already running (nothing done).
  Future<bool> synchronize(PracticeRepository repository);

  /// The player's strokes_gained rounds (JSON maps), newest first.
  Future<List<Map<String, dynamic>>> loadStrokesGainedRounds();

  /// The handicap strokes_gained calculated from the latest 20 rounds
  /// (users/{uid}/profiel/speler, field 'berekend'). Null when there is no
  /// such document or its value is not a usable handicap; throws when it
  /// cannot be read.
  Future<double?> loadStrokesGainedHandicap();
}
