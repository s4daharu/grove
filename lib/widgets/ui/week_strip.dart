import 'package:flutter/material.dart';

import '../../models/work_entry.dart';
import '../../theme/app_theme.dart';
import '../work_entry_tile.dart';

/// One week as seven days to choose from. A dot marks logged work.
class WeekStrip extends StatelessWidget {
  const WeekStrip({
    required this.weekStart,
    required this.selectedDay,
    required this.today,
    required this.entries,
    required this.onSelectDay,
    super.key,
  });

  final DateTime weekStart, selectedDay, today;
  final List<WorkEntry> entries;
  final ValueChanged<DateTime> onSelectDay;

  @override
  Widget build(BuildContext context) {
    final days = [
      for (var i = 0; i < 7; i++)
        DateTime(weekStart.year, weekStart.month, weekStart.day + i),
    ];
    final minutesByDay = {for (final day in days) day: 0};
    for (final entry in entries) {
      final day = calendarDate(entry.date);
      final minutes = minutesByDay[day];
      if (minutes != null) minutesByDay[day] = minutes + entry.minutes;
    }
    return Row(
      children: [
        for (final day in days)
          Expanded(
            child: _Day(
              day: day,
              today: today,
              isSelected: day == selectedDay,
              minutes: minutesByDay[day]!,
              onTap: () => onSelectDay(day),
            ),
          ),
      ],
    );
  }
}

class _Day extends StatelessWidget {
  const _Day({
    required this.day,
    required this.today,
    required this.isSelected,
    required this.minutes,
    required this.onTap,
  });

  final DateTime day, today;
  final bool isSelected;
  final int minutes;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final g = Theme.of(context).grove;
    final isToday = day == today;
    final isFuture = day.isAfter(today);
    final weekday = shortWeekday(day.weekday);
    final useShortLabel =
        MediaQuery.sizeOf(context).width < 400 &&
        MediaQuery.textScalerOf(context).scale(12) >= 18;
    final ink = isSelected
        ? g.onBrandFill
        : isToday
        ? g.brand
        : isFuture
        ? g.inkSubtle
        : g.ink;
    return Semantics(
      button: true,
      selected: isSelected,
      excludeSemantics: true,
      label: '${shortDayLabel(day, now: today)}${isFuture ? ', upcoming' : ''}',
      value: '${formatDuration(Duration(minutes: minutes))} logged',
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(Radii.md),
        child: AnimatedContainer(
          duration: Motion.duration(context),
          margin: const EdgeInsets.symmetric(horizontal: 2),
          constraints: const BoxConstraints(minHeight: 64),
          padding: const EdgeInsets.symmetric(
            horizontal: 2,
            vertical: Space.s2,
          ),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isSelected ? g.brandFill : g.brandFill.withValues(alpha: 0),
            borderRadius: BorderRadius.circular(Radii.md),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  useShortLabel ? weekday.substring(0, 2) : weekday,
                  style: AppText.caption.copyWith(
                    fontSize: 12,
                    height: 16 / 12,
                    color: isSelected || isToday ? ink : g.inkMuted,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${day.day}',
                  style: AppText.title3.copyWith(
                    height: 20 / 16,
                    fontWeight: isSelected || isToday
                        ? FontWeight.w700
                        : FontWeight.w600,
                    color: ink,
                  ),
                ),
                const SizedBox(height: Space.s1),
                Container(
                  width: 5,
                  height: 5,
                  decoration: BoxDecoration(
                    color: minutes == 0
                        ? Colors.transparent
                        : isSelected
                        ? g.onBrandFill
                        : g.brand,
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
