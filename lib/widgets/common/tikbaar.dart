import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Gedeelde tikbare wrapper (overgenomen uit strokes_gained): minimaal 48×48
/// tikgebied, ripple, korte trilling en een knop-rol voor schermlezers.
/// Tekent zelf niets; de vormgeving komt van het kind.
class Tikbaar extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final String? label;
  final BorderRadius? borderRadius;
  final bool haptic;
  final Size minSize;

  const Tikbaar({
    super.key,
    required this.child,
    required this.onTap,
    this.onLongPress,
    this.label,
    this.borderRadius,
    this.haptic = true,
    this.minSize = const Size(48, 48),
  });

  @override
  Widget build(BuildContext context) {
    final actief = onTap != null || onLongPress != null;
    return Semantics(
      button: true,
      label: label,
      enabled: actief,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: borderRadius,
          onTap: onTap != null
              ? () {
                  if (haptic) HapticFeedback.selectionClick();
                  onTap!();
                }
              : null,
          onLongPress: onLongPress != null
              ? () {
                  if (haptic) HapticFeedback.mediumImpact();
                  onLongPress!();
                }
              : null,
          child: ConstrainedBox(
            constraints: BoxConstraints(
                minWidth: minSize.width, minHeight: minSize.height),
            child: child,
          ),
        ),
      ),
    );
  }
}
