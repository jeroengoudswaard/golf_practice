import 'package:flutter/material.dart';

import '../models/drill.dart';
import '../models/drill_catalog.dart';
import '../models/practice_session.dart';
import '../services/practice_recommendations.dart';
import '../services/practice_stats.dart';

/// Answers three questions: what needs work first, is it getting better,
/// and how is each area doing. Finished sessions only.
class StatsScreen extends StatelessWidget {
  const StatsScreen({
    super.key,
    required this.sessions,
    this.onPractise,
  });

  final List<PracticeSession> sessions;

  /// Called by "Practise this". When null the button is hidden.
  final ValueChanged<Drill>? onPractise;

  @override
  Widget build(BuildContext context) {
    final reports = PracticeStats.reports(sessions);
    final ranked = PracticeRecommendations.rank(sessions);
    PracticeRecommendation? first;
    for (final item in ranked) {
      if (item.belowGoal) {
        first = item;
        break;
      }
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Practice stats')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'What needs work?',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text(
            'Finished sessions only. Each drill is judged against its own '
            'goal, never against other drills.',
            style: TextStyle(fontSize: 16),
          ),
          const SizedBox(height: 16),
          _focusCard(first, reports),
          const SizedBox(height: 16),
          for (final area in PracticeArea.values)
            _areaCard(
              area,
              reports.where((r) => r.drill.area == area).toList(),
            ),
        ],
      ),
    );
  }

  Widget _focusCard(PracticeRecommendation? first, List<DrillReport> reports) {
    if (first == null) {
      final bool hasProgress = reports.any((r) => r.progress != null);
      final String title;
      final String body;
      if (reports.isEmpty) {
        title = 'No finished sessions yet';
        body = 'Finish a session of 12 or more shots to see what needs work.';
      } else if (hasProgress) {
        title = 'Everything measured is at goal';
        body = 'Keep practising, or try a drill you have not done yet.';
      } else {
        title = 'Not enough data yet';
        body = 'Each drill needs 12 or more shots (with distances where '
            'asked) before it is judged.';
      }
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Text(body, style: const TextStyle(fontSize: 16)),
            ],
          ),
        ),
      );
    }

    DrillReport? report;
    for (final r in reports) {
      if (r.drill.id == first.drill.id) {
        report = r;
        break;
      }
    }
    final handler = onPractise;
    final Drill focusDrill = first.drill;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Work on this first', style: TextStyle(fontSize: 16)),
            const SizedBox(height: 4),
            Text(
              DrillCatalog.label(first.drill.id),
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            Text(
              DrillCatalog.areaName(first.drill.area),
              style: const TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 8),
            Text(first.evidence, style: const TextStyle(fontSize: 16)),
            if (report != null) _trendRow(report.trend),
            if (handler != null) ...[
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => handler(focusDrill),
                child: const Text('Practise this'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _areaCard(PracticeArea area, List<DrillReport> items) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              DrillCatalog.areaName(area),
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            if (items.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'No finished sessions yet',
                  style: TextStyle(fontSize: 16),
                ),
              ),
            for (final r in items) _drillBlock(r),
          ],
        ),
      ),
    );
  }

  Widget _drillBlock(DrillReport r) {
    final progress = r.progress;
    final days = r.daysSincePractice;
    final String measure =
        progress?.metric ?? PracticeStats.insight(r.stats, r.drill.measurement);
    final String sessionWord = r.stats.sessions == 1 ? 'session' : 'sessions';
    final String practised = days == null ? '' : ' \u00b7 ${_ago(days)}';

    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            DrillCatalog.label(r.drill.id),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          Text(measure, style: const TextStyle(fontSize: 16)),
          if (progress != null)
            Text(progress.goal, style: const TextStyle(fontSize: 16)),
          _trendRow(r.trend),
          Text(
            '${r.stats.shots} shots \u00b7 '
            '${r.stats.sessions} $sessionWord$practised',
            style: const TextStyle(fontSize: 16),
          ),
        ],
      ),
    );
  }

  static String _ago(int days) {
    if (days <= 0) return 'practised today';
    if (days == 1) return 'practised yesterday';
    return 'practised $days days ago';
  }

  /// Icon and words together, so it is readable without colour.
  Widget _trendRow(TrendResult t) {
    IconData icon = Icons.hourglass_empty;
    String label = 'No trend yet';
    switch (t.trend) {
      case Trend.improving:
        icon = Icons.trending_up;
        label = 'Improving';
        break;
      case Trend.stable:
        icon = Icons.trending_flat;
        label = 'Stable';
        break;
      case Trend.declining:
        icon = Icons.trending_down;
        label = 'Declining';
        break;
      case Trend.insufficient:
        break;
    }
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          Icon(icon, size: 24),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '$label \u00b7 ${t.detail}',
              style: const TextStyle(fontSize: 16),
            ),
          ),
        ],
      ),
    );
  }
}
