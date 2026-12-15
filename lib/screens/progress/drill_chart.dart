import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../l10n/app_strings.dart';
import '../../services/practice_stats.dart';
import '../../theme/app_theme.dart';

/// One value per session over time: one series, one axis, a dashed goal
/// line, tap for the value. X = days since the first point, so the gaps
/// between sessions are true. Same chart style as gym_tracker.
class DrillChart extends StatelessWidget {
  const DrillChart({
    super.key,
    required this.punten,
    required this.meters,
    required this.doel,
    required this.donker,
    required this.s,
    this.green = false,
  });

  /// Distances on the green: feet in yards mode.
  final bool green;

  final List<SessionPoint> punten;

  /// True: metres (lower is better). False: share 0..1, shown as %.
  final bool meters;
  final double doel;
  final bool donker;
  final AppStrings s;

  double _y(double v) => meters ? v : v * 100;
  String _label(double y) => meters ? s.meters(y, green: green) : '${y.round()}%';

  @override
  Widget build(BuildContext context) {
    if (punten.length < 2) {
      return SizedBox(
        height: 120,
        child: Center(
          child: Text(s.eenPunt,
              textAlign: TextAlign.center,
              style: TextStyle(color: AppKleuren.tekstZacht(donker))),
        ),
      );
    }
    final start = punten.first.date;
    double x(DateTime d) => d.difference(start).inHours / 24;
    final spots = [for (final p in punten) FlSpot(x(p.date), _y(p.value))];
    final doelY = _y(doel);
    final ys = [...spots.map((p) => p.y), doelY];
    final minY = ys.reduce(min), maxY = ys.reduce(max);
    final marge = max((maxY - minY) * 0.15, meters ? 0.5 : 5.0);
    final accent = AppKleuren.accent(donker);
    final inkt = AppKleuren.tekstMos(donker);
    final maxX = max(spots.last.x, 1.0);

    return SizedBox(
      height: 220,
      child: LineChart(
        LineChartData(
          minY: max(0, minY - marge),
          maxY: meters ? maxY + marge : min(100, maxY + marge),
          minX: 0,
          maxX: maxX,
          gridData: FlGridData(
            drawVerticalLine: false,
            getDrawingHorizontalLine: (_) =>
                FlLine(color: AppKleuren.kaartRand(donker), strokeWidth: 1),
          ),
          borderData: FlBorderData(show: false),
          extraLinesData: ExtraLinesData(horizontalLines: [
            HorizontalLine(
              y: doelY,
              color: AppKleuren.succes(donker),
              strokeWidth: 1.5,
              dashArray: [6, 4],
            ),
          ]),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(),
            rightTitles: const AxisTitles(),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 48,
                getTitlesWidget: (v, meta) => v == meta.min || v == meta.max
                    ? const SizedBox.shrink()
                    : SideTitleWidget(
                        meta: meta,
                        child: Text(_label(v),
                            style: TextStyle(
                                color: inkt, fontSize: AppMaten.fsKlein)),
                      ),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 24,
                interval: max(1, maxX / 4),
                getTitlesWidget: (v, meta) {
                  final d = start.add(Duration(hours: (v * 24).round()));
                  return SideTitleWidget(
                    meta: meta,
                    // Keeps the first and last date inside the chart.
                    fitInside: SideTitleFitInsideData.fromTitleMeta(meta),
                    child: Text(s.datumKort(d),
                        style:
                            TextStyle(color: inkt, fontSize: AppMaten.fsKlein)),
                  );
                },
              ),
            ),
          ),
          lineTouchData: LineTouchData(
            touchTooltipData: LineTouchTooltipData(
              getTooltipColor: (_) => AppKleuren.kaart2(donker),
              getTooltipItems: (items) => [
                for (final it in items)
                  LineTooltipItem(
                    '${s.datum(punten[it.spotIndex].date)}\n',
                    TextStyle(
                        color: AppKleuren.tekstZacht(donker),
                        fontSize: AppMaten.fsKlein),
                    children: [
                      TextSpan(
                        text: _label(it.y),
                        style: TextStyle(
                            color: AppKleuren.tekst(donker),
                            fontWeight: FontWeight.w700,
                            fontSize: AppMaten.fsBasis),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: spots,
              color: accent,
              barWidth: 2,
              dotData: FlDotData(
                getDotPainter: (_, _, _, _) => FlDotCirclePainter(
                  radius: 4,
                  color: accent,
                  strokeWidth: 2,
                  strokeColor: AppKleuren.kaart(donker),
                ),
              ),
              belowBarData: BarAreaData(
                show: true,
                color: accent.withValues(alpha: 0.10),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
