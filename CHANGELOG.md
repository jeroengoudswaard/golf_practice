# Changelog

## 0.7.0 - 2026-12-30

### Added
- Progress per club for driver, woods, iron and wedge drills: hits per club,
  and the average miss in carry drills. Session cards name the clubs used.
- Corridor drills set the corridor per club: 20 m left or right with the
  driver, 15 m with a 4 iron, 12 m with a 7 iron, 8 m with a PW. The width
  follows the club you choose during the session.
- Corridor drills set the target per club: your average carry with that
  club (from your carry drills), or a typical carry until you have one. Each
  shot keeps the target of its club. A fixed distance can no longer be set
  for these drills.

### Changed
- Dutch: the Progress tab is now "Voortgang"; "luchtafstandladder" is now
  "carryladder"; "Door de poort" is now "IJzers: corridor" (Irons corridor).

## 0.6.1 - 2026-12-29

### Changed
- New Dutch drill names: shorter names for the driver, woods and long iron
  drills, and clearer ones for some wedge, chipping and putting drills. The
  area "Hout en hybrides" is now "Houten". Drills with the same name in two
  areas start with the area ("Driver: corridor", "Houten: corridor").
  English is unchanged.

## 0.6.0 - 2026-12-25

### Added
- "Choose my own handicap" in More: your own handicap wins over the one from
  strokes_gained. Turning it on without a handicap asks for one first;
  clearing the handicap turns it off. Backups include the switch.

### Changed
- The handicap from strokes_gained is now the one strokes_gained calculates
  from your latest 20 rounds, instead of the handicap of your newest round.
  It also works without rounds. Until strokes_gained shares it, the newest
  round's handicap is used as before.

## 0.5.2 - 2026-12-23

### Fixed
- Android: trying Google sign-in again after a failure works (Google sign-in
  is set up once per app run).
- "Storage not changed" now says why, so a failed sign-in or sync can be
  traced.

## 0.5.1 - 2026-12-22

### Fixed
- Android: Google sign-in and sync work in the app (own app ID
  nl.goudswaard.shot_wizard and release signing). The app installs next to
  the old test version; move your sessions with More → Backup.

## 0.5.0 - 2026-12-15

New design in the style of Gym Tracker, and all items of the roadmap.

### Added
- Levels per drill based on your handicap: ★ normal for your handicap,
  ★★ like four strokes better, ★★★ like eight strokes better. Your default
  goal is ★★; an own goal still wins. Stars on the drill page, the progress
  page and the session summary ("New level").
- Handicap in More, or from your latest strokes_gained round when signed in.
  Without a handicap, HCP 36 is assumed.
- "Too easy?" tip on every built-in drill.
- Backup as in strokes_gained (More → Backup): one file with sessions, own
  drills, goals, distances, bag and settings; restore with Merge or Replace.
- Shape drills: "Driver: call the shape" and "Irons: call the shape" (the app
  calls fade or draw for every ball) and "Driver shape ladder" (max fade, fade,
  straight, draw, max draw). One tap per ball: Hit, or what went wrong (wrong
  way, too little, too much). Progress shows the results by shape.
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
- Buttons for the distance to the hole (0 · 0,5 · 1 · 1,5 · 2 · 3 · 4 · 5+ m,
  or 0–16+ ft): one tap saves the shot.
- Club strip and bag as in strokes_gained, with the average carry per club.
- Units: meters, or yards and feet as in strokes_gained.
- Own distance for every drill with a fixed target ("Wedge to a fixed
  distance", "Chip from a fixed distance") and a short explanation per drill.
- In yards mode the drills use round numbers (150–190 yd, 15–50 ft).

### Changed
- "Driver random length" and "Irons random length" are replaced by the
  shape drills. Old sessions stay in your history.
- Cloud sync merges per shot (removed shots stay removed, latest edit wins).
- The target of the next shot is saved, so a restart does not change it.
- Text sizes follow Gym Tracker (12-22 px), with text scaling up to 130%.
- Carry input: Save is only active with a valid distance (no error text).
- Calmer design: large titles on the tabs, small titles with a back arrow on
  pages you open; purple only for actions; one place for history; rows open
  a page, only buttons start a session.

### Fixed
- Older unfinished sessions are finished at start-up, so only one session runs.
- Hit/Miss drills show the rule for the shot instead of a bare distance.
- Signing out when switching back to local storage.
- The undo message closes after 5 seconds.
- The web app starts with local storage when Firebase cannot be reached
  (no longer a blank screen without a connection).
