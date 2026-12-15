import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import 'tikbaar.dart';

/// Standaardkaart: achtergrond, rand en radius uit het thema. Met [onTap]
/// wordt de hele kaart tikbaar (via [Tikbaar]).
class CardContainer extends StatelessWidget {
  final bool donker;
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? randKleur;

  const CardContainer({
    super.key,
    required this.donker,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.randKleur,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppMaten.radiusGroot);
    final inhoud = Padding(padding: padding, child: child);
    // Material (geen DecoratedBox): dan tekenen ListTiles en InkWells in de
    // kaart hun ripple zichtbaar op deze achtergrond.
    return Material(
      color: AppKleuren.kaart(donker),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: randKleur ?? AppKleuren.kaartRand(donker)),
      ),
      child: onTap == null
          ? inhoud
          : Tikbaar(onTap: onTap, borderRadius: radius, child: inhoud),
    );
  }
}

/// Kopje boven een sectie.
class SectieKop extends StatelessWidget {
  final bool donker;
  final String tekst;
  final Widget? actie;
  const SectieKop(
      {super.key, required this.donker, required this.tekst, this.actie});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              tekst.toUpperCase(),
              style: TextStyle(
                color: AppKleuren.tekstMos(donker),
                fontSize: AppMaten.fsKlein,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.1,
              ),
            ),
          ),
          ?actie,
        ],
      ),
    );
  }
}

/// Lege staat: icoon + titel + uitleg + optionele knop.
class LegeStaat extends StatelessWidget {
  final bool donker;
  final IconData icoon;
  final String titel;
  final String? uitleg;
  final Widget? knop;

  const LegeStaat({
    super.key,
    required this.donker,
    required this.icoon,
    required this.titel,
    this.uitleg,
    this.knop,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icoon, size: 56, color: AppKleuren.tekstMos(donker)),
            const SizedBox(height: 16),
            Text(
              titel,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppKleuren.tekst(donker),
                fontSize: AppMaten.fsHero,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (uitleg != null) ...[
              const SizedBox(height: 8),
              Text(
                uitleg!,
                textAlign: TextAlign.center,
                style: TextStyle(color: AppKleuren.tekstZacht(donker)),
              ),
            ],
            if (knop != null) ...[const SizedBox(height: 20), knop!],
          ],
        ),
      ),
    );
  }
}

/// Klein label-pilletje (spiergroep, tag, PR).
class Pil extends StatelessWidget {
  final String tekst;
  final Color kleur;
  final IconData? icoon;
  const Pil({super.key, required this.tekst, required this.kleur, this.icoon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: kleur.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(AppMaten.radiusKlein),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icoon != null) ...[
            Icon(icoon, size: 12, color: kleur),
            const SizedBox(width: 4),
          ],
          // Flexible: lange teksten ("Vorige keer: …") lopen anders het
          // scherm uit; nu breken ze netjes af op een volgende regel.
          Flexible(
            child: Text(
              tekst,
              style: TextStyle(
                color: kleur,
                fontSize: AppMaten.fsKlein,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
