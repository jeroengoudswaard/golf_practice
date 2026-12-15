import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';

/// Hoofdknop: gevuld met het accent-verloop.
class PrimaryButton extends StatelessWidget {
  final bool donker;
  final String tekst;
  final IconData? icoon;
  final VoidCallback? onPressed;
  final bool breed;

  const PrimaryButton({
    super.key,
    required this.donker,
    required this.tekst,
    required this.onPressed,
    this.icoon,
    this.breed = false,
  });

  @override
  Widget build(BuildContext context) {
    final actief = onPressed != null;
    final knop = DecoratedBox(
      decoration: BoxDecoration(
        gradient: actief ? AppKleuren.accentGradient(donker) : null,
        color: actief ? null : AppKleuren.kaart2(donker),
        borderRadius: BorderRadius.circular(AppMaten.radiusMiddel),
      ),
      child: FilledButton.icon(
        onPressed: onPressed,
        icon: icoon != null ? Icon(icoon, size: 20) : const SizedBox.shrink(),
        label: Text(tekst),
        style: FilledButton.styleFrom(
          backgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          disabledBackgroundColor: Colors.transparent,
          foregroundColor: AppKleuren.opAccent(donker),
          disabledForegroundColor: AppKleuren.tekstMos(donker),
          minimumSize: const Size(64, 50),
          textStyle: const TextStyle(
              fontSize: AppMaten.fsGroot, fontWeight: FontWeight.w700),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppMaten.radiusMiddel),
          ),
        ),
      ),
    );
    return breed ? SizedBox(width: double.infinity, child: knop) : knop;
  }
}

/// Tweede knop: omlijnd.
class SecondaryButton extends StatelessWidget {
  final bool donker;
  final String tekst;
  final IconData? icoon;
  final VoidCallback? onPressed;
  final Color? kleur;
  final bool breed;

  const SecondaryButton({
    super.key,
    required this.donker,
    required this.tekst,
    required this.onPressed,
    this.icoon,
    this.kleur,
    this.breed = false,
  });

  @override
  Widget build(BuildContext context) {
    final k = kleur ?? AppKleuren.tekst(donker);
    final knop = OutlinedButton.icon(
      onPressed: onPressed,
      icon: icoon != null ? Icon(icoon, size: 20) : const SizedBox.shrink(),
      label: Text(tekst),
      style: OutlinedButton.styleFrom(
        foregroundColor: k,
        minimumSize: const Size(64, 50),
        side: BorderSide(color: AppKleuren.kaartRand(donker), width: 1.5),
        textStyle: const TextStyle(
            fontSize: AppMaten.fsBasis, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppMaten.radiusMiddel),
        ),
      ),
    );
    return breed ? SizedBox(width: double.infinity, child: knop) : knop;
  }
}
