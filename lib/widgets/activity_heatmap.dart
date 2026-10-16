import 'package:flutter/material.dart';

import '../models/work_entry.dart';
import 'work_entry_tile.dart';

Future<void> showActivityHeatmap(
  BuildContext context,
  List<WorkEntry> entries, {
  DateTime? now,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    useSafeArea: true,
    builder: (context) => _ActivityHeatmap(entries: entries, now: now),
  );
}

class _ActivityHeatmap extends StatelessWidget {
  const _ActivityHeatmap({required this.entries, this.now});

  final List<WorkEntry> entries;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final effectiveNow = now ?? DateTime.now();
    final today = calendarDate(effectiveNow);
    final firstDay = DateTime(today.year, today.month, today.day - 83);
    final minutesByDay = <DateTime, int>{};
    for (final entry in entries) {
      final day = calendarDate(entry.date);
      if (!day.isBefore(firstDay) && !day.isAfter(today)) {
        minutesByDay.update(
          day,
          (value) => value + entry.minutes,
          ifAbsent: () => entry.minutes,
        );
      }
    }

    final weeks = <List<DateTime>>[];
    var cursor = DateTime(today.year, today.month, today.day - (today.weekday - 1));
    for (var week = 0; week < 12; week++) {
      final days = List.generate(7, (index) {
        return DateTime(cursor.year, cursor.month, cursor.day + index);
      });
      weeks.add(days);
      cursor = DateTime(cursor.year, cursor.month, cursor.day - 7);
    }
    weeks.sort((a, b) => a.first.compareTo(b.first));

    final activeDays = minutesByDay.length;
    final totalMinutes = minutesByDay.values.fold(
      0,
      (sum, minutes) => sum + minutes,
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 4, 22, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Activity', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 4),
          Text(
            '$activeDays active ${activeDays == 1 ? 'day' : 'days'}  ·  '
            '${formatDuration(Duration(minutes: totalMinutes))} in the last 12 weeks',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 18),
          Row(
            children: weeks.map((week) {
              return Expanded(
                child: Column(
                  children: week.map((day) {
                    final isFuture = day.isAfter(today);
                    final minutes = isFuture ? 0 : (minutesByDay[day] ?? 0);
                    final intensity = isFuture || minutes == 0
                        ? 0.0
                        : (0.35 + 0.65 * (minutes / 180)).clamp(0.0, 1.0);
                    final base = Theme.of(context).colorScheme.primary;
                    return Padding(
                      padding: const EdgeInsets.all(2),
                      child: Tooltip(
                        message: isFuture
                            ? '${shortDayLabel(day)} · Upcoming'
                            : minutes == 0
                                ? shortDayLabel(day)
                                : '${shortDayLabel(day)} · ${formatDuration(Duration(minutes: minutes))}',
                        child: Container(
                          height: 14,
                          width: double.infinity,
                          decoration: BoxDecoration(
                            color: isFuture
                                ? Theme.of(context)
                                    .colorScheme
                                    .surfaceContainerHighest
                                    .withValues(alpha: 0.35)
                                : minutes == 0
                                    ? Theme.of(context)
                                        .colorScheme
                                        .surfaceContainerHighest
                                    : base.withValues(alpha: intensity),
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
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Text('Less', style: Theme.of(context).textTheme.labelSmall),
              const SizedBox(width: 6),
              _HeatLegendCell(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
              ),
              _HeatLegendCell(
                color: Theme.of(
                  context,
                ).colorScheme.primary.withValues(alpha: 0.4),
              ),
              _HeatLegendCell(
                color: Theme.of(
                  context,
                ).colorScheme.primary.withValues(alpha: 0.75),
              ),
              _HeatLegendCell(color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: 6),
              Text('More', style: Theme.of(context).textTheme.labelSmall),
            ],
          ),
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
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
    );
  }
}
