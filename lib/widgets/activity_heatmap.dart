import 'package:flutter/material.dart';

import '../models/work_entry.dart';
import '../theme/app_theme.dart';
import 'ui/grove_sheet.dart';
import 'work_entry_tile.dart';

Future<void> showActivityHeatmap(
  BuildContext context,
  List<WorkEntry> entries, {
  DateTime? now,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => _ActivityHeatmap(entries: entries, now: now),
  );
}

class _ActivityHeatmap extends StatefulWidget {
  const _ActivityHeatmap({required this.entries, this.now});

  final List<WorkEntry> entries;
  final DateTime? now;

  @override
  State<_ActivityHeatmap> createState() => _ActivityHeatmapState();
}

class _ActivityHeatmapState extends State<_ActivityHeatmap> {
  bool? _showDayTotals;

  @override
  Widget build(BuildContext context) {
    final effectiveNow = widget.now ?? DateTime.now();
    final today = calendarDate(effectiveNow);
    final firstDay = DateTime(today.year, today.month, today.day - 83);
    final minutesByDay = <DateTime, int>{};
    for (final entry in widget.entries) {
      final day = calendarDate(entry.date);
      if (!day.isBefore(firstDay) && !day.isAfter(today)) {
        minutesByDay.update(
          day,
          (value) => value + entry.minutes,
          ifAbsent: () => entry.minutes,
        );
      }
    }

    // Exactly 84 displayed days, matching the summary rather than hiding
    // leading days and displaying future cells in the current calendar week.
    final weeks = List.generate(
      12,
      (week) => List.generate(
        7,
        (day) => DateTime(
          firstDay.year,
          firstDay.month,
          firstDay.day + week * 7 + day,
        ),
      ),
    );

    final activeDays = minutesByDay.length;
    final totalMinutes = minutesByDay.values.fold(
      0,
      (sum, minutes) => sum + minutes,
    );

    final showDayTotals =
        _showDayTotals ??
        AppText.useChartDayList(MediaQuery.textScalerOf(context));
    final days = minutesByDay.keys.toList()..sort((a, b) => b.compareTo(a));
    final theme = Theme.of(context);

    return GroveSheet(
      title: 'Activity',
      subtitle:
          '$activeDays active ${activeDays == 1 ? 'day' : 'days'}  ·  '
          '${formatDuration(Duration(minutes: totalMinutes))} in the last 12 weeks',
      actions: Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          key: const Key('heatmap-display-toggle'),
          onPressed: () => setState(() => _showDayTotals = !showDayTotals),
          icon: Icon(
            showDayTotals ? Icons.grid_view_rounded : Icons.list_rounded,
          ),
          label: Text(showDayTotals ? 'Heatmap' : 'Day totals'),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showDayTotals) ...[
            if (days.isEmpty) const Text('No time logged in the last 12 weeks'),
            for (final day in days)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: Space.s2),
                child: Wrap(
                  spacing: Space.s3,
                  runSpacing: Space.s1,
                  children: [
                    Text(MaterialLocalizations.of(context).formatFullDate(day)),
                    Text(
                      formatDuration(Duration(minutes: minutesByDay[day]!)),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.grove.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
          ] else ...[
            Row(
              children: weeks.map((week) {
                return Expanded(
                  child: Column(
                    children: week.map((day) {
                      final minutes = minutesByDay[day] ?? 0;
                      return Padding(
                        padding: const EdgeInsets.all(2),
                        child: Tooltip(
                          message: minutes == 0
                              ? shortDayLabel(day, now: today)
                              : '${shortDayLabel(day, now: today)} · ${formatDuration(Duration(minutes: minutes))}',
                          child: Container(
                            height: 14,
                            width: double.infinity,
                            decoration: BoxDecoration(
                              color: Theme.of(context).grove.heat(minutes),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: Space.s2),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Text('Less', style: Theme.of(context).textTheme.labelSmall),
                const SizedBox(width: 6),
                for (final color in Theme.of(context).grove.heatRamp)
                  _HeatLegendCell(color: color),
                const SizedBox(width: 6),
                Text('More', style: Theme.of(context).textTheme.labelSmall),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _HeatLegendCell extends StatelessWidget {
  const _HeatLegendCell({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 12,
      height: 12,
      margin: const EdgeInsets.symmetric(horizontal: 2),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(3),
      ),
    );
  }
}
