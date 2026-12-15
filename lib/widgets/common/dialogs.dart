import 'package:flutter/material.dart';

import '../../l10n/app_strings.dart';
import '../../theme/app_theme.dart';

/// Yes/no dialog. [gevaarlijk] colours the confirm button red.
Future<bool> bevestig(
  BuildContext context, {
  required AppStrings s,
  required bool donker,
  required String titel,
  String? tekst,
  required String jaTekst,
  bool gevaarlijk = false,
}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: AppKleuren.kaart(donker),
      title: Text(titel),
      content: tekst == null ? null : Text(tekst),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(s.annuleren)),
        FilledButton(
          style: gevaarlijk
              ? FilledButton.styleFrom(
                  backgroundColor: AppKleuren.gevaar(donker),
                  foregroundColor: Colors.white)
              : null,
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(jaTekst),
        ),
      ],
    ),
  );
  return r ?? false;
}

void toonMelding(BuildContext context, String tekst,
    {String? actie, VoidCallback? onActie}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(tekst),
      // With an action a SnackBar stays until dismissed; close it after 5 s.
      persist: false,
      duration: const Duration(seconds: 5),
      action: actie == null || onActie == null
          ? null
          : SnackBarAction(label: actie, onPressed: onActie),
    ));
}
