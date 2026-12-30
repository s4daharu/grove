import 'package:flutter/material.dart';

import '../../models/work_entry.dart';
import '../../theme/app_theme.dart';
import '../work_entry_tile.dart';

/// One week as seven days that fill in as work is logged, in the same tints
/// as the month calendar in Insights.
class WeekStrip extends StatelessWidget {
  const WeekStrip({
    required this.weekStart,
    required this.today,
    required this.entries,
    required this.onOpenDay,
    required this.onLogDay,
    super.key,
  });

  final DateTime weekStart, today;
  final List<WorkEntry> entries;

  /// A day with work shows its entries. An empty one, up to today, can be
  /// logged to.
  final ValueChanged<DateTime> onOpenDay, onLogDay;

  @override
  Widget build(BuildContext context) {
    final days = [
      for (var i = 0; i < 7; i++)
        DateTime(weekStart.year, weekStart.month, weekStart.day + i),
    ];
    final minutesByDay = <DateTime, int>{};
    for (final entry in entries) {
      final day = calendarDate(entry.date);
      minutesByDay[day] = (minutesByDay[day] ?? 0) + entry.minutes;
    }
    return Row(
      children: [
        for (final day in days)
          Expanded(
            child: _Day(
              day: day,
              today: today,
              minutes: minutesByDay[day],
              onTap: minutesByDay.containsKey(day)
                  ? () => onOpenDay(day)
                  : day.isAfter(today)
                  ? null
                  : () => onLogDay(day),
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
    required this.minutes,
    required this.onTap,
  });

  final DateTime day, today;

  /// Null on a day without entries.
  final int? minutes;
  final VoidCallback? onTap;

  static const _tileHeight = 36.0;

  @override
  Widget build(BuildContext context) {
    final g = Theme.of(context).grove;
    final logged = minutes;
    final isToday = day == today;
    final isUpcoming = day.isAfter(today);
    final weekday = shortWeekday(day.weekday);
    final useShortLabel =
        MediaQuery.sizeOf(context).width < 400 &&
        MediaQuery.textScalerOf(context).scale(12) >= 18;
    final fill = isUpcoming && logged == null
        ? Colors.transparent
        : g.heat(logged ?? 0);
    final ink = logged != null
        ? g.heatInk(logged)
        : isUpcoming
        ? g.inkSubtle
        : g.inkMuted;
    return Semantics(
      button: onTap != null,
      excludeSemantics: true,
      label:
          '${shortDayLabel(day, now: today)}${isUpcoming ? ', upcoming' : ''}',
      value: logged == null
          ? 'Nothing logged'
          : '${formatDuration(Duration(minutes: logged))} logged',
      onTapHint: logged == null ? 'log work for this day' : 'show its entries',
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(Radii.sm),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: Space.s1),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  useShortLabel ? weekday.substring(0, 2) : weekday,
                  style: AppText.caption.copyWith(
                    fontSize: 12,
                    height: 16 / 12,
                    fontWeight: isToday ? FontWeight.w700 : FontWeight.w500,
                    color: isToday ? g.brand : g.inkMuted,
                  ),
                ),
              ),
              const SizedBox(height: Space.s1),
              // The ring stands off the tile, so today shows at every tint.
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 1),
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  border: Border.all(
                    width: 2,
                    color: isToday ? g.brand : Colors.transparent,
                  ),
                  borderRadius: BorderRadius.circular(Radii.sm),
                ),
                child: Container(
                  height: _tileHeight,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  decoration: BoxDecoration(
                    color: fill,
                    borderRadius: BorderRadius.circular(Radii.xs),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '${day.day}',
                      style: AppText.title3.copyWith(
                        height: 20 / 16,
                        color: ink,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
