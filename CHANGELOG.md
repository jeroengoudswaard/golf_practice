# Changelog

## 0.5.0 - 2026-12-15

New design in the style of Gym Tracker, and all items of the roadmap.

### Added
- Four tabs (Practice, Drills, Progress, More), a navigation rail on wide
  screens and a full-screen session view.
- Dutch and English; light, dark and system theme.
- App icon (Android adaptive and web) and the name "Shot Wizard".
- Edit or remove a shot, with undo; abort a session; delete a session with undo.
- Session summary and history grouped per month.
- Progress: consistency over 12 weeks, "work on first", trend chart per drill
  with your goal line.
- Own drills and own goals per drill.
- Strokes gained from strokes_gained weighs the recommendation and shows on
  the Progress tab.
- Release workflow (web and APK) and a CI workflow.

### Changed
- Cloud sync merges per shot (removed shots stay removed, latest edit wins).
- The target of the next shot is saved, so a restart does not change it.
- Text sizes follow Gym Tracker (12-22 px), with text scaling up to 130%.

### Fixed
- Older unfinished sessions are finished at start-up, so only one session runs.
- Hit/Miss drills show the rule for the shot instead of a bare distance.
- Signing out when switching back to local storage.
- The web app starts with local storage when Firebase cannot be reached
  (no longer a blank screen without a connection).
