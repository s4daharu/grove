import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/work_entry.dart';
import '../theme/app_theme.dart';
import '../widgets/work_entry_tile.dart';

class InsightsScreen extends StatefulWidget {
  const InsightsScreen({
    required this.entries,
    required this.weeklyGoalHours,
    required this.weekStartsMonday,
    this.includeDemoData = false,
    this.queryEntries,
    super.key,
  });

  final List<WorkEntry> entries;
  final int weeklyGoalHours;
  final bool weekStartsMonday;
  final bool includeDemoData;
  final Future<List<WorkEntry>> Function({
    DateTime? from,
    DateTime? through,
    String? project,
    String? category,
    String? search,
    bool includeDemo,
  })?
  queryEntries;

  @override
  State<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends State<InsightsScreen> {
  List<WorkEntry>? _queriedEntries;
  Object? _queryError;
  int _queryVersion = 0;

  DateTime get _weekStart {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final daysFromStart = widget.weekStartsMonday
        ? today.weekday - 1
        : today.weekday % 7;
    return DateTime(today.year, today.month, today.day - daysFromStart);
  }

  List<WorkEntry> get _thisWeek => (_queriedEntries ?? widget.entries)
      .where(
        (entry) =>
            !calendarDate(entry.date).isBefore(_weekStart) &&
            calendarDate(entry.date).isBefore(
              DateTime(_weekStart.year, _weekStart.month, _weekStart.day + 7),
            ) &&
            !calendarDate(entry.date).isAfter(calendarDate(DateTime.now())),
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
        oldWidget.includeDemoData != widget.includeDemoData ||
        oldWidget.queryEntries != widget.queryEntries) {
      _queriedEntries = null;
      _queryError = null;
      _refreshQuery();
    }
  }

  void _refreshQuery() {
    final queryEntries = widget.queryEntries;
    if (queryEntries == null) return;
    final version = ++_queryVersion;
    queryEntries(
          from: _weekStart,
          through: calendarDate(DateTime.now()),
          includeDemo: widget.includeDemoData,
        )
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
    final average = weekEntries.isEmpty
        ? 0
        : totalMinutes ~/ math.max(_activeDays(weekEntries), 1);
    final categoryTotals = <String, int>{};
    for (final entry in weekEntries) {
      categoryTotals.update(
        entry.category,
        (minutes) => minutes + entry.minutes,
        ifAbsent: () => entry.minutes,
      );
    }
    final categories = categoryTotals.entries.toList()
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
                activeDays: _activeDays(weekEntries),
              ),
              if (_queryError != null) ...[
                const SizedBox(height: 12),
                _InsightsQueryError(onRetry: _refreshQuery),
              ],
              const SizedBox(height: 22),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: AppColors.line),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'This week',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const Spacer(),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              formatDuration(Duration(minutes: totalMinutes)),
                              style: Theme.of(context).textTheme.titleLarge
                                  ?.copyWith(color: AppColors.forest),
                            ),
                            Text(
                              'of ${widget.weeklyGoalHours}h goal',
                              style: Theme.of(
                                context,
                              ).textTheme.bodyMedium?.copyWith(fontSize: 11),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    _WeeklyChart(
                      entries: weekEntries,
                      weekStartsMonday: widget.weekStartsMonday,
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
                      label: 'avg / weekday',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _InsightMetric(
                      value: '${_activeDays(weekEntries)}',
                      label: 'active days',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 30),
              Text(
                'Where time went',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.line),
                ),
                child: categories.isEmpty
                    ? Text(
                        'Log a few entries to see your breakdown.',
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
                                ),
                              ),
                            )
                            .toList(),
                      ),
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppColors.forestLight,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.lightbulb_outline_rounded,
                      color: AppColors.forest,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _insightText(categories),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppColors.forest,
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

  int _activeDays(List<WorkEntry> weekEntries) {
    return weekEntries
        .map(
          (entry) => '${entry.date.year}-${entry.date.month}-${entry.date.day}',
        )
        .toSet()
        .length;
  }

  String _insightText(List<MapEntry<String, int>> categories) {
    if (categories.isEmpty) {
      return 'Your first entry will give the week a starting point.';
    }
    return 'Most of your recorded time went to ${categories.first.key.toLowerCase()}. Keep the rhythm going.';
  }
}

class _WeeklyChart extends StatelessWidget {
  const _WeeklyChart({required this.entries, required this.weekStartsMonday});

  final List<WorkEntry> entries;
  final bool weekStartsMonday;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final daysFromStart = weekStartsMonday
        ? today.weekday - 1
        : today.weekday % 7;
    final start = DateTime(today.year, today.month, today.day - daysFromStart);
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

    return SizedBox(
      height: 180,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: List.generate(7, (index) {
          final minutes = minutesByDay[index];
          final isToday =
              index == (weekStartsMonday ? now.weekday - 1 : now.weekday % 7);
          final height = minutes == 0
              ? 8.0
              : (18.0 + (96 * minutes / maxMinutes)).toDouble();
          return Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (minutes > 0)
                  Text(
                    formatDuration(Duration(minutes: minutes)),
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontSize: 11,
                      color: AppColors.forest,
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
                    color: isToday ? AppColors.coral : AppColors.forestLight,
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  labels[index],
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: isToday ? AppColors.forest : AppColors.mutedInk,
                    fontWeight: isToday ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }
}

class _InsightMetric extends StatelessWidget {
  const _InsightMetric({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 15),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        children: [
          Text(value, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 3),
          Text(
            label,
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(fontSize: 12),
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
  });

  final String category;
  final int minutes;
  final int totalMinutes;

  @override
  Widget build(BuildContext context) {
    final percentage = totalMinutes == 0 ? 0.0 : minutes / totalMinutes;
    return Column(
      children: [
        Row(
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: categoryColor(category),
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
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(5),
          child: LinearProgressIndicator(
            value: percentage,
            minHeight: 7,
            backgroundColor: AppColors.paper,
            valueColor: AlwaysStoppedAnimation(categoryColor(category)),
          ),
        ),
      ],
    );
  }
}

class _InsightsQueryError extends StatelessWidget {
  const _InsightsQueryError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.yellow.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          const Icon(Icons.storage_outlined, color: AppColors.forest),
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
  });

  final int totalMinutes;
  final int entryCount;
  final int activeDays;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      decoration: BoxDecoration(
        color: AppColors.forestLight,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          const Icon(Icons.insights_outlined, color: AppColors.forest),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              entryCount == 0
                  ? 'Your week is ready for its first entry.'
                  : '$activeDays active ${activeDays == 1 ? 'day' : 'days'}  ·  ${formatDuration(Duration(minutes: totalMinutes))} logged',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: AppColors.forest,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
