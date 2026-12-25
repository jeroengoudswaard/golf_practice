# Golf Practice (Shot Wizard)

## Handicap: juiste waarde en zelf kiezen (nog niet gebouwd)

Probleem: `SgProfile.fromRounds` neemt `handicapIndex` uit de strokes_gained-ronde
met de nieuwste datum. Dat is niet de huidige handicap. Zelf invullen helpt niet,
omdat `sg.handicap` voorgaat op `manualHandicap`.

### Contract met strokes_gained (zelfde Firebase-project)

Document `users/{uid}/profiel/speler`:
`{ "ingevuld": number?, "berekend": number?, "bijgewerkt": timestamp }`
Golf Practice **leest alleen** en gebruikt `ingevuld`. (`berekend` is de uit
rondes berekende handicap; wil je die, dan is dit de enige plek die wijzigt.)

### Volgorde

- Schakelaar **aan**: `manualHandicap`.
- Schakelaar **uit** (standaard): `profiel.ingevuld` → handicap van de laatste
  ronde → `manualHandicap` → 36.

### Werk

1. `CloudGateway` / `firebase_cloud.dart`: `loadStrokesGainedHandicap()`.
   Waarden buiten `DrillLevels.minHandicap..maxHandicap` negeren.
2. `practice_service.dart`:
   - veld `profileHandicap` met eigen cache-key, los van `sg` (werkt ook zonder
     rondes). Eigen try/catch in `_syncAndRefresh`; bij een fout de cache houden,
     bij een ontbrekend document de cache wissen. Wis hem overal waar `sg`
     gewist wordt.
   - `bool handicapZelf`, pref `shot_wizard_handicap_zelf_v1`, en
     `setHandicapZelf(bool)`.
   - `handicap` en `handicapSource` volgens de volgorde hierboven. Na elke
     wijziging `_applyHandicap()` en `notifyListeners()`.
3. `more_screen.dart`, handicaprij: `SwitchListTile` **"Zelf handicap kiezen"**.
   - Aan zonder ingevulde waarde: open de bestaande invoerdialoog; bij annuleren
     blijft de schakelaar uit.
   - Aan: tik op de handicaprij opent de dialoog.
   - Uit: toon de waarde en de bron ("uit strokes_gained"), niet bewerkbaar als
     er een strokes_gained-waarde is. De ingevulde waarde blijft bewaard.
   - "Wissen" in de dialoog zet de schakelaar uit.
4. `app_strings.dart`: label en uitleg in NL en EN; `handicapDialoogUitleg`
   aanpassen (nu staat er dat de laatste ronde geldt).
5. `backup.dart`: `handicapZelf` meenemen en terugzetten (zelfde merge-regels als
   `handicap`; ontbreekt het veld, dan uit).
6. `firestore.rules.example` en README: de leesregel voor `profiel` noemen (de
   regel zelf staat in de CLAUDE.md van strokes_gained).

### Tests (`test/practice_service_test.dart`, `levels_test.dart`)

- Uit: `profiel.ingevuld` gaat voor de laatste ronde en voor de eigen waarde.
- Uit zonder profieldocument: gedrag als nu.
- Aan: de eigen waarde wint, ook na een sync; blijft zo na herstarten.
- Backup en herstel nemen de schakelaar mee.

### Afronden

`CHANGELOG.md` en `version:` in `pubspec.yaml` bijwerken. Uitrollen kan pas na
strokes_gained en de Firestore-regel; tot dan werkt de terugval.
