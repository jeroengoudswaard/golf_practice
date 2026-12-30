# Shot Wizard

Golf practice tracker (Flutter, Android and web). Pick a drill, log every shot
(hit/miss or a measured distance) and see per drill whether you are getting
better. The design follows Gym Tracker: four tabs, cards, Dutch and English.

## What it does

- **Oefenen / Practice**: the next drill to work on, with the reason
  (too little data, below your goal, not practised lately, or a loss in
  strokes gained on the course), recent sessions, and a full-screen session
  view with target, club, contact and a list of shots you can edit or remove.
- **Drills**: 18 built-in drills per area, your own drills, and your own goal
  per drill.
- **Progress**: consistency (12 weeks), what to work on first, a trend chart
  per drill, and strokes gained per category from strokes_gained.
- **Meer / More**: your bag, history, theme (light/dark/system), language
  (Nederlands/English) and storage (this device only, or your Google account).

## Storage and sync

- Local by default (a JSON file, or browser storage on the web, with a backup).
- With a Google account, sessions sync to Firestore
  (`users/{uid}/shotWizardSessions`) and are merged **per shot**: removed
  shots stay removed and the latest edit wins.
- Strokes gained comes from `users/{uid}/rondes`, written by the strokes_gained
  app when it is signed in with the same Google account.
- The handicap comes from `users/{uid}/profiel/speler` (`berekend`, calculated
  by strokes_gained from the latest 20 rounds), then the latest round, then
  the handicap typed in More, then 36. With "Choose my own handicap" on, the
  typed handicap wins. Reading `profiel` needs no extra Firestore rule: the
  live rule for `users/{uid}/{document=**}` already covers it.
- Own drills, goals and the bag stay on the device.
- See `firestore.rules.example` for the Firestore rule.

## Build and test

```bash
flutter pub get
flutter analyze --no-fatal-infos
flutter test
flutter run -d chrome          # web
flutter build apk --release    # Android (needs android/key.properties)
```

## Release

Push a tag `vX.Y.Z` (or use "Run workflow" in Actions). The workflow
`.github/workflows/release.yml` tests, builds the web app (and the APK when
the repository variable `BUILD_APK=true` and the keystore secrets are set) and
publishes them to the website, like Gym Tracker. It needs the secret
`SITE_REPO_TOKEN`. See `CHANGELOG.md` for the release notes.
