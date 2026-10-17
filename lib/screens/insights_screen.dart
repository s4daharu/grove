import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/work_entry.dart';
import '../theme/app_theme.dart';
import '../widgets/activity_heatmap.dart';
import '../widgets/donut_chart.dart';
import '../widgets/work_entry_tile.dart';

enum _BreakdownMode { category, project }

class InsightsScreen extends StatefulWidget {
  const InsightsScreen({
    required this.entries,
    required this.weekStartsMonday,
    this.queryEntries,
    this.onOpenTimelineFiltered,
    this.weeklyGoalHours = 0,
    this.now,
    super.key,
  });

  final List<WorkEntry> entries;
  final bool weekStartsMonday;
  final Future<List<WorkEntry>> Function({
    DateTime? from,
    DateTime? through,
    String? project,
    String? category,
    String? search,
  })?
  queryEntries;
  final void Function({
    String? category,
    String? project,
    DateTime? from,
    DateTime? through,
  })?
  onOpenTimelineFiltered;
  final int weeklyGoalHours;
  final DateTime? now;

  @override
  State<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends State<InsightsScreen> {
  List<WorkEntry>? _queriedEntries;
  Object? _queryError;
  int _queryVersion = 0;
  int _weekOffset = 0;
  _BreakdownMode _breakdownMode = _BreakdownMode.category;
  int? _selectedDonutIndex;

  DateTime get _effectiveNow => widget.now ?? DateTime.now();

  DateTime get _anchorDay => calendarDate(
    _effectiveNow.subtract(Duration(days: _weekOffset * 7)),
  );

  DateTime get _weekStart => weekStartFor(
    _anchorDay,
    monday: widget.weekStartsMonday,
  );

  DateTime get _weekEnd => DateTime(
    _weekStart.year,
    _weekStart.month,
    _weekStart.day + 7,
  );

  bool get _isCurrentWeek =>
      !_weekStart.isAfter(calendarDate(_effectiveNow)) &&
      calendarDate(_effectiveNow).isBefore(_weekEnd);

  List<WorkEntry> get _thisWeek => (_queriedEntries ?? widget.entries)
      .where(
        (entry) =>
            !calendarDate(entry.date).isBefore(_weekStart) &&
            calendarDate(entry.date).isBefore(_weekEnd),
      )
      .toList();

  @override
  void initState() {
    super.initState();
    _refreshQuery();
  }

  @override
  void didUpdateWidget(covariant InsightsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.entries != widget.entries ||
        oldWidget.weekStartsMonday != widget.weekStartsMonday ||
        oldWidget.queryEntries != widget.queryEntries) {
      _queriedEntries = null;
      _queryError = null;
      _refreshQuery();
    }
  }

  void _shiftWeek(int delta) {
    setState(() {
      _weekOffset += delta;
      _selectedDonutIndex = null;
      _queriedEntries = null;
      _queryError = null;
    });
    _refreshQuery();
  }

  void _refreshQuery() {
    final queryEntries = widget.queryEntries;
    if (queryEntries == null) return;
    final version = ++_queryVersion;
    final from = _weekStart.subtract(const Duration(days: 28));
    queryEntries(from: from, through: calendarDate(_effectiveNow))
        .then((entries) {
          if (!mounted || version != _queryVersion) return;
          setState(() {
            _queriedEntries = entries;
            _queryError = null;
          });
        })
        .catchError((error) {
          if (!mounted || version != _queryVersion) return;
          setState(() => _queryError = error);
        });
  }

  @override
  Widget build(BuildContext context) {
    final weekEntries = _thisWeek;
    final totalMinutes = weekEntries.fold(
      0,
      (sum, entry) => sum + entry.minutes,
    );
    final activeDays = activeDaysIn(weekEntries);
    final average = weekEntries.isEmpty
        ? 0
        : totalMinutes ~/ math.max(activeDays, 1);

    final categoryTotals = <String, int>{};
    final projectTotals = <String, int>{};
    for (final entry in weekEntries) {
      categoryTotals.update(
        entry.category,
        (minutes) => minutes + entry.minutes,
        ifAbsent: () => entry.minutes,
      );
      projectTotals.update(
        entry.project,
        (minutes) => minutes + entry.minutes,
        ifAbsent: () => entry.minutes,
      );
    }
    final categories = categoryTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final projects = projectTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final projectColors = [
      isDark ? AppColors.darkCoral : AppColors.coral,
      AppColors.yellow,
      AppColors.lavender,
      AppColors.blue,
      isDark ? AppColors.darkForest : AppColors.forest,
    ];

    final donutSegments = _breakdownMode == _BreakdownMode.category
        ? categories.map((c) => DonutSegment(
              label: c.key,
              value: c.value,
              color: categoryColor(c.key, dark: isDark),
            )).toList()
        : projects.asMap().entries.map((p) => DonutSegment(
              label: p.value.key,
              value: p.value.value,
              color: projectColors[p.key % projectColors.length],
            )).toList();

    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 780),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
            children: [
              Text('Insights', style: Theme.of(context).textTheme.displaySmall),
              const SizedBox(height: 5),
              Text(
                'Patterns from the time you chose to record.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 12),
              _InsightsSummary(
                totalMinutes: totalMinutes,
                entryCount: weekEntries.length,
                activeDays: activeDays,
                goalHours: widget.weeklyGoalHours,
              ),
              if (_queryError != null) ...[
                const SizedBox(height: 12),
                _InsightsQueryError(onRetry: _refreshQuery),
              ],
              const SizedBox(height: 22),
              _WeekNavigator(
                weekStart: _weekStart,
                isCurrentWeek: _isCurrentWeek,
                onPrevious: () => _shiftWeek(-1),
                onNext: _isCurrentWeek ? null : () => _shiftWeek(1),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Theme.of(context).appSurface,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: Theme.of(context).appLine),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          _isCurrentWeek ? 'This week' : 'Week view',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const Spacer(),
                        Text(
                          formatDuration(Duration(minutes: totalMinutes)),
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(color: Theme.of(context).appForest),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    _WeeklyChart(
                      entries: weekEntries,
                      weekStartsMonday: widget.weekStartsMonday,
                      weekStart: _weekStart,
                      now: _effectiveNow,
                      onTapDay: (day) => widget.onOpenTimelineFiltered?.call(
                        from: day,
                        through: day,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _InsightMetric(
                      value: '${weekEntries.length}',
                      label: 'entries',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _InsightMetric(
                      value: formatDuration(Duration(minutes: average)),
                      label: 'avg / active day',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _InsightMetric(
                      value: '$activeDays',
                      label: 'active days',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 30),
              Text(
                'Month view',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              _MonthCalendar(
                entries: widget.entries,
                now: _effectiveNow,
                weekStartsMonday: widget.weekStartsMonday,
                onOpenDay: (day) => widget.onOpenTimelineFiltered?.call(
                  from: day,
                  through: day,
                ),
              ),
              const SizedBox(height: 30),
              Text(
                'Last 4 weeks',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Theme.of(context).appSurface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Theme.of(context).appLine),
                ),
                child: _TrendChart(
                  entries: _queriedEntries ?? widget.entries,
                  anchorWeekStart: _weekStart,
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => showActivityHeatmap(
                  context,
                  widget.entries,
                  now: _effectiveNow,
                ),
                icon: const Icon(Icons.grid_view_rounded),
                label: const Text('Activity heatmap'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(50),
                ),
              ),
              const SizedBox(height: 30),
              Row(
                children: [
                  Text(
                    'Where time went',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const Spacer(),
                  SegmentedButton<_BreakdownMode>(
                    segments: const [
                      ButtonSegment(
                        value: _BreakdownMode.category,
                        label: Text('Category', style: TextStyle(fontSize: 12)),
                      ),
                      ButtonSegment(
                        value: _BreakdownMode.project,
                        label: Text('Project', style: TextStyle(fontSize: 12)),
                      ),
                    ],
                    selected: {_breakdownMode},
                    onSelectionChanged: (selected) {
                      HapticFeedback.selectionClick();
                      setState(() {
                        _breakdownMode = selected.first;
                        _selectedDonutIndex = null;
                      });
                    },
                    style: const ButtonStyle(
                      visualDensity: VisualDensity.compact,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Theme.of(context).appSurface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Theme.of(context).appLine),
                ),
                child: Column(
                  children: [
                    if (totalMinutes > 0) ...[
                      DonutChart(
                        segments: donutSegments,
                        totalMinutes: totalMinutes,
                        selectedIndex: _selectedDonutIndex,
                        onSegmentSelected: (index) {
                          HapticFeedback.selectionClick();
                          setState(() => _selectedDonutIndex = index);
                        },
                      ),
                      const SizedBox(height: 18),
                      const Divider(height: 1),
                      const SizedBox(height: 16),
                    ],
                    _breakdownMode == _BreakdownMode.category
                        ? (categories.isEmpty
                            ? Text(
                                'Log a few entries to see your category breakdown.',
                                style: Theme.of(context).textTheme.bodyMedium,
                              )
                            : Column(
                                children: categories.asMap().entries
                                    .map(
                                      (entry) => Padding(
                                        padding:
                                            const EdgeInsets.only(bottom: 15),
                                        child: _CategoryRow(
                                          category: entry.value.key,
                                          minutes: entry.value.value,
                                          totalMinutes: totalMinutes,
                                          isSelected:
                                              _selectedDonutIndex == entry.key,
                                          onTap: () => widget
                                              .onOpenTimelineFiltered
                                              ?.call(
                                                category: entry.value.key,
                                                from: _weekStart,
                                                through: _weekEnd.subtract(
                                                  const Duration(days: 1),
                                                ),
                                              ),
                                        ),
                                      ),
                                    )
                                    .toList(),
                              ))
                        : (projects.isEmpty
                            ? Text(
                                'Log a few entries to see your project breakdown.',
                                style: Theme.of(context).textTheme.bodyMedium,
                              )
                            : Column(
                                children: projects.asMap().entries
                                    .map(
                                      (entry) => Padding(
                                        padding:
                                            const EdgeInsets.only(bottom: 15),
                                        child: _ProjectRow(
                                          project: entry.value.key,
                                          minutes: entry.value.value,
                                          totalMinutes: totalMinutes,
                                          color: projectColors[
                                              entry.key % projectColors.length],
                                          isSelected:
                                              _selectedDonutIndex == entry.key,
                                          onTap: () => widget
                                              .onOpenTimelineFiltered
                                              ?.call(
                                                project: entry.value.key,
                                                from: _weekStart,
                                                through: _weekEnd.subtract(
                                                  const Duration(days: 1),
                                                ),
                                              ),
                                        ),
                                      ),
                                    )
                                    .toList(),
                              )),
                  ],
                ),
              ),
              const SizedBox(height: 30),
              Text(
                'Time of Day Distribution',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              _TimeOfDayBreakdown(entries: weekEntries),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Theme.of(context).appForestLight,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.lightbulb_outline_rounded,
                      color: Theme.of(context).appForest,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _insightText(categories, projects),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).appForest,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _insightText(
    List<MapEntry<String, int>> categories,
    List<MapEntry<String, int>> projects,
  ) {
    if (categories.isEmpty) {
      return 'Your first entry will give the week a starting point.';
    }
    if (_breakdownMode == _BreakdownMode.project && projects.isNotEmpty) {
      return 'Most of your work went towards "${projects.first.key}". Keep up the momentum!';
    }
    return 'Most of your recorded time went to ${categories.first.key.toLowerCase()}. Keep the rhythm going.';
  }
}

class _TimeOfDayBreakdown extends StatelessWidget {
  const _TimeOfDayBreakdown({required this.entries});

  final List<WorkEntry> entries;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    var morningMinutes = 0;
    var afternoonMinutes = 0;
    var eveningMinutes = 0;

    for (final entry in entries) {
      final hour = entry.date.hour;
      if (hour < 12) {
        morningMinutes += entry.minutes;
      } else if (hour < 17) {
        afternoonMinutes += entry.minutes;
      } else {
        eveningMinutes += entry.minutes;
      }
    }

    final total = morningMinutes + afternoonMinutes + eveningMinutes;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: theme.appSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: theme.appLine),
      ),
      child: total == 0
          ? Text(
              'No activity recorded for this period yet.',
              style: theme.textTheme.bodyMedium,
            )
          : Column(
              children: [
                _TimeOfDayItem(
                  label: 'Morning (before 12 PM)',
                  icon: Icons.wb_twilight_rounded,
                  minutes: morningMinutes,
                  totalMinutes: total,
                  color: AppColors.yellow,
                ),
                const SizedBox(height: 12),
                _TimeOfDayItem(
                  label: 'Afternoon (12 PM - 5 PM)',
                  icon: Icons.wb_sunny_outlined,
                  minutes: afternoonMinutes,
                  totalMinutes: total,
                  color: theme.brightness == Brightness.dark
                      ? AppColors.darkCoral
                      : AppColors.coral,
                ),
                const SizedBox(height: 12),
                _TimeOfDayItem(
                  label: 'Evening & Night (5 PM+)',
                  icon: Icons.bedtime_outlined,
                  minutes: eveningMinutes,
                  totalMinutes: total,
                  color: AppColors.lavender,
                ),
              ],
            ),
    );
  }
}

class _TimeOfDayItem extends StatelessWidget {
  const _TimeOfDayItem({
    required this.label,
    required this.icon,
    required this.minutes,
    required this.totalMinutes,
    required this.color,
  });

  final String label;
  final IconData icon;
  final int minutes;
  final int totalMinutes;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final pct = totalMinutes == 0 ? 0.0 : minutes / totalMinutes;
    final theme = Theme.of(context);

    return Column(
      children: [
        Row(
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 8),
            Text(label, style: theme.textTheme.bodyMedium),
            const Spacer(),
            Text(
              '${(pct * 100).round()}% · ${formatDuration(Duration(minutes: minutes))}',
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: pct,
            minHeight: 6,
            backgroundColor: theme.colorScheme.surfaceContainerHighest,
            valueColor: AlwaysStoppedAnimation(color),
          ),
        ),
      ],
    );
  }
}

class _WeekNavigator extends StatelessWidget {
  const _WeekNavigator({
    required this.weekStart,
    required this.isCurrentWeek,
    required this.onPrevious,
    required this.onNext,
  });

  final DateTime weekStart;
  final bool isCurrentWeek;
  final VoidCallback onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        IconButton(
          onPressed: onPrevious,
          tooltip: 'Previous week',
          icon: const Icon(Icons.chevron_left_rounded),
        ),
        Expanded(
          child: Text(
            _label,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        IconButton(
          onPressed: onNext,
          tooltip: 'Next week',
          icon: isCurrentWeek
              ? Icon(
                  Icons.chevron_right_rounded,
                  color: Theme.of(context).appLine,
                )
              : const Icon(Icons.chevron_right_rounded),
        ),
      ],
    );
  }

  String get _label {
    const months = <String>[
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final end = DateTime(weekStart.year, weekStart.month, weekStart.day + 6);
    return '${months[weekStart.month - 1]} ${weekStart.day} - '
        '${months[end.month - 1]} ${end.day}';
  }
}

class _MonthCalendar extends StatefulWidget {
  const _MonthCalendar({
    required this.entries,
    required this.now,
    required this.weekStartsMonday,
    this.onOpenDay,
  });

  final List<WorkEntry> entries;
  final DateTime now;
  final bool weekStartsMonday;
  final ValueChanged<DateTime>? onOpenDay;

  @override
  State<_MonthCalendar> createState() => _MonthCalendarState();
}

class _MonthCalendarState extends State<_MonthCalendar> {
  int _monthOffset = 0;

  DateTime get _monthStart =>
      DateTime(widget.now.year, widget.now.month - _monthOffset, 1);

  Map<DateTime, int> _minutesByDay(DateTime monthStart, DateTime monthEnd) {
    final minutes = <DateTime, int>{};
    for (final entry in widget.entries) {
      final day = calendarDate(entry.date);
      if (day.isBefore(monthStart) || !day.isBefore(monthEnd)) continue;
      minutes.update(
        day,
        (value) => value + entry.minutes,
        ifAbsent: () => entry.minutes,
      );
    }
    return minutes;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final today = calendarDate(widget.now);
    final monthStart = _monthStart;
    final monthEnd = DateTime(monthStart.year, monthStart.month + 1, 1);
    final minutesByDay = _minutesByDay(monthStart, monthEnd);
    final totalMinutes = minutesByDay.values.fold(
      0,
      (sum, value) => sum + value,
    );
    final activeDays = minutesByDay.length;

    final gridStart = weekStartFor(monthStart, monday: widget.weekStartsMonday);
    final leadingDays = monthStart.difference(gridStart).inDays;
    final daysInMonth = monthEnd.difference(monthStart).inDays;
    final cellCount = ((leadingDays + daysInMonth + 6) ~/ 7) * 7;
    final cells = List.generate(
      cellCount,
      (index) =>
          DateTime(gridStart.year, gridStart.month, gridStart.day + index),
    );

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
      decoration: BoxDecoration(
        color: theme.appSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: theme.appLine),
      ),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                onPressed: () => setState(() => _monthOffset++),
                tooltip: 'Previous month',
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              Expanded(
                child: Text(
                  '${monthName(monthStart.month)} ${monthStart.year}',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              IconButton(
                onPressed: _monthOffset == 0
                    ? null
                    : () => setState(() => _monthOffset--),
                tooltip: 'Next month',
                icon: Icon(
                  Icons.chevron_right_rounded,
                  color: _monthOffset == 0 ? theme.appLine : null,
                ),
              ),
            ],
          ),
          Text(
            activeDays == 0
                ? 'No entries this month yet'
                : '$activeDays active ${activeDays == 1 ? 'day' : 'days'} · '
                      '${formatDuration(Duration(minutes: totalMinutes))}',
            style: theme.textTheme.bodyMedium?.copyWith(fontSize: 12),
          ),
          const SizedBox(height: 14),
          Row(
            children: List.generate(7, (index) {
              final weekday = ((gridStart.weekday - 1 + index) % 7) + 1;
              return Expanded(
                child: Text(
                  shortWeekday(weekday),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontSize: 10,
                    color: theme.appMutedInk,
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 6),
          for (var row = 0; row < cellCount ~/ 7; row++)
            Row(
              children: List.generate(7, (column) {
                final day = cells[row * 7 + column];
                return Expanded(
                  child: _MonthDayCell(
                    key: ValueKey(
                      'month-day-${day.year}-${day.month}-${day.day}',
                    ),
                    day: day,
                    today: today,
                    monthStart: monthStart,
                    minutes: minutesByDay[day] ?? 0,
                    onOpenDay: widget.onOpenDay,
                  ),
                );
              }),
            ),
        ],
      ),
    );
  }
}

class _MonthDayCell extends StatelessWidget {
  const _MonthDayCell({
    required this.day,
    required this.today,
    required this.monthStart,
    required this.minutes,
    this.onOpenDay,
    super.key,
  });

  final DateTime day;
  final DateTime today;
  final DateTime monthStart;
  final int minutes;
  final ValueChanged<DateTime>? onOpenDay;

  String get _compactMinutes {
    if (minutes < 60) return '${minutes}m';
    final hours = minutes / 60;
    if (hours == hours.roundToDouble()) return '${hours.round()}h';
    return '${hours.toStringAsFixed(1)}h';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isCurrentMonth = day.month == monthStart.month;
    final isToday = day == today;
    final isFuture = day.isAfter(today);
    final intensity = minutes == 0
        ? 0.0
        : (0.35 + 0.65 * (minutes / 180)).clamp(0.0, 1.0);
    final base = theme.colorScheme.primary;
    final hasMinutes = minutes > 0;
    final backgroundColor = hasMinutes
        ? base.withValues(alpha: isCurrentMonth ? intensity : intensity * 0.4)
        : theme.colorScheme.surfaceContainerHighest.withValues(
            alpha: isCurrentMonth ? 0.6 : 0.25,
          );
    final contentColor = hasMinutes && intensity > 0.55
        ? theme.appOnForest
        : theme.appMutedInk;
    final tappable = hasMinutes && onOpenDay != null;

    return Tooltip(
      message: isFuture
          ? '${shortDayLabel(day, now: today)} · Upcoming'
          : hasMinutes
          ? '${shortDayLabel(day, now: today)} · '
                '${formatDuration(Duration(minutes: minutes))}'
          : shortDayLabel(day, now: today),
      child: InkWell(
        onTap: tappable ? () => onOpenDay!(day) : null,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          height: 50,
          margin: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: BorderRadius.circular(10),
            border: isToday ? Border.all(color: base, width: 1.4) : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '${day.day}',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontSize: 12,
                  color: isCurrentMonth
                      ? (hasMinutes && intensity > 0.55
                            ? theme.appOnForest
                            : theme.appInk)
                      : theme.appMutedInk.withValues(alpha: 0.6),
                  fontWeight: isToday ? FontWeight.w800 : null,
                ),
              ),
              if (hasMinutes)
                Text(
                  _compactMinutes,
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontSize: 9.5,
                    color: contentColor,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WeeklyChart extends StatelessWidget {
  const _WeeklyChart({
    required this.entries,
    required this.weekStartsMonday,
    required this.weekStart,
    this.now,
    this.onTapDay,
  });

  final List<WorkEntry> entries;
  final bool weekStartsMonday;
  final DateTime weekStart;
  final DateTime? now;
  final ValueChanged<DateTime>? onTapDay;

  @override
  Widget build(BuildContext context) {
    final effectiveNow = now ?? DateTime.now();
    final start = weekStart;
    final startUtc = DateTime.utc(start.year, start.month, start.day);
    final minutesByDay = List<int>.filled(7, 0);
    for (final entry in entries) {
      final entryDay = calendarDate(entry.date);
      final dayIndex = DateTime.utc(
        entryDay.year,
        entryDay.month,
        entryDay.day,
      ).difference(startUtc).inDays;
      if (dayIndex >= 0 && dayIndex < 7) {
        minutesByDay[dayIndex] += entry.minutes;
      }
    }
    final maxMinutes = math.max(
      60,
      minutesByDay.reduce((a, b) => a > b ? a : b),
    );
    const mondayLabels = <String>['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    const sundayLabels = <String>['S', 'M', 'T', 'W', 'T', 'F', 'S'];
    final labels = weekStartsMonday ? mondayLabels : sundayLabels;
    final todayIndex = calendarDate(effectiveNow).difference(start).inDays;

    return SizedBox(
      height: 180,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: List.generate(7, (index) {
          final minutes = minutesByDay[index];
          final isToday =
              index == todayIndex && todayIndex >= 0 && todayIndex < 7;
          final height = minutes == 0
              ? 8.0
              : (18.0 + (96 * minutes / maxMinutes)).toDouble();
          return Expanded(
            child: InkWell(
              onTap: minutes > 0 && onTapDay != null
                  ? () => onTapDay!(start.add(Duration(days: index)))
                  : null,
              borderRadius: BorderRadius.circular(8),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (minutes > 0)
                    Text(
                      formatDuration(Duration(minutes: minutes)),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: 11,
                        color: Theme.of(context).colorScheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    )
                  else
                    const SizedBox(height: 15),
                  const SizedBox(height: 7),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 350),
                    width: 24,
                    height: height,
                    decoration: BoxDecoration(
                      color: isToday
                          ? (Theme.of(context).brightness == Brightness.dark
                              ? AppColors.darkCoral
                              : AppColors.coral)
                          : Theme.of(context).appForestLight,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    labels[index],
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: isToday
                          ? Theme.of(context).colorScheme.primary
                          : Theme.of(context).colorScheme.onSurfaceVariant,
                      fontWeight: isToday ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }
}

class _TrendChart extends StatelessWidget {
  const _TrendChart({
    required this.entries,
    required this.anchorWeekStart,
  });

  final List<WorkEntry> entries;
  final DateTime anchorWeekStart;

  @override
  Widget build(BuildContext context) {
    final weeks = <List<WorkEntry>>[];
    for (var offset = 3; offset >= 0; offset--) {
      final start = DateTime(
        anchorWeekStart.year,
        anchorWeekStart.month,
        anchorWeekStart.day - offset * 7,
      );
      final end = DateTime(start.year, start.month, start.day + 7);
      weeks.add(
        entries
            .where(
              (entry) =>
                  !calendarDate(entry.date).isBefore(start) &&
                  calendarDate(entry.date).isBefore(end),
            )
            .toList(),
      );
    }

    final totals = weeks
        .map(
          (week) => week.fold(0, (sum, entry) => sum + entry.minutes),
        )
        .toList();
    final maxMinutes = math.max(60, totals.reduce((a, b) => a > b ? a : b));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: List.generate(4, (index) {
            final total = totals[index];
            final isAnchor = index == 3;
            final height = total == 0
                ? 8.0
                : (14.0 + (48 * total / maxMinutes)).toDouble();
            return Expanded(
              child: Column(
                children: [
                  if (total > 0)
                    Text(
                      formatDuration(Duration(minutes: total)),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: 10,
                        color: Theme.of(context).appForest,
                        fontWeight: FontWeight.w700,
                      ),
                    )
                  else
                    const SizedBox(height: 15),
                  const SizedBox(height: 7),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 350),
                    height: height,
                    decoration: BoxDecoration(
                      color: isAnchor
                          ? (Theme.of(context).brightness == Brightness.dark
                              ? AppColors.darkCoral
                              : AppColors.coral)
                          : Theme.of(context).appForestLight,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    _weekLabel(weeks[index], index),
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontSize: 10,
                      color: isAnchor
                          ? Theme.of(context).appForest
                          : Theme.of(context).appMutedInk,
                      fontWeight: isAnchor ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            );
          }),
        ),
      ],
    );
  }

  String _weekLabel(List<WorkEntry> weekEntries, int index) {
    if (weekEntries.isEmpty) return 'W${index + 1}';
    final first = weekEntries
        .map((entry) => calendarDate(entry.date))
        .reduce((a, b) => a.isBefore(b) ? a : b);
    return '${first.month}/${first.day}';
  }
}

class _InsightMetric extends StatelessWidget {
  const _InsightMetric({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 15),
      decoration: BoxDecoration(
        color: theme.appSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: theme.appLine),
      ),
      child: Column(
        children: [
          Text(value, style: theme.textTheme.titleLarge),
          const SizedBox(height: 3),
          Text(
            label,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({
    required this.category,
    required this.minutes,
    required this.totalMinutes,
    this.isSelected = false,
    this.onTap,
  });

  final String category;
  final int minutes;
  final int totalMinutes;
  final bool isSelected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final percentage = totalMinutes == 0 ? 0.0 : minutes / totalMinutes;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: isSelected
              ? Theme.of(context).appForestLight.withValues(alpha: 0.4)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: categoryColor(
                      category,
                      dark: Theme.of(context).brightness == Brightness.dark,
                    ),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 9),
                Text(category, style: Theme.of(context).textTheme.titleMedium),
                const Spacer(),
                Text(
                  '${(percentage * 100).round()}%  ·  ${formatDuration(Duration(minutes: minutes))}',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                if (onTap != null) ...[
                  const SizedBox(width: 4),
                  Icon(
                    Icons.arrow_forward_rounded,
                    size: 16,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ],
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(5),
              child: LinearProgressIndicator(
                value: percentage,
                minHeight: 7,
                backgroundColor:
                    Theme.of(context).colorScheme.surfaceContainerHighest,
                valueColor: AlwaysStoppedAnimation(
                  categoryColor(
                    category,
                    dark: Theme.of(context).brightness == Brightness.dark,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProjectRow extends StatelessWidget {
  const _ProjectRow({
    required this.project,
    required this.minutes,
    required this.totalMinutes,
    required this.color,
    this.isSelected = false,
    this.onTap,
  });

  final String project;
  final int minutes;
  final int totalMinutes;
  final Color color;
  final bool isSelected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final percentage = totalMinutes == 0 ? 0.0 : minutes / totalMinutes;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: isSelected
              ? Theme.of(context).appForestLight.withValues(alpha: 0.4)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          children: [
            Row(
              children: [
                Icon(
                  Icons.folder_outlined,
                  size: 15,
                  color: color,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    project,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${(percentage * 100).round()}%  ·  ${formatDuration(Duration(minutes: minutes))}',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                if (onTap != null) ...[
                  const SizedBox(width: 4),
                  Icon(
                    Icons.arrow_forward_rounded,
                    size: 16,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ],
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(5),
              child: LinearProgressIndicator(
                value: percentage,
                minHeight: 7,
                backgroundColor:
                    Theme.of(context).colorScheme.surfaceContainerHighest,
                valueColor: AlwaysStoppedAnimation(color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InsightsQueryError extends StatelessWidget {
  const _InsightsQueryError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.yellow.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(Icons.storage_outlined, color: theme.appForest),
          const SizedBox(width: 10),
          const Expanded(child: Text('Insights could not refresh.')),
          TextButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }
}

class _InsightsSummary extends StatelessWidget {
  const _InsightsSummary({
    required this.totalMinutes,
    required this.entryCount,
    required this.activeDays,
    this.goalHours = 0,
  });

  final int totalMinutes;
  final int entryCount;
  final int activeDays;
  final int goalHours;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    String subtitle;
    if (entryCount == 0) {
      subtitle = 'Your week is ready for its first entry.';
    } else if (goalHours > 0) {
      final goalMinutes = goalHours * 60;
      final pct = ((totalMinutes / goalMinutes) * 100).round();
      subtitle =
          '$activeDays active ${activeDays == 1 ? 'day' : 'days'}  ·  ${formatDuration(Duration(minutes: totalMinutes))} logged ($pct% of ${goalHours}h goal)';
    } else {
      subtitle =
          '$activeDays active ${activeDays == 1 ? 'day' : 'days'}  ·  ${formatDuration(Duration(minutes: totalMinutes))} logged';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      decoration: BoxDecoration(
        color: theme.appForestLight,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(Icons.insights_outlined, color: theme.appForest),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              subtitle,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.appForest,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
