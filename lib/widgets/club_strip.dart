import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'common/tikbaar.dart';

/// Club choice as in strokes_gained: a strip of five clubs around the chosen
/// one, with the average carry under each club; "more…" shows the whole bag.
class ClubStrip extends StatefulWidget {
  const ClubStrip({
    super.key,
    required this.bag,
    required this.gekozen,
    required this.donker,
    required this.meerLabel,
    required this.onKies,
    this.gemiddelden = const {},
  });

  /// Clubs in catalogue order (long to short).
  final List<String> bag;
  final String gekozen;
  final bool donker;
  final String meerLabel;
  final ValueChanged<String> onKies;

  /// Club → average carry in meters; may be empty.
  final Map<String, int> gemiddelden;

  @override
  State<ClubStrip> createState() => _ClubStripState();
}

class _ClubStripState extends State<ClubStrip> {
  bool _uitgeklapt = false;

  bool get d => widget.donker;

  List<String> get _venster {
    final bag = widget.bag;
    if (bag.length <= 5) return bag;
    var c = bag.indexOf(widget.gekozen);
    if (c < 0) c = bag.length ~/ 2;
    final start = (c - 2).clamp(0, bag.length - 5);
    return bag.sublist(start, start + 5);
  }

  Widget _chip(String c) {
    final sel = widget.gekozen == c;
    final gem = widget.gemiddelden[c];
    return Tikbaar(
      key: Key('club_$c'),
      label: c,
      onTap: () {
        if (!sel) widget.onKies(c);
        setState(() => _uitgeklapt = false);
      },
      minSize: const Size(0, 44),
      child: Container(
        margin: const EdgeInsets.only(right: 6),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: sel
              ? AppKleuren.accent(d).withValues(alpha: 0.18)
              : AppKleuren.kaart2(d),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: sel ? AppKleuren.accent(d) : AppKleuren.kaartRand(d),
            width: sel ? 1.4 : 1,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              c,
              style: TextStyle(
                color: sel ? AppKleuren.accent(d) : AppKleuren.tekst(d),
                fontSize: AppMaten.fsGroot,
                fontWeight: FontWeight.w800,
              ),
            ),
            if (gem != null) ...[
              const SizedBox(height: 2),
              Text(
                '$gem',
                style: TextStyle(
                  color: sel
                      ? AppKleuren.accent(d).withValues(alpha: 0.8)
                      : AppKleuren.tekstMos(d),
                  fontSize: AppMaten.fsKlein,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _meerChip() => Tikbaar(
    key: const Key('club_meer'),
    onTap: () => setState(() => _uitgeklapt = !_uitgeklapt),
    minSize: const Size(0, 44),
    child: Container(
      margin: const EdgeInsets.only(right: 6),
      padding: const EdgeInsets.symmetric(horizontal: 11),
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: AppKleuren.kaartRand(d)),
      ),
      child: Text(
        _uitgeklapt ? '×' : widget.meerLabel,
        style: TextStyle(
          color: AppKleuren.tekstMos(d),
          fontSize: AppMaten.fsKlein,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final icoon = Padding(
      padding: const EdgeInsets.only(right: 6),
      child: Icon(
        Icons.sports_golf_rounded,
        size: 14,
        color: AppKleuren.accent(d),
      ),
    );
    if (_uitgeklapt) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(padding: const EdgeInsets.only(top: 15), child: icoon),
          // IntrinsicWidth: without it a chip takes the full line in a Wrap.
          Expanded(
            child: Wrap(
              runSpacing: 6,
              children: [
                for (final c in widget.bag) IntrinsicWidth(child: _chip(c)),
                IntrinsicWidth(child: _meerChip()),
              ],
            ),
          ),
        ],
      );
    }
    return SizedBox(
      height: 44,
      child: Row(
        children: [
          icoon,
          Expanded(
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [for (final c in _venster) _chip(c)],
            ),
          ),
          // Pinned outside the scroll area, so it is always in view.
          if (widget.bag.length > 5) _meerChip(),
        ],
      ),
    );
  }
}
