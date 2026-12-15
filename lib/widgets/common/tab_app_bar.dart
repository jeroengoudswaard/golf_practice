import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// App bar for the four tabs: a large title, so a tab is never mistaken for
/// a page you opened. Pages you open get the standard, smaller title with a
/// back arrow.
AppBar tabAppBar(String titel, {List<Widget>? actions}) => AppBar(
      toolbarHeight: 64,
      title: Text(titel,
          style: const TextStyle(
              fontSize: AppMaten.fsTabTitel, fontWeight: FontWeight.w800)),
      actions: actions,
    );
