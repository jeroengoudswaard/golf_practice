import 'package:flutter/material.dart';

/// Kleurenpalet: dezelfde opzet als gym_tracker en strokes_gained
/// (licht/donker-helpers met één bool), met het eigen paarse accent van
/// Shot Wizard op koel leisteen-grijs.
class AppKleuren {
  AppKleuren._();

  // ─── DONKERE MODUS ───────────────────────────────────────
  static const donkerAchtergrond1 = Color(0xFF0F1216);
  static const donkerAchtergrond2 = Color(0xFF151A20);
  static const donkerKaart = Color(0xFF1B2129);
  static const donkerKaartRand = Color(0xFF2A323D);
  static const donkerKaart2 = Color(0xFF222A34);
  static const donkerTekst = Color(0xFFF3F5F7);
  static const donkerTekstZacht = Color(0xFFB4BEC9);
  static const donkerTekstMos = Color(0xFF6F7B88);
  static const donkerAccent = Color(0xFFB39DFF);
  static const donkerAccent2 = Color(0xFFD0BFFF);
  static const donkerInfo = Color(0xFF5CB8FF);
  static const donkerSucces = Color(0xFF4ADE80);
  static const donkerGevaar = Color(0xFFFF6B6B);

  // ─── LICHTE MODUS ────────────────────────────────────────
  static const lichtAchtergrond1 = Color(0xFFF3F4F6);
  static const lichtAchtergrond2 = Color(0xFFECEEF1);
  static const lichtKaart = Color(0xFFFFFFFF);
  static const lichtKaartRand = Color(0xFFE1E5EA);
  static const lichtKaart2 = Color(0xFFF1F3F6);
  static const lichtTekst = Color(0xFF161B22);
  static const lichtTekstZacht = Color(0xFF424C58);
  static const lichtTekstMos = Color(0xFF7A8592);
  static const lichtAccent = Color(0xFF7650C8);
  static const lichtAccent2 = Color(0xFF9370DB);
  static const lichtInfo = Color(0xFF0B7FD1);
  static const lichtSucces = Color(0xFF16A34A);
  static const lichtGevaar = Color(0xFFDC2626);

  static const goud = Color(0xFFF5B301); // records / mijlpalen

  // ─── HELPERS ─────────────────────────────────────────────
  static Color achtergrond1(bool d) => d ? donkerAchtergrond1 : lichtAchtergrond1;
  static Color achtergrond2(bool d) => d ? donkerAchtergrond2 : lichtAchtergrond2;
  static Color kaart(bool d) => d ? donkerKaart : lichtKaart;
  static Color kaartRand(bool d) => d ? donkerKaartRand : lichtKaartRand;
  static Color kaart2(bool d) => d ? donkerKaart2 : lichtKaart2;
  static Color tekst(bool d) => d ? donkerTekst : lichtTekst;
  static Color tekstZacht(bool d) => d ? donkerTekstZacht : lichtTekstZacht;
  static Color tekstMos(bool d) => d ? donkerTekstMos : lichtTekstMos;
  static Color accent(bool d) => d ? donkerAccent : lichtAccent;
  static Color accent2(bool d) => d ? donkerAccent2 : lichtAccent2;
  static Color info(bool d) => d ? donkerInfo : lichtInfo;
  static Color succes(bool d) => d ? donkerSucces : lichtSucces;
  static Color gevaar(bool d) => d ? donkerGevaar : lichtGevaar;

  /// Leesbare tekst-/icoonkleur bovenop `accent(d)`.
  static Color opAccent(bool d) => d ? donkerAchtergrond1 : Colors.white;

  static LinearGradient accentGradient(bool d) => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [accent(d), accent2(d)],
      );
}

/// Maten-schaal, gelijk aan gym_tracker (AppMaten).
class AppMaten {
  AppMaten._();

  static const double radiusKlein = 8;
  static const double radiusMiddel = 12;
  static const double radiusGroot = 16;
  static const double radiusSheet = 18;

  static const double fsKlein = 12;
  static const double fsBasis = 14;
  static const double fsGroot = 16;
  static const double fsHero = 18;
  static const double fsTitel = 22;
  static const double fsTabTitel = 28;
  static const double fsDoel = 64;
}

InputBorder _veldRand(Color kleur, double dikte) => UnderlineInputBorder(
      borderRadius: BorderRadius.circular(AppMaten.radiusMiddel),
      borderSide:
          dikte == 0 ? BorderSide.none : BorderSide(color: kleur, width: dikte),
    );

ThemeData bouwThema(bool donker) {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppKleuren.accent(donker),
    brightness: donker ? Brightness.dark : Brightness.light,
  ).copyWith(
    primary: AppKleuren.accent(donker),
    onPrimary: AppKleuren.opAccent(donker),
    surface: AppKleuren.achtergrond1(donker),
    error: AppKleuren.gevaar(donker),
  );
  return ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    fontFamily: 'Roboto',
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppKleuren.achtergrond2(donker),
      labelTextStyle: WidgetStateProperty.resolveWith((st) => TextStyle(
            fontFamily: 'Roboto',
            fontSize: AppMaten.fsKlein,
            letterSpacing: 0,
            fontWeight: st.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
            color: st.contains(WidgetState.selected)
                ? AppKleuren.tekst(donker)
                : AppKleuren.tekstZacht(donker),
          )),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        textStyle: const WidgetStatePropertyAll(TextStyle(
            fontFamily: 'Roboto',
            fontSize: AppMaten.fsBasis,
            fontWeight: FontWeight.w600,
            letterSpacing: 0)),
        padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 8)),
      ),
    ),
    scaffoldBackgroundColor: AppKleuren.achtergrond1(donker),
    appBarTheme: AppBarTheme(
      backgroundColor: AppKleuren.achtergrond1(donker),
      foregroundColor: AppKleuren.tekst(donker),
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      // Pages you open: a calm 18 px title. The tabs use tabAppBar (28 px).
      titleTextStyle: TextStyle(
        color: AppKleuren.tekst(donker),
        fontSize: AppMaten.fsHero,
        fontWeight: FontWeight.w700,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppKleuren.kaart2(donker),
      floatingLabelStyle: TextStyle(color: AppKleuren.tekstZacht(donker)),
      labelStyle: TextStyle(color: AppKleuren.tekstZacht(donker)),
      border: _veldRand(AppKleuren.kaartRand(donker), 1),
      enabledBorder: _veldRand(AppKleuren.kaartRand(donker), 1),
      focusedBorder: _veldRand(AppKleuren.accent(donker), 2),
      disabledBorder: _veldRand(AppKleuren.kaartRand(donker), 1),
      errorBorder: _veldRand(AppKleuren.gevaar(donker), 1),
      focusedErrorBorder: _veldRand(AppKleuren.gevaar(donker), 2),
    ),
    dividerColor: AppKleuren.kaartRand(donker),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: AppKleuren.kaart(donker),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppMaten.radiusSheet)),
      ),
    ),
  );
}
