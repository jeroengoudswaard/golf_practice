# Shot Wizard V4 · Sprint 4 overlay

Adds **measured shot logging**, a **Suggest Practice** button, and regression tests. The recommendation is transparent and uses local practice history only; it does not claim strokes-gained integration.

## Install
1. Back up the working Sprint 3 project.
2. Copy `lib/services/practice_recommendations.dart` and `test/recommendations_test.dart` into the matching project directories.
3. Copy `apply_sprint4.py` into your project root and run `python apply_sprint4.py` once. It patches the tested Sprint 3 `lib/main.dart` without replacing Firebase or storage files.
4. Run `flutter analyze`, `flutter test`, and `flutter run -d chrome --web-port=8080`.

## What to test
- Wedge carry drill: enter actual carry; shot is successful only within configured tolerance. Check Stats after finishing.
- 25 m chipping: enter **distance remaining**, not carry. Check average leave.
- Putting make / driver corridor: retain one-tap Hit/Miss.
- Optional contact tags F/T/H/C/O are saved with the shot.
- Invalid or missing measurement must show an error and must not save a shot.
- Suggest Practice explains either insufficient data, missing measured values, performance below drill target, or time since last practice.
- Restart with fixed localhost port and check history is preserved.

## Known limitations
- The recommendation engine currently uses a fixed 75% practice target for binary drills and the configured tolerance for measured drills. These are *provisional* targets, not handicap benchmarks.
- No strokes_gained connection or actual scoring-impact weighting yet.
- No cross-session trend graph yet; per-drill stats remain the Sprint 3 summary.
- No club picker yet; area default clubs remain in use.
- Sprint 2 Firestore sync remains manual; this patch does not change cloud conflict handling.
- Flutter/Dart SDK unavailable in this environment; run analyzer and tests on your machine.
