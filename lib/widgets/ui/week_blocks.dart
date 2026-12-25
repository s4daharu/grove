import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/work_entry.dart';
import '../../theme/app_theme.dart';
import '../work_entry_tile.dart';

/// The week as seven stacks: one block per entry, sized by its time and
/// colored by its category. Tapping a stack selects that day.
class WeekBlocks extends StatelessWidget {
  const WeekBlocks({
    required this.weekStart,
    required this.selectedDay,
    required this.today,
    required this.entries,
    required this.onSelectDay,
    this.liveElapsed,
    this.chartHeight = 134,
    super.key,
  });

  final DateTime weekStart;
  final DateTime selectedDay;
  final DateTime today;
  final List<WorkEntry> entries;
  final ValueChanged<DateTime> onSelectDay;

  /// Time on the running focus timer, shown on top of today's stack. It is
  /// not logged yet, so it never counts toward the spoken or written totals.
  final Duration? liveElapsed;
  final double chartHeight;

  /// A six-hour day fills the chart; a longer day rescales the week.
  static const _fullDayMinutes = 360.0;

  @override
  Widget build(BuildContext context) {
    final g = Theme.of(context).grove;
    final days = List.generate(
      7,
      (i) => DateTime(weekStart.year, weekStart.month, weekStart.day + i),
    );
    final entriesByDay = {for (final day in days) day: <WorkEntry>[]};
    for (final entry in entries) {
      entriesByDay[calendarDate(entry.date)]?.add(entry);
    }
    final blocksByDay = {
      for (final day in days)
        day: <WeekBlock>[
          if (day == today && liveElapsed != null)
            (minutes: liveElapsed!.inSeconds / 60, color: g.live),
          for (final entry in entriesByDay[day]!)
            (
              minutes: entry.duration.inSeconds / 60,
              color: g.category(entry.category).solid,
            ),
        ],
    };
    final scaleMinutes = blocksByDay.values
        .map((blocks) => blocks.fold(0.0, (sum, b) => sum + b.minutes))
        .fold(_fullDayMinutes, math.max);
    final useShortLabels =
        MediaQuery.sizeOf(context).width < 400 &&
        MediaQuery.textScalerOf(context).scale(12) >= 18;

    return Row(
      children: [
        for (final day in days)
          Expanded(
            child: _DayStack(
              day: day,
              isToday: day == today,
              isFuture: day.isAfter(today),
              isSelected: day == selectedDay,
              today: today,
              loggedMinutes: entriesByDay[day]!.fold(
                0,
                (sum, entry) => sum + entry.minutes,
              ),
              blocks: blocksByDay[day]!,
              scaleMinutes: scaleMinutes,
              chartHeight: chartHeight,
              useShortLabel: useShortLabels,
              onTap: () => onSelectDay(day),
            ),
          ),
      ],
    );
  }
}

typedef WeekBlock = ({double minutes, Color color});

class _DayStack extends StatelessWidget {
  const _DayStack({
    required this.day,
    required this.isToday,
    required this.isFuture,
    required this.isSelected,
    required this.today,
    required this.loggedMinutes,
    required this.blocks,
    required this.scaleMinutes,
    required this.chartHeight,
    required this.useShortLabel,
    required this.onTap,
  });

  final DateTime day, today;
  final bool isToday, isFuture, isSelected, useShortLabel;
  final int loggedMinutes;
  final List<WeekBlock> blocks;
  final double scaleMinutes, chartHeight;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final g = Theme.of(context).grove;
    final weekday = shortWeekday(day.weekday);
    final labelColor = isSelected
        ? g.onBrandFill
        : isToday
        ? g.brand
        : g.inkMuted;
    final emphasized = isSelected || isToday;

    return Semantics(
      button: true,
      selected: isSelected,
      excludeSemantics: true,
      label: '${shortDayLabel(day, now: today)}${isFuture ? ', upcoming' : ''}',
      value: '${formatDuration(Duration(minutes: loggedMinutes))} logged',
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(Radii.sm),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: Motion.duration(context, Motion.chart),
              curve: Motion.curve,
              builder: (context, growth, _) => CustomPaint(
                size: Size(34, chartHeight),
                painter: _StackPainter(
                  blocks: blocks,
                  scaleMinutes: scaleMinutes,
                  growth: growth,
                  emptyColor: g.track,
                ),
              ),
            ),
            const SizedBox(height: Space.s2),
            AnimatedContainer(
              duration: Motion.duration(context),
              width: 42,
              constraints: const BoxConstraints(minHeight: 46),
              padding: const EdgeInsets.all(Space.s1),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isSelected
                    ? g.brandFill
                    : g.brandFill.withValues(alpha: 0),
                borderRadius: BorderRadius.circular(Radii.sm),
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
                        color: labelColor,
                      ),
                    ),
                    Text(
                      '${day.day}',
                      style: AppText.label.copyWith(
                        fontSize: 15,
                        height: 18 / 15,
                        letterSpacing: 0,
                        fontWeight: emphasized
                            ? FontWeight.w800
                            : FontWeight.w600,
                        color: labelColor,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Paints the first block at the top, matching the order of the day's list.
class _StackPainter extends CustomPainter {
  const _StackPainter({
    required this.blocks,
    required this.scaleMinutes,
    required this.growth,
    required this.emptyColor,
  });

  final List<WeekBlock> blocks;
  final double scaleMinutes, growth;
  final Color emptyColor;

  /// Keeps an empty day, a short day and a just-started timer visible.
  static const _minimumHeight = 4.0;

  @override
  void paint(Canvas canvas, Size size) {
    void draw(double top, double bottom, Color color) {
      final rect = Rect.fromLTRB(0, top, size.width, bottom);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          rect,
          Radius.circular(math.min(5, rect.height / 2)),
        ),
        Paint()..color = color,
      );
    }

    if (blocks.isEmpty) {
      draw(size.height - _minimumHeight, size.height, emptyColor);
      return;
    }
    final pixelsPerMinute = (size.height - _minimumHeight) / scaleMinutes;
    var bottom = size.height;
    for (final (index, block) in blocks.reversed.indexed) {
      final isTopBlock = index == blocks.length - 1;
      final reachesMinimum = size.height - bottom >= _minimumHeight;
      final height = math.max(
        block.minutes * pixelsPerMinute * growth,
        isTopBlock && !reachesMinimum ? _minimumHeight : 0.0,
      );
      // Take the gap out of the block, so a day of many short entries still
      // adds up to its true height.
      final gap = isTopBlock ? 0.0 : math.min(2.0, height * .3);
      draw(bottom - height + gap, bottom, block.color);
      bottom -= height;
    }
  }

  @override
  bool shouldRepaint(_StackPainter oldDelegate) => true;
}
