import 'package:flutter/material.dart';

import '../models/work_entry.dart';
import '../theme/app_theme.dart';
import 'ui/grove_card.dart';
import 'ui/ledger_progress.dart';
import 'ui/week_strip.dart';
import 'work_entry_tile.dart';

/// The current week above the Timeline: its days, its total and the timer.
class WeekCard extends StatelessWidget {
  const WeekCard({
    required this.entries,
    required this.weekStartsMonday,
    required this.goalHours,
    required this.hasActiveTimer,
    required this.onOpenDay,
    required this.onLogDay,
    required this.onOpenInsights,
    required this.onStartFocus,
    required this.onLogSession,
    this.now,
    super.key,
  });

  final List<WorkEntry> entries;
  final bool weekStartsMonday, hasActiveTimer;

  /// Zero when the weekly goal is off.
  final int goalHours;
  final ValueChanged<DateTime> onOpenDay, onLogDay;
  final VoidCallback onOpenInsights, onStartFocus;

  /// Null while the live session is already being reviewed.
  final VoidCallback? onLogSession;
  final DateTime? now;

  int _minutesBetween(DateTime from, DateTime through) => entries
      .where((entry) {
        final day = calendarDate(entry.date);
        return !day.isBefore(from) && !day.isAfter(through);
      })
      .fold(0, (sum, entry) => sum + entry.minutes);

  @override
  Widget build(BuildContext context) {
    final today = calendarDate(now ?? DateTime.now());
    final weekStart = weekStartFor(today, monday: weekStartsMonday);
    final weekMinutes = _minutesBetween(weekStart, today);
    final hasGoal = goalHours > 0;
    return GroveCard(
      padding: const EdgeInsets.fromLTRB(
        Space.s3,
        Space.s3,
        Space.s3,
        Space.s4,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          WeekStrip(
            weekStart: weekStart,
            today: today,
            entries: entries,
            onOpenDay: onOpenDay,
            onLogDay: onLogDay,
          ),
          const SizedBox(height: Space.s2),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.s1),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: Space.s2,
                  runSpacing: Space.s1,
                  children: [
                    _total(context, weekStart, weekMinutes),
                    _timerAction(Theme.of(context).grove),
                  ],
                ),
                if (hasGoal) ...[
                  const SizedBox(height: Space.s3),
                  LedgerProgress(value: weekMinutes / (goalHours * 60)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _total(BuildContext context, DateTime weekStart, int weekMinutes) {
    final g = Theme.of(context).grove;
    final muted = AppText.caption.copyWith(color: g.inkMuted);
    final detail = _detail(weekStart, weekMinutes);
    return Semantics(
      button: true,
      hint: 'Open weekly insights',
      child: InkWell(
        key: const ValueKey('week-total'),
        onTap: onOpenInsights,
        borderRadius: BorderRadius.circular(Radii.xs),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (weekMinutes == 0)
                Text(
                  'Nothing yet',
                  style: AppText.title3.copyWith(color: g.ink),
                )
              else
                Text.rich(
                  TextSpan(
                    text: formatDuration(Duration(minutes: weekMinutes)),
                    style: AppText.ledgerSection.copyWith(
                      color: g.ink,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                    children: [TextSpan(text: ' this week', style: muted)],
                  ),
                ),
              if (detail != null) Text(detail, style: muted),
            ],
          ),
        ),
      ),
    );
  }

  /// What the total means: the way to the goal, or on a fresh week, the last.
  String? _detail(DateTime weekStart, int weekMinutes) {
    if (weekMinutes == 0) {
      final lastWeek = _minutesBetween(
        DateTime(weekStart.year, weekStart.month, weekStart.day - 7),
        DateTime(weekStart.year, weekStart.month, weekStart.day - 1),
      );
      if (lastWeek > 0) {
        return 'Last week: ${formatDuration(Duration(minutes: lastWeek))}';
      }
    }
    if (goalHours <= 0) return null;
    final remaining = goalHours * 60 - weekMinutes;
    return remaining > 0
        ? '${formatDuration(Duration(minutes: remaining))} to go'
        : '${goalHours}h goal reached';
  }

  Widget _timerAction(GroveTokens g) {
    final style = FilledButton.styleFrom(
      backgroundColor: g.brandSoft,
      foregroundColor: g.onBrandSoft,
      minimumSize: const Size(48, 48),
      padding: const EdgeInsets.symmetric(horizontal: 14),
    );
    // The player above the dock already opens Focus and pauses the timer.
    if (hasActiveTimer) {
      return FilledButton.icon(
        key: const ValueKey('log-live-session'),
        style: style,
        onPressed: onLogSession,
        icon: const Icon(Icons.check_rounded),
        label: const Text('Log session'),
      );
    }
    return Tooltip(
      message: 'Start Timer',
      child: FilledButton.icon(
        style: style,
        onPressed: onStartFocus,
        icon: const Icon(Icons.play_arrow_rounded),
        label: const Text('Start focus'),
      ),
    );
  }
}
