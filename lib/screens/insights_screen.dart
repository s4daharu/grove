import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/work_entry.dart';
import '../theme/app_theme.dart';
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
                      setState(() => _breakdownMode = selected.first);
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
                child: _breakdownMode == _BreakdownMode.category
                    ? (categories.isEmpty
                        ? Text(
                            'Log a few entries to see your category breakdown.',
                            style: Theme.of(context).textTheme.bodyMedium,
                          )
                        : Column(
                            children: categories
                                .map(
                                  (item) => Padding(
                                    padding: const EdgeInsets.only(bottom: 15),
                                    child: _CategoryRow(
                                      category: item.key,
                                      minutes: item.value,
                                      totalMinutes: totalMinutes,
                                      onTap: () => widget
                                          .onOpenTimelineFiltered
                                          ?.call(
                                            category: item.key,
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
                            children: projects
                                .map(
                                  (item) => Padding(
                                    padding: const EdgeInsets.only(bottom: 15),
                                    child: _ProjectRow(
                                      project: item.key,
                                      minutes: item.value,
                                      totalMinutes: totalMinutes,
                                      onTap: () => widget
                                          .onOpenTimelineFiltered
                                          ?.call(
                                            project: item.key,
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
              ),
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
    final end = weekStart.add(const Duration(days: 6));
    return '${months[weekStart.month - 1]} ${weekStart.day} - '
        '${months[end.month - 1]} ${end.day}';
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
                          ? AppColors.coral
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
                          ? AppColors.coral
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
    this.onTap,
  });

  final String category;
  final int minutes;
  final int totalMinutes;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final percentage = totalMinutes == 0 ? 0.0 : minutes / totalMinutes;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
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
              backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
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
    );
  }
}

class _ProjectRow extends StatelessWidget {
  const _ProjectRow({
    required this.project,
    required this.minutes,
    required this.totalMinutes,
    this.onTap,
  });

  final String project;
  final int minutes;
  final int totalMinutes;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final percentage = totalMinutes == 0 ? 0.0 : minutes / totalMinutes;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Column(
        children: [
          Row(
            children: [
              Icon(
                Icons.folder_outlined,
                size: 15,
                color: Theme.of(context).appForest,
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
              backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
              valueColor: AlwaysStoppedAnimation(Theme.of(context).appForest),
            ),
          ),
        ],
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
