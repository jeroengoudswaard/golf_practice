import '../models/club.dart';
import '../models/corridor.dart';
import '../models/drill.dart';
import '../models/practice_shot.dart';
import '../models/shot_shape.dart';
import '../services/practice_recommendations.dart';
import '../services/practice_service.dart';
import '../services/practice_stats.dart';
import '../services/sg_profile.dart';

enum AppTaal { nederlands, engels }

/// All UI text, Dutch and English. `_t(nl, en)` keeps both languages side
/// by side, so a missing translation stands out (same as gym_tracker).
class AppStrings {
  const AppStrings(this.taal, {this.yards = false});

  final AppTaal taal;

  /// Yards (off the green) and feet (on the green) instead of meters, as in
  /// strokes_gained. Everything is stored in meters; only display and input
  /// are converted.
  final bool yards;

  bool get nl => taal == AppTaal.nederlands;
  String _t(String nl, String en) => this.nl ? nl : en;

  // ── Numbers ─────────────────────────────────────────────────────────
  static const double _yd = 1.09361, _ft = 3.28084;

  /// Unit symbol: m, or yd / ft (on the green).
  String eenheid({bool green = false}) => !yards ? 'm' : (green ? 'ft' : 'yd');

  double naarDisplay(double m, {bool green = false}) =>
      !yards ? m : m * (green ? _ft : _yd);

  double naarMeters(double v, {bool green = false}) =>
      !yards ? v : v / (green ? _ft : _yd);

  /// The number only: "2,5" in meters, whole yards or feet otherwise.
  String afstandGetal(double m, {bool green = false}) =>
      yards ? '${naarDisplay(m, green: green).round()}' : getal(m);

  /// "72 m", "2,5 m" / "2.5 m": at most one decimal, no trailing ",0";
  /// "79 yd" or "8 ft" in yards mode.
  String meters(double m, {bool green = false}) =>
      '${afstandGetal(m, green: green)} ${eenheid(green: green)}';

  /// Typed text in the display unit → text in meters for the service.
  /// Text that is not a number is passed on unchanged (and refused there).
  String invoerNaarMeters(String tekst, {bool green = false}) {
    final v = double.tryParse(tekst.trim().replaceAll(',', '.'));
    if (v == null) return tekst;
    return '${naarMeters(v, green: green)}';
  }

  /// Target distances: on the green for putting drills.
  static bool doelOpGreen(Drill d) => d.area == PracticeArea.putting;

  /// Result and tolerance: on the green for distance-to-hole and putts.
  static bool uitslagOpGreen(Drill d) =>
      d.measurement == MeasurementType.proximity ||
      d.measurement == MeasurementType.make;

  String getal(double v, {int decimalen = 1}) {
    var txt = v.toStringAsFixed(decimalen);
    if (txt.contains('.')) {
      txt = txt.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
    }
    return nl ? txt.replaceAll('.', ',') : txt;
  }

  String procent(double share) => '${(share * 100).round()}%';

  /// "+1,2" / "−0,8" strokes per round.
  String sg(double v) =>
      '${v >= 0 ? '+' : '−'}${getal(v.abs(), decimalen: 1)}';

  String datum(DateTime d) {
    final l = d.toLocal();
    final maanden = nl
        ? const ['jan', 'feb', 'mrt', 'apr', 'mei', 'jun', 'jul', 'aug', 'sep', 'okt', 'nov', 'dec']
        : const ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return nl
        ? '${l.day} ${maanden[l.month - 1]} ${l.year}'
        : '${maanden[l.month - 1]} ${l.day}, ${l.year}';
  }

  /// "15 dec" / "Dec 15".
  String datumKort(DateTime d) {
    final lang = datum(d);
    return nl ? lang.substring(0, lang.lastIndexOf(' ')) : lang.substring(0, lang.indexOf(','));
  }

  /// "december 2026" / "December 2026".
  String maand(DateTime d) {
    final l = d.toLocal();
    const nlM = ['januari', 'februari', 'maart', 'april', 'mei', 'juni', 'juli', 'augustus', 'september', 'oktober', 'november', 'december'];
    const enM = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
    return '${(nl ? nlM : enM)[l.month - 1]} ${l.year}';
  }

  String tijd(DateTime d) {
    final l = d.toLocal();
    return '${l.hour}:${l.minute.toString().padLeft(2, '0')}';
  }

  /// "12 min", "1 u 5 min" / "1 h 5 min".
  String duur(Duration d) {
    final m = d.inMinutes;
    if (m < 60) return '${m < 1 ? 1 : m} min';
    final u = m ~/ 60, r = m % 60;
    final uur = _t('u', 'h');
    return r == 0 ? '$u $uur' : '$u $uur $r min';
  }

  String geleden(int dagen) {
    if (dagen <= 0) return _t('vandaag', 'today');
    if (dagen == 1) return _t('gisteren', 'yesterday');
    return _t('$dagen dagen geleden', '$dagen days ago');
  }

  // ── Navigation ──────────────────────────────────────────────────────
  String get appNaam => 'Shot Wizard';
  String get tabOefenen => _t('Oefenen', 'Practice');
  String get tabDrills => 'Drills';
  String get tabProgress => _t('Voortgang', 'Progress');
  String get tabMeer => _t('Meer', 'More');

  // ── General ─────────────────────────────────────────────────────────
  String get annuleren => _t('Annuleren', 'Cancel');
  String get opslaan => _t('Opslaan', 'Save');
  String get verwijderen => _t('Verwijderen', 'Delete');
  String get ongedaanMaken => _t('Ongedaan maken', 'Undo');
  String get klaar => _t('Klaar', 'Done');
  String get start => 'Start';
  String get alles => _t('Alles', 'All');
  String get bewerken => _t('Bewerken', 'Edit');
  String get laden => _t('Laden…', 'Loading…');
  String laadFout(Object e) => _t('Laden mislukt: $e', 'Loading failed: $e');
  String get opslaanMislukt =>
      _t('Opslaan mislukt. Probeer het opnieuw.', 'Could not save. Try again.');

  // ── Areas, drills, scoring ──────────────────────────────────────────
  String gebied(PracticeArea a) => switch (a) {
        PracticeArea.driver => 'Driver',
        PracticeArea.woods => _t('Houten', 'Woods and hybrids'),
        PracticeArea.longIrons => _t('Lange ijzers', 'Long irons'),
        PracticeArea.wedges => 'Wedges',
        PracticeArea.chipping => _t('Chippen', 'Chipping'),
        PracticeArea.putting => _t('Putten', 'Putting'),
      };

  static const Map<String, (String, String)> _drillNamen = {
    'driver_corridor': ('Driver: corridor', 'Driver corridor'),
    'driver_random': ('Driver op wisselende lengte', 'Driver random length'),
    'driver_shape_call': ('Driver: benoem de balvlucht', 'Driver: call the shape'),
    'driver_shape_ladder': ('Balvluchtladder', 'Driver shape ladder'),
    'driver_start_line': ('Startlijn', 'Driver start line'),
    'woods_corridor': ('Houten: corridor', 'Woods corridor'),
    'woods_carry': ('Houten: carryladder', 'Woods carry ladder'),
    'woods_target': ('Op doel', 'Woods to target'),
    'irons_carry': ('IJzers: carryladder', 'Irons carry ladder'),
    'irons_gate': ('IJzers: corridor', 'Irons corridor'),
    'irons_random': ('IJzers op wisselende lengte', 'Irons random length'),
    'irons_shape_call': ('IJzers: benoem de balvlucht', 'Irons: call the shape'),
    'wedge_random': ('Wedges van wisselende lengte', 'Wedges random length'),
    'wedge_ladder': ('Wedge-afstandsladder', 'Wedge ladder'),
    'wedge_three': ('Wedge naar vaste afstand', 'Wedge to a fixed distance'),
    'chip_25m': ('Chippen vanaf vaste afstand', 'Chip from a fixed distance'),
    'chip_landing': ('Chippen naar landingsplek', 'Chip to a landing spot'),
    'chip_slope': ('Chippen naar een hellende green', 'Chip to a sloping green'),
    'putt_lag': ('Lange putts', 'Lag putts'),
    'putt_pressure': ('Korte putts onder druk', 'Pressure putts'),
    'putt_random': ('Putts van wisselende lengte', 'Random putts'),
  };

  String drillNaam(Drill d) {
    if (d.name != null) return d.name!;
    final n = _drillNamen[d.id];
    if (n != null) return nl ? n.$1 : n.$2;
    return d.id.replaceAll('_', ' ');
  }

  bool heeftNaam(String id) => _drillNamen.containsKey(id);

  static const _uitleg = <String, (String, String)>{
    'driver_corridor': ('Kies een doel op de range en denk er een fairway omheen. Sla elke bal op dezelfde lijn. Het doel is je gemiddelde carry met de gekozen club.',
        'Pick a target on the range and imagine a fairway around it. Hit every ball on the same line. The target is your average carry with the chosen club.'),
    'driver_random': ('Elke slag een andere doelafstand, zoals op de baan. Denk een fairway rond elk doel.',
        'A different target distance every shot, like on the course. Imagine a fairway around each target.'),
    'driver_shape_call': ('De app roept per bal fade of draw, zoals op de baan. Leg een stok neer als startlijn en denk een fairway rond je doel. Raak = de bal buigt de geroepen kant op en eindigt in de fairway.',
        'The app calls fade or draw for every ball, like on the course. Lay down a stick as a start line and imagine a fairway around your target. Hit = the ball curves the way it was called and finishes in the fairway.'),
    'driver_shape_ladder': ('Van je grootste fade naar je grootste draw: max fade, fade, recht, draw, max draw, vier keer. Zo leer je je hele bereik. Raak = de bal buigt zo veel als geroepen en eindigt in de fairway.',
        'From your biggest fade to your biggest draw: max fade, fade, straight, draw, max draw, four times. This teaches your full range. Hit = the ball curves as much as called and finishes in the fairway.'),
    'irons_shape_call': ('De app roept per bal fade of draw. Kies een vlag als doel. Raak = de bal buigt de geroepen kant op en eindigt bij het doel.',
        'The app calls fade or draw for every ball. Pick a flag as your target. Hit = the ball curves the way it was called and finishes at the target.'),
    'driver_start_line': ('Leg een club of stok neer als startlijn. Raak = de bal start op die lijn.',
        'Lay down a club or stick as a start line. Hit = the ball starts on that line.'),
    'woods_corridor': ('Hout of hybride naar een doel met een fairway eromheen. Het doel is je gemiddelde carry met de gekozen club.',
        'Wood or hybrid to a target with a fairway around it. The target is your average carry with the chosen club.'),
    'woods_carry': ('Hout of hybride op een ladder: de doelafstand loopt op en weer af. Vul de carry in.',
        'Wood or hybrid on a ladder: the target goes up and back down. Enter the carry.'),
    'woods_target': ('Eén vast doel met hout of hybride. Raak = binnen de marge van het doel.',
        'One fixed target with a wood or hybrid. Hit = within the tolerance of the target.'),
    'irons_carry': ('Lange ijzers op een ladder: de doelafstand loopt op en weer af. Vul de carry in.',
        'Long irons on a ladder: the target goes up and back down. Enter the carry.'),
    'irons_gate': ('Kies een doel op de range en denk er een corridor omheen. Raak = de bal eindigt in de corridor. Het doel is je gemiddelde carry met de gekozen club.',
        'Pick a target on the range and picture a corridor around it. Hit = the ball finishes inside the corridor. The target is your average carry with the chosen club.'),
    'irons_random': ('Lange ijzers naar een wisselend doel. Vul de carry in.',
        'Long irons to a changing target. Enter the carry.'),
    'wedge_random': ('Wedges naar een wisselend doel, van kort tot vol. Vul de carry in.',
        'Wedges to a changing target, from short to full. Enter the carry.'),
    'wedge_ladder': ('Wedges op een ladder: van kort naar vol en weer terug. Vul de carry in.',
        'Wedges on a ladder: from short to full and back. Enter the carry.'),
    'wedge_three': ('Kies één afstand en sla elke wedge daarheen. De afstand stel je hieronder in.',
        'Pick one distance and hit every wedge to it. Set the distance below.'),
    'chip_25m': ('Chip steeds vanaf dezelfde plek naar dezelfde hole. Tik aan hoe ver de bal van de hole stopt.',
        'Chip from the same spot to the same hole every time. Tap how far from the hole the ball stops.'),
    'chip_landing': ('Chip naar wisselende holes. Kies eerst waar de bal moet landen; tik daarna aan hoe ver hij van de hole stopt.',
        'Chip to changing holes. First pick where the ball should land; then tap how far from the hole it stops.'),
    'chip_slope': ('Kies een hole op een helling van de green, bergop of bergaf. Chip ernaartoe en tik aan hoe ver de bal van de hole stopt.',
        'Pick a hole on a slope of the green, uphill or downhill. Chip to it and tap how far from the hole the ball stops.'),
    'putt_lag': ('Lange putts, steeds iets langer en dan weer korter. Tik aan hoe ver de bal van de hole stopt.',
        'Long putts, a bit longer each time and then shorter again. Tap how far from the hole the ball stops.'),
    'putt_pressure': ('Korte putts die erin moeten, elke keer vanaf een andere plek rond de hole.',
        'Short putts you must hole, from a different spot around the hole each time.'),
    'putt_random': ('Putts vanaf wisselende afstand. Tik aan hoe ver de bal van de hole stopt.',
        'Putts from changing distances. Tap how far from the hole the ball stops.'),
  };

  /// What you set up and do, in one or two sentences. Null for own drills.
  String? drillUitleg(Drill d) {
    final u = _uitleg[d.id];
    return u == null ? null : (nl ? u.$1 : u.$2);
  }

  String get vasteAfstand => _t('Afstand', 'Distance');
  String get standaardAfstand => _t('Standaard', 'Default');
  String vasteAfstandUitleg(Drill d) => _t(
      'De afstand naar je doel (${eenheid(green: doelOpGreen(d))}).',
      'The distance to your target (${eenheid(green: doelOpGreen(d))}).');

  String meetwijze(MeasurementType m) => switch (m) {
        MeasurementType.carry => 'Carry',
        MeasurementType.proximity => _t('Afstand tot de hole', 'Distance to hole'),
        MeasurementType.success => _t('Raak of mis', 'Hit or miss'),
        MeasurementType.make => _t('Erin of mis', 'Made or missed'),
      };

/// Target mode of a drill: for shape drills the shape mode.
  String drillModus(Drill d) => !d.shape
      ? doelModus(d.mode)
      : (d.mode == TargetMode.ladder
          ? _t('Vormladder', 'Shape ladder')
          : _t('Wisselende vorm', 'Random shape'));

  String doelModus(TargetMode m) => switch (m) {
        TargetMode.random => _t('Wisselend doel', 'Random target'),
        TargetMode.ladder => 'Ladder',
        TargetMode.fixed => _t('Vast doel', 'Fixed target'),
      };

  /// "30–110 m · 30 slagen".
  String drillMeta(Drill d) {
    if (d.shape) {
      final vormen = d.mode == TargetMode.ladder
          ? 'Max fade → max draw'
          : 'Fade / draw';
      return '$vormen · ${slagen(d.maxShots)}';
    }
    if (Corridor.appliesTo(d)) {
      return '${_t('Doel per club', 'Target per club')} · ${slagen(d.maxShots)}';
    }
    final g = doelOpGreen(d);
    final afstand = d.minDistance == d.maxDistance
        ? meters(d.minDistance, green: g)
        : '${afstandGetal(d.minDistance, green: g)}–${meters(d.maxDistance, green: g)}';
    return '$afstand · ${slagen(d.maxShots)}';
  }

  String slagen(int n) => n == 1 ? _t('1 slag', '1 shot') : _t('$n slagen', '$n shots');
  String sessies(int n) =>
      n == 1 ? _t('1 sessie', '1 session') : _t('$n sessies', '$n sessions');

  /// The corridor for [clubId] in a corridor drill, under the target.
  String corridorRegel(String clubId) {
    final w = meters(Corridor.halfWidth(clubId));
    return _t('Raak = binnen $w links of rechts van je doellijn (${club(clubId)})',
        'Hit = within $w left or right of your target line (${club(clubId)})');
  }

  /// The scoring rule in one sentence.
  String regel(Drill d) {
    if (Corridor.appliesTo(d)) {
      String w(String id) => meters(Corridor.halfWidth(id));
      return _t(
          'Raak als de bal in de corridor eindigt. Die is smaller bij kortere clubs: ${w('D')} links of rechts met de driver, ${w('4i')} met een 4-ijzer, ${w('7i')} met een 7-ijzer, ${w('PW')} met een PW. Tik Raak of Mis na elke slag.',
          'Hit when the ball finishes inside the corridor. It is narrower for shorter clubs: ${w('D')} left or right with the driver, ${w('4i')} with a 4 iron, ${w('7i')} with a 7 iron, ${w('PW')} with a PW. Tap Hit or Miss after each shot.');
    }
    if (d.shape) {
      return _t(
          'Raak als de bal buigt zoals geroepen en op je doel eindigt. Bij mis: tik wat er gebeurde.',
          'Hit when the ball curves as called and finishes on target. On a miss: tap what happened.');
    }
    final tol = meters(d.tolerance, green: uitslagOpGreen(d));
    return switch (d.measurement) {
      MeasurementType.carry => _t('Raak als de carry binnen $tol van het doel is.',
          'Success when the carry is within $tol of the target.'),
      MeasurementType.proximity => _t('Raak als de bal binnen $tol van de hole ligt.',
          'Success when the ball stops within $tol of the hole.'),
      MeasurementType.success => _t('Tik Raak of Mis na elke slag.',
          'Tap Hit or Miss after each shot.'),
      MeasurementType.make => _t('Tik Erin of Mis na elke putt.',
          'Tap Made or Missed after each putt.'),
    };
  }

  String club(String id) {
    switch (id) {
      case 'D':
        return 'Driver';
      case '3W':
      case '5W':
      case '7W':
        return _t('${id[0]}-hout', '${id[0]} wood');
      case '2H':
      case '3H':
      case '4H':
      case '5H':
        return '${id[0]}-hybrid';
      case 'PW':
      case 'GW':
      case 'SW':
      case 'LW':
        return id;
      case 'P':
        return 'Putter';
      default:
        return GolfClubs.valid(id) ? _t('${id[0]}-ijzer', '${id[0]} iron') : id;
    }
  }

  String clubGroep(String key) => switch (key) {
        'Driver and woods' => _t('Driver en hout', 'Driver and woods'),
        'Hybrids' => _t('Hybrides', 'Hybrids'),
        'Irons' => _t('IJzers', 'Irons'),
        'Wedges' => 'Wedges',
        'Putter' => 'Putter',
        _ => key,
      };

  String contact(Contact c) => switch (c) {
        Contact.clean => _t('Schoon', 'Clean'),
        Contact.fat => _t('Vet', 'Fat'),
        Contact.thin => _t('Dun', 'Thin'),
        Contact.heel => _t('Hiel', 'Heel'),
        Contact.other => _t('Anders', 'Other'),
      };

  // ── Practice tab ────────────────────────────────────────────────────
  String get volgendeOefening => _t('Volgende oefening', 'Next drill');
  String get ookGoed => _t('Ook goed om te doen', 'Also worth doing');
  String get alleDrills => _t('Alle drills', 'All drills');
  String get recenteSessies => _t('Recente sessies', 'Recent sessions');
  String get alleSessies => _t('Alle sessies', 'All sessions');
  String? weekRegel(int dezeWeek, int wekenOpRij) {
    if (dezeWeek == 0 && wekenOpRij < 2) return null;
    final deel1 = _t('${sessies(dezeWeek)} deze week', '${sessies(dezeWeek)} this week');
    if (wekenOpRij < 2) return deel1;
    return '$deel1 · ${_t('$wekenOpRij weken op rij', '$wekenOpRij weeks in a row')}';
  }

  String reden(PracticeRecommendation r) => switch (r.kind) {
        RecommendationKind.baseline => _t('Basis opbouwen', 'Build a baseline'),
        RecommendationKind.measure => _t('Meet je resultaten', 'Measure your results'),
        RecommendationKind.belowGoal => _t('Onder je doel', 'Below your goal'),
        RecommendationKind.notRecent => _t('Al even niet gedaan', 'Not practised recently'),
        RecommendationKind.maintain => _t('Bijhouden', 'Keep it sharp'),
      };

  String bewijs(PracticeRecommendation r) {
    final delen = <String>[];
    switch (r.kind) {
      case RecommendationKind.baseline:
        delen.add(r.shots == 0
            ? _t('Nog niet geoefend', 'Not practised yet')
            : _t('Nog ${slagen(r.missingShots)} nodig voor een oordeel',
                '${slagen(r.missingShots)} more needed for a verdict'));
      case RecommendationKind.measure:
        delen.add(_t('Pas ${r.measuredShots} gemeten; vul afstanden in',
            'Only ${r.measuredShots} measured; enter distances'));
      case RecommendationKind.belowGoal:
      case RecommendationKind.notRecent:
      case RecommendationKind.maintain:
        final p = r.progress;
        if (p != null) delen.add('${metriek(p)} · ${doelTekst(p)}');
        if (r.daysSincePractice != null) delen.add(geleden(r.daysSincePractice!));
    }
    final sgv = r.sgPerRound;
    if (sgv != null) {
      delen.add(_t('op de baan ${sg(sgv)} per ronde', 'on the course ${sg(sgv)} per round'));
    }
    return delen.join(' · ');
  }

  // ── Session ─────────────────────────────────────────────────────────
  String get doel => _t('Doel', 'Target');
  String slagVan(int nr, int max) => _t('Slag $nr van $max', 'Shot $nr of $max');
  String marge(double tol) => '± ${meters(tol)}';
  String binnen(double tol) => _t('binnen ${meters(tol, green: true)} van de hole',
      'within ${meters(tol, green: true)} of the hole');
  String get clubLabel => 'Club';
  String get meerClubs => _t('meer…', 'more…');
  String tasTeller(int n) => _t('$n van max. 14 clubs geselecteerd', '$n of max. 14 clubs selected');
  String get contactLabel => _t('Contact (optioneel)', 'Contact (optional)');
  String get carryVraag =>
      _t('Hoe ver vloog hij? (${eenheid()})', 'How far did it carry? (${eenheid()})');
  String get restVraag => _t('Hoe ver van de hole? (${eenheid(green: true)})',
      'How far from the hole? (${eenheid(green: true)})');
  String get slagOpslaan => _t('Slag opslaan', 'Save shot');
  String get raak => _t('Raak', 'Hit');
  String get mis => _t('Mis', 'Miss');
  String get erin => _t('Erin', 'Made');
  String get limietBereikt =>
      _t('Alle slagen gedaan. Rond de sessie af.', 'All shots done. Finish the session.');
  String get afronden => _t('Afronden', 'Finish');
  String get afbreken => _t('Sessie afbreken', 'Abandon session');
  String get afbrekenVraag => _t('Sessie afbreken?', 'Abandon session?');
  String get afbrekenUitleg => _t('De slagen van deze sessie worden niet bewaard.',
      'The shots of this session will not be kept.');
  String get slagen0 => _t('Nog geen slagen. Sla je eerste bal!', 'No shots yet. Hit your first ball!');
  String get slagenKop => _t('Slagen', 'Shots');
  String get slagVerwijderd => _t('Slag verwijderd', 'Shot deleted');
  String get slagWijzigen => _t('Slag wijzigen', 'Edit shot');
  String get eersteSessieKlaar => _t('Eerst de lopende sessie afronden', 'Finish the current session first');
  String raakVan(int raak, int totaal) => _t('$raak van $totaal raak', '$raak of $totaal hits');

  /// Short result of one shot: "71 m (+1)", "Raak", "1,5 m".
  String slagUitslag(Drill d, PracticeShot s) {
    final m = s.measuredMeters;
    if (d.measurement == MeasurementType.carry && m != null) {
      final verschil = m - s.targetMeters;
      final teken = verschil >= 0 ? '+' : '−';
      return '${meters(m)} ($teken${afstandGetal(verschil.abs())})';
    }
    if (m != null) return meters(m, green: uitslagOpGreen(d));
    if (s.shape != null && s.success != true && s.shapeMiss != null) {
      return '$mis · ${vormMis(s.shapeMiss!)}';
    }
    if (d.measurement == MeasurementType.make) return s.success == true ? erin : mis;
    return s.success == true ? raak : mis;
  }

  // ── Shape drills ────────────────────────────────────────────────────
  String vorm(ShotShape v) => switch (v) {
        ShotShape.maxFade => 'Max fade',
        ShotShape.fade => 'Fade',
        ShotShape.straight => _t('Recht', 'Straight'),
        ShotShape.draw => 'Draw',
        ShotShape.maxDraw => 'Max draw',
      };

  /// One line under the called shape.
  String vormHint(ShotShape v) => switch (v) {
        ShotShape.maxFade || ShotShape.maxDraw => _t(
            'Zo veel mogelijk bocht, eindig op je doel',
            'As much curve as you can, finish on target'),
        ShotShape.fade || ShotShape.draw => _t(
            'Kleine bocht, eindig op je doel', 'A small curve, finish on target'),
        ShotShape.straight => _t('Geen bocht', 'No curve'),
      };

  String vormMis(ShapeMiss m) => switch (m) {
        ShapeMiss.wrongWay => _t('Verkeerde kant', 'Wrong way'),
        ShapeMiss.tooLittle => _t('Te weinig bocht', 'Too little'),
        ShapeMiss.tooMuch => _t('Te veel bocht', 'Too much'),
      };

  String get vormKop => _t('Volgende bal', 'Next ball');
  String get wasMisVraag => _t('Mis? Wat gebeurde er:', 'Missed? What happened:');
  String get perVormKop => _t('Per vorm', 'By shape');
  String vaakstMis(ShapeMiss m) =>
      _t('Meestal: ${vormMis(m).toLowerCase()}', 'Most often: ${vormMis(m).toLowerCase()}');

  // ── Handicap and levels ─────────────────────────────────────────────
  String get handicapLabel => 'Handicap';

  /// "14,2", or "+2" for a plus handicap (stored as -2).
  String hcp(double h) =>
      h < 0 ? '+${getal(-h)}' : getal(h);

  String handicapUitleg(double h, HandicapSource bron) => switch (bron) {
        HandicapSource.strokesGained =>
          _t('${hcp(h)} · uit strokes_gained', '${hcp(h)} · from strokes_gained'),
        HandicapSource.latestRound => _t(
            '${hcp(h)} · uit je laatste strokes_gained-ronde',
            '${hcp(h)} · from your latest strokes_gained round'),
        HandicapSource.manual => hcp(h),
        HandicapSource.assumed => _t('Niet ingevuld · we gaan uit van ${hcp(h)}',
            'Not set · assuming ${hcp(h)}'),
      };
  String get handicapVraag => _t('Je handicap', 'Your handicap');
  String get handicapHint => _t('Bijv. 14,2 of +1', 'E.g. 14.2 or +1');
  String get handicapDialoogUitleg => _t(
      'Je doelen en sterren per drill hangen van je handicap af. Ben je ingelogd, dan geldt de handicap die strokes_gained uitrekent, tenzij "Zelf handicap kiezen" aan staat.',
      'Your targets and stars per drill depend on your handicap. When you are signed in, the handicap strokes_gained calculates applies, unless "Choose my own handicap" is on.');
  String get handicapZelfLabel =>
      _t('Zelf handicap kiezen', 'Choose my own handicap');
  String get handicapZelfUitleg => _t(
      'Gebruik je eigen handicap in plaats van die uit strokes_gained.',
      'Use your own handicap instead of the one from strokes_gained.');
  String get wissen => _t('Wissen', 'Clear');
  String get hcpInvullenHint => _t(
      'Vul je handicap in onder Meer voor doelen op jouw niveau.',
      'Set your handicap in More for targets at your level.');

  /// "★★☆".
  String sterren(int n) => '${'★' * n}${'☆' * (3 - n)}';

  /// A level target in the drill's own unit: "66%" or "1,2 m".
  String niveauWaarde(Drill d, double v) => d.isMeasured
      ? meters(v, green: uitslagOpGreen(d))
      : '${(v * 100).round()}%';

  /// "★ 50% · ★★ 58% · ★★★ 66%". Non-breaking spaces keep each level on
  /// one line.
  String niveauRij(Drill d, List<double> t) => [
        for (var i = 0; i < t.length; i++)
          '${'★' * (i + 1)}\u00a0${niveauWaarde(d, t[i]).replaceAll(' ', '\u00a0')}',
      ].join(' · ');

  String niveausVoor(double h) =>
      _t('Niveaus voor HCP ${hcp(h)}', 'Levels for HCP ${hcp(h)}');

  String volgendNiveau(Drill d, int sterren, double doel, double h) =>
      sterren >= 3
          ? _t('Hoogste niveau voor HCP ${hcp(h)}', 'Top level for HCP ${hcp(h)}')
          : _t('Volgende: ${'★' * (sterren + 1)} bij ${niveauWaarde(d, doel)} (HCP ${hcp(h)})',
              'Next: ${'★' * (sterren + 1)} at ${niveauWaarde(d, doel)} (HCP ${hcp(h)})');

  String nieuwNiveau(int n) =>
      _t('Nieuw niveau: ${sterren(n)}', 'New level: ${sterren(n)}');

  static const _teMakkelijk = <String, (String, String)>{
    'driver_corridor': ('Maak de corridor half zo breed.', 'Make the corridor half as wide.'),
    'driver_shape_call': ('Roep de vorm pas als je al bij de bal staat.', 'Call the shape only once you stand over the ball.'),
    'driver_shape_ladder': ('Wissel elke bal van club: driver, hout, ijzer.', 'Change club every ball: driver, wood, iron.'),
    'driver_start_line': ('Zet een poort van twee stokken op 2 m voor de bal.', 'Put a gate of two sticks 2 m in front of the ball.'),
    'woods_corridor': ('Sla vanaf de grond in plaats van van een tee.', 'Hit off the ground instead of off a tee.'),
    'woods_target': ('Kies een kleiner doel, zoals één vlag.', 'Pick a smaller target, such as one flag.'),
    'woods_carry': ('Sla elke bal met een andere club op dezelfde afstand.', 'Hit every ball with a different club to the same distance.'),
    'irons_gate': ('Maak de corridor half zo breed.', 'Make the corridor half as wide.'),
    'irons_shape_call': ('Sla ook een hoge en een lage bal: vier vormen in plaats van twee.', 'Add a high and a low ball: four shapes instead of two.'),
    'irons_carry': ('Sla elke trede met één club minder.', 'Hit every step with one club less.'),
    'wedge_random': ('Gebruik één wedge voor alle afstanden.', 'Use one wedge for every distance.'),
    'wedge_ladder': ('Ga in stappen van 5 m in plaats van 10.', 'Use steps of 5 m instead of 10.'),
    'wedge_three': ('Leg een handdoek neer als landingsplek.', 'Put down a towel as your landing spot.'),
    'chip_25m': ('Chip uit het rough of van een kale lie.', 'Chip from the rough or a bare lie.'),
    'chip_landing': ('Kies een landingsplek die maar een handdoek groot is.', 'Pick a landing spot no bigger than a towel.'),
    'chip_slope': ('Chip bergaf naar een hole met break.', 'Chip downhill to a hole with break.'),
    'putt_lag': ('Leg een tee 30 cm achter de hole: langer mag niet.', 'Put a tee 30 cm behind the hole: longer is not allowed.'),
    'putt_pressure': ('Begin opnieuw na elke mis.', 'Start again after every miss.'),
    'putt_random': ('Kies een hole met veel break.', 'Pick a hole with plenty of break.'),
  };

  /// One way to make a built-in drill harder. Null for own drills.
  String? teMakkelijk(Drill d) {
    final t = _teMakkelijk[d.id];
    return t == null ? null : _t('Te makkelijk? ${t.$1}', 'Too easy? ${t.$2}');
  }

  // ── Backup ──────────────────────────────────────────────────────────
  String get backupKop => _t('Back-up', 'Backup');
  String get backupMaken => _t('Back-up maken', 'Make a backup');
  String get backupMakenUitleg => _t(
      'Al je sessies, drills en instellingen in één bestand bewaren',
      'Save all your sessions, drills and settings in one file');
  String get backupTerugzetten => _t('Back-up terugzetten', 'Restore a backup');
  String get backupTerugzettenUitleg => _t(
      'Sessies en instellingen uit een back-upbestand laden',
      'Load sessions and settings from a backup file');
  String get backupWaarschuwing => _t(
      'Je bent zelf verantwoordelijk voor je back-ups. Maak er regelmatig een via Meer.',
      'You are responsible for your own backups. Make one regularly via More.');
  String backupOpgeslagenIn(String map) => _t(
      'Back-up opgeslagen in $map', 'Backup saved to $map');
  String get backupMislukt => _t('Back-up maken mislukt', 'Making a backup failed');
  String get bestandkiezerNiet =>
      _t('Bestandskiezer niet beschikbaar', 'File picker unavailable');
  String get bestandLezenMislukt => _t('Bestand lezen mislukt', 'Could not read file');
  String get ongeldigBestand => _t('Ongeldig bestand — er is niets gewijzigd',
      'Invalid file — nothing was changed');
  String terugzettenUitleg(int inBestand, int overgeslagen, int huidig) => _t(
      'Het bestand bevat ${sessies(inBestand)}${overgeslagen > 0 ? ' ($overgeslagen onleesbaar, overgeslagen)' : ''}. '
          'Je hebt nu ${sessies(huidig)}.\n\n'
          'Samenvoegen: alles uit beide; je huidige instellingen blijven.\n'
          'Vervangen: alleen wat in het bestand staat, ook de instellingen.',
      'The file holds ${sessies(inBestand)}${overgeslagen > 0 ? ' ($overgeslagen unreadable, skipped)' : ''}. '
          'You now have ${sessies(huidig)}.\n\n'
          'Merge: everything from both; your current settings stay.\n'
          'Replace: only what is in the file, settings included.');
  String get samenvoegen => _t('Samenvoegen', 'Merge');
  String get vervangen => _t('Vervangen', 'Replace');
  String get backupTeruggezet => _t('Back-up teruggezet', 'Backup restored');
  String get terugzettenMislukt =>
      _t('Terugzetten mislukt — er is niets gewijzigd', 'Restore failed — nothing was changed');

  // ── Summary / history ───────────────────────────────────────────────
  String get sessieKlaar => _t('Sessie klaar', 'Session done');
  String get geschiedenis => _t('Geschiedenis', 'History');
  String get geenSessies => _t('Nog geen sessies', 'No sessions yet');
  String get geenSessiesUitleg => _t('Afgeronde sessies verschijnen hier.',
      'Finished sessions show up here.');
  String get sessieVerwijderd => _t('Sessie verwijderd', 'Session deleted');
  String get sessieVerwijderen => _t('Sessie verwijderen', 'Delete session');
  String get lopend => _t('Loopt nog', 'In progress');
  String get resultaat => _t('Resultaat', 'Result');
  String get gemiddeldeRest => _t('Gemiddeld van de hole', 'Average from the hole');
  String get gemiddeldeAfwijking => _t('Gemiddelde afwijking', 'Average miss');
  String get perClubKop => _t('Per club', 'By club');
  String get trefkans => _t('Raak', 'Hits');
  String get duurLabel => _t('Duur', 'Duration');
  String get mishits => _t('Mishits', 'Mishits');

  // ── Progress ────────────────────────────────────────────────────────
  String get consistentie => _t('Consistentie', 'Consistency');
  String get sessies30 => _t('Sessies (30 d)', 'Sessions (30 d)');
  String get slagen30 => _t('Slagen (30 d)', 'Shots (30 d)');
  String get wekenOpRij => _t('Weken op rij', 'Weeks in a row');
  String get laatste12Weken => _t('Laatste 12 weken', 'Last 12 weeks');
  String get eerstAanWerken => _t('Eerst aan werken', 'Work on this first');
  String get oefenDit => _t('Oefen dit', 'Practise this');
  String get perDrill => _t('Per drill', 'Per drill');
  String get alleOpDoel => _t('Alles wat gemeten is zit op doel', 'Everything measured is at goal');
  String get alleOpDoelUitleg => _t('Blijf oefenen, of probeer een drill die je nog niet deed.',
      'Keep practising, or try a drill you have not done yet.');
  String get teWeinigData => _t('Nog te weinig data', 'Not enough data yet');
  String get teWeinigDataUitleg => _t(
      'Een drill wordt beoordeeld vanaf ${slagen(12)} (met afstanden waar gevraagd).',
      'A drill is judged from ${slagen(12)} (with distances where asked).');
  String get geenData => _t('Nog geen afgeronde sessies', 'No finished sessions yet');
  String get geenDataUitleg => _t('Rond een sessie af om je voortgang te zien.',
      'Finish a session to see your progress.');
  String get opDeBaan => _t('Op de baan', 'On the course');
  String opDeBaanUitleg(int rondes) => _t(
      'Strokes gained per ronde, laatste $rondes rondes uit strokes_gained.',
      'Strokes gained per round, last $rondes rounds from strokes_gained.');
  String sgCategorie(SgCategory c) => switch (c) {
        SgCategory.offTee => _t('Afslagen', 'Off the tee'),
        SgCategory.approach => _t('Benadering', 'Approach'),
        SgCategory.shortGame => _t('Kort spel', 'Short game'),
        SgCategory.putting => _t('Putten', 'Putting'),
      };
  String get perSessie => _t('Per sessie', 'Per session');
  String get eenPunt => _t('Na twee sessies verschijnt hier een grafiek.',
      'A chart appears here after two sessions.');

  String metriek(GoalProgress p) => switch (p.kind) {
        GoalKind.leave => _t('Gem. ${meters(p.value, green: true)} van de hole',
            'Avg ${meters(p.value, green: true)} from the hole'),
        GoalKind.carryError => _t('Gem. ${meters(p.value)} naast', 'Avg ${meters(p.value)} off'),
        GoalKind.success => _t('${procent(p.value)} raak', '${procent(p.value)} hits'),
      };

  String doelTekst(GoalProgress p) => switch (p.kind) {
        GoalKind.leave || GoalKind.carryError => _t(
            'doel ${meters(p.target, green: p.kind == GoalKind.leave)} of minder',
            'goal ${meters(p.target, green: p.kind == GoalKind.leave)} or less'),
        GoalKind.success => _t('doel ${procent(p.target)}', 'goal ${procent(p.target)}'),
      };

  String trend(Trend t) => switch (t) {
        Trend.improving => _t('Beter', 'Improving'),
        Trend.stable => _t('Stabiel', 'Stable'),
        Trend.declining => _t('Minder', 'Declining'),
        Trend.insufficient => _t('Nog geen trend', 'No trend yet'),
      };

  String trendDetail(TrendResult t, {bool green = false}) {
    final a = t.previous, b = t.recent;
    if (a == null || b == null) {
      return t.neverPractised
          ? _t('Nog niet geoefend', 'Not practised yet')
          : _t('Twee blokken van 12+ slagen nodig', 'Needs two blocks of 12+ shots');
    }
    return t.measured
        ? '${afstandGetal(a, green: green)} → ${meters(b, green: green)}'
        : '${procent(a)} → ${procent(b)}';
  }

  /// Short status when there is no goal verdict yet.
  String nogTeWeinig(int shots) => shots == 0
      ? _t('Nog niet geoefend', 'Not practised yet')
      : _t('${slagen(shots)}, oordeel vanaf 12', '${slagen(shots)}, verdict from 12');

  // ── Drills tab ──────────────────────────────────────────────────────
  String get nieuweDrill => _t('Nieuwe drill', 'New drill');
  String get eigenDrill => _t('Eigen drill', 'Own drill');
  String get drillBewerken => _t('Drill bewerken', 'Edit drill');
  String get drillVerwijderen => _t('Drill verwijderen?', 'Delete drill?');
  String get drillVerwijderenUitleg => _t(
      'Je sessies met deze drill blijven bewaard.',
      'Your sessions with this drill are kept.');
  String get naam => _t('Naam', 'Name');
  String get gebiedLabel => _t('Gebied', 'Area');
  String get meetwijzeLabel => _t('Meten', 'Measure');
  String get doelLabel => _t('Doelafstand', 'Target distance');
  String vanAf({bool green = false}) =>
      _t('Van (${eenheid(green: green)})', 'From (${eenheid(green: green)})');
  String totAan({bool green = false}) =>
      _t('Tot (${eenheid(green: green)})', 'To (${eenheid(green: green)})');
  String margeLabel({bool green = false}) =>
      _t('Marge (${eenheid(green: green)})', 'Tolerance (${eenheid(green: green)})');
  String get aantalSlagen => _t('Slagen per sessie', 'Shots per session');
  String get naamVerplicht => _t('Geef de drill een naam', 'Give the drill a name');
  String get ongeldigeDrill => _t(
      'Controleer de afstanden: "tot" niet kleiner dan "van", marge groter dan 0, 1–200 slagen.',
      'Check the distances: "to" not below "from", tolerance above 0, 1–200 shots.');
  String get mijnDoel => _t('Mijn doel', 'My goal');
  String get standaardDoel => _t('Standaard', 'Default');
  String doelUitleg(Drill d) => d.isMeasured
      ? _t('Gemiddelde afstand (${eenheid(green: uitslagOpGreen(d))}) die je wilt halen.',
          'Average distance (${eenheid(green: uitslagOpGreen(d))}) you want to reach.')
      : _t('Percentage raak dat je wilt halen.', 'Share of hits you want to reach.');
  String get ongeldigDoel => _t('Vul een getal groter dan 0 in', 'Enter a number above 0');
  String get jouwCijfers => _t('Jouw cijfers', 'Your numbers');
  String get regelKop => _t('Zo werkt het', 'How it works');

  // ── More tab ────────────────────────────────────────────────────────
  String get mijnTas => _t('Mijn tas', 'My bag');
  String tasUitleg(int n) => _t(
      '$n clubs. Zelfde club-codes als strokes_gained; stel de tas in beide apps in.',
      '$n clubs. Same club codes as strokes_gained; set the bag in both apps.');
  String get minstensEenClub => _t('Houd minstens één club in je tas', 'Keep at least one club in your bag');
  String get weergave => _t('Weergave', 'Display');
  String get eenhedenLabel => _t('Eenheden', 'Units');
  String get thema => _t('Thema', 'Theme');
  String get licht => _t('Licht', 'Light');
  String get donker => _t('Donker', 'Dark');
  String get systeem => _t('Systeem', 'System');
  String get taalLabel => _t('Taal', 'Language');
  String get opslagKop => _t('Opslag en sync', 'Storage and sync');
  String get lokaal => _t('Alleen op dit apparaat', 'This device only');
  String get lokaalUitleg => _t('Niets gaat de cloud in.', 'Nothing goes to the cloud.');
  String get googleCloud => _t('Google-account (cloud)', 'Google account (cloud)');
  String get googleUitleg => _t(
      'Sessies worden bewaard in je Google-account en gekoppeld aan strokes_gained.',
      'Sessions are kept in your Google account and linked to strokes_gained.');
  String get cloudNietBeschikbaar => _t('Cloud is op dit platform niet beschikbaar.',
      'Cloud is not available on this platform.');
  String get nuSynchroniseren => _t('Nu synchroniseren', 'Sync now');
  String laatsteSync(DateTime? d) => d == null
      ? _t('Nog niet gesynchroniseerd', 'Not synced yet')
      : _t('Laatst: ${datum(d)} ${tijd(d)}', 'Last: ${datum(d)} ${tijd(d)}');
  String get syncKlaar => _t('Gesynchroniseerd', 'Synced');
  String get syncBezig => _t('Er loopt al een synchronisatie', 'A sync is already running');
  String get syncMislukt => _t('Synchroniseren mislukt', 'Sync failed');
  String get opslagNietGewijzigd => _t('Opslag niet gewijzigd', 'Storage not changed');
  String get over => _t('Over', 'About');
  String versie(String v) => _t('Versie $v', 'Version $v');
}
