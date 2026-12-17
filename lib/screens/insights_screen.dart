import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/work_entry.dart';
import '../theme/app_theme.dart';
import '../widgets/ui/grove_card.dart';
import '../widgets/ui/grove_sliver_header.dart';
import '../widgets/ui/segmented_pill.dart';
import '../widgets/animated_count.dart';
import '../widgets/ui/inline_banner.dart';
import '../widgets/activity_heatmap.dart';
import '../widgets/donut_chart.dart';
import '../widgets/work_entry_tile.dart';

enum _BreakdownMode { category, project }

// A civil-day offset, not elapsed hours (which change on DST transitions).
DateTime _shiftDay(DateTime date, int days) =>
    DateTime(date.year, date.month, date.day + days);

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
  State<InsightsScreen> createState() => InsightsScreenState();
}

class InsightsScreenState extends State<InsightsScreen> {
  final _scrollController = ScrollController();
  List<WorkEntry>? _queriedEntries;
  Object? _queryError;
  int _queryVersion = 0;
  int _weekOffset = 0;
  _BreakdownMode _breakdownMode = _BreakdownMode.category;
  String? _selectedBreakdownLabel;
  List<WorkEntry>? _aggregateSource;
  DateTime? _aggregateWeek;
  DateTime? _aggregateToday;
  _WeekSummary? _cachedSummary;
  Object? _viewSignature;
  Widget? _cachedView;

  _WeekSummary get _summary {
    final source = _queriedEntries ?? widget.entries;
    final week = _weekStart;
    final today = calendarDate(_effectiveNow);
    if (!identical(source, _aggregateSource) ||
        week != _aggregateWeek ||
        today != _aggregateToday) {
      _aggregateSource = source;
      _aggregateWeek = week;
      _aggregateToday = today;
      _cachedSummary = _WeekSummary(source, week, today: today);
    }
    return _cachedSummary!;
  }

  DateTime get _effectiveNow => (widget.now ?? DateTime.now()).toLocal();

  DateTime get _anchorDay => DateTime(
    _effectiveNow.year,
    _effectiveNow.month,
    _effectiveNow.day + _weekOffset * 7,
  );

  DateTime get _weekStart =>
      weekStartFor(_anchorDay, monday: widget.weekStartsMonday);

  DateTime get _weekEnd =>
      DateTime(_weekStart.year, _weekStart.month, _weekStart.day + 7);

  DateTime get _lastDayOfWeek =>
      DateTime(_weekEnd.year, _weekEnd.month, _weekEnd.day - 1);

  VoidCallback? _openBreakdown({String? category, String? project}) {
    if (widget.onOpenTimelineFiltered == null) return null;
    return () => widget.onOpenTimelineFiltered?.call(
      category: category,
      project: project,
      from: _weekStart,
      through: _lastDayOfWeek,
    );
  }

  ValueChanged<DateTime>? get _openDay => widget.onOpenTimelineFiltered == null
      ? null
      : (day) => widget.onOpenTimelineFiltered?.call(from: day, through: day);

  bool get _isCurrentWeek =>
      !_weekStart.isAfter(calendarDate(_effectiveNow)) &&
      calendarDate(_effectiveNow).isBefore(_weekEnd);

  @override
  void initState() {
    super.initState();
    _refreshQuery();
  }

  @override
  void didUpdateWidget(covariant InsightsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final calendarChanged =
        oldWidget.weekStartsMonday != widget.weekStartsMonday ||
        oldWidget.now != widget.now;
    if (calendarChanged) _selectedBreakdownLabel = null;
    if (oldWidget.entries != widget.entries ||
        calendarChanged ||
        oldWidget.queryEntries != widget.queryEntries) {
      _queriedEntries = null;
      _queryError = null;
      _refreshQuery();
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  /// The explicit link from Today should never reopen a historical week.
  /// Regular tab switches still preserve browsing position.
  void showCurrentWeek() {
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
    if (_weekOffset != 0) _shiftWeek(-_weekOffset);
  }

  void _shiftWeek(int delta) {
    setState(() {
      _weekOffset += delta;
      _selectedBreakdownLabel = null;
      _queriedEntries = null;
      _queryError = null;
    });
    _refreshQuery();
  }

  void _refreshQuery() {
    final version = ++_queryVersion;
    final queryEntries = widget.queryEntries;
    if (queryEntries == null) return;
    final from = DateTime(
      _weekStart.year,
      _weekStart.month,
      _weekStart.day - 28,
    );
    final today = calendarDate(_effectiveNow);
    final lastDay = _lastDayOfWeek;
    Future.sync(
          () => queryEntries(
            from: from,
            through: lastDay.isAfter(today) ? today : lastDay,
          ),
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
    // The shell also listens to timer ticks. Reuse unchanged chart subtrees
    // rather than re-aggregating/repainting them once per second.
    final signature = (
      widget.entries,
      _queriedEntries,
      _weekStart,
      calendarDate(_effectiveNow),
      _breakdownMode,
      _selectedBreakdownLabel,
      widget.onOpenTimelineFiltered != null,
      _queryError,
      widget.weeklyGoalHours,
      widget.weekStartsMonday,
      Theme.of(context),
      MediaQuery.of(context),
    );
    if (signature == _viewSignature && _cachedView != null) return _cachedView!;
    final summary = _summary;
    final weekEntries = summary.entries;
    final totalMinutes = summary.totalMinutes;
    final activeDays = summary.activeDays;
    final categories = summary.categories;
    final projects = summary.projects;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final g = Theme.of(context).grove;
    final projectColors = [
      for (final project in projects) g.projectColor(project.key),
    ];

    final donutSegments = _breakdownMode == _BreakdownMode.category
        ? categories
              .map(
                (c) => DonutSegment(
                  label: c.key,
                  value: c.value,
                  color: categoryColor(c.key, dark: isDark),
                ),
              )
              .toList()
        : projects
              .asMap()
              .entries
              .map(
                (p) => DonutSegment(
                  label: p.value.key,
                  value: p.value.value,
                  color: projectColors[p.key % projectColors.length],
                ),
              )
              .toList();

    final selectedPosition = donutSegments.indexWhere(
      (segment) => segment.label == _selectedBreakdownLabel,
    );
    final selectedIndex = donutSegments.length < 2 || selectedPosition < 0
        ? null
        : selectedPosition;

    final view = SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.sizeOf(context).width >= 840 ? 1200 : 640,
          ),
          child: CustomScrollView(
            controller: _scrollController,
            slivers: [
              GroveSliverHeader(
                title: 'Insights',
                pinnedBottom: PreferredSize(
                  preferredSize: Size.fromHeight(
                    math.max(
                      56,
                      MediaQuery.textScalerOf(context).scale(24) * 2.8,
                    ),
                  ),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: Space.gutter(context),
                    ),
                    child: _WeekNavigator(
                      weekStart: _weekStart,
                      onPrevious: () => _shiftWeek(-1),
                      onNext: _isCurrentWeek ? null : () => _shiftWeek(1),
                    ),
                  ),
                ),
              ),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  Space.gutter(context),
                  0,
                  Space.gutter(context),
                  28 + MediaQuery.paddingOf(context).bottom,
                ),
                sliver: SliverToBoxAdapter(
                  child: _InsightsLayout(
                    children: [
                      const SizedBox(height: 12),
                      _InsightsSummary(
                        totalMinutes: totalMinutes,
                        entryCount: weekEntries.length,
                        activeDays: activeDays,
                        goalHours: widget.weeklyGoalHours,
                        comparison: summary.comparison,
                        isCurrentWeek: _isCurrentWeek,
                      ),
                      if (_queryError != null) ...[
                        const SizedBox(height: 12),
                        _InsightsQueryError(onRetry: _refreshQuery),
                      ],
                      if (summary.busiestDay case (
                        final day,
                        final minutes,
                      )) ...[
                        const SizedBox(height: Space.s2),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: Space.s1,
                          ),
                          child: Text(
                            'Busiest day: ${shortWeekday(day.weekday)} · '
                            '${formatDuration(Duration(minutes: minutes))}',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ),
                      ],
                      const SizedBox(height: Space.s4),
                      _InsightSection(
                        children: [
                          GroveCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.baseline,
                                  textBaseline: TextBaseline.alphabetic,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'Daily rhythm',
                                        style: Theme.of(
                                          context,
                                        ).textTheme.titleLarge,
                                      ),
                                    ),
                                    const SizedBox(width: Space.s2),
                                    Expanded(
                                      child: Text(
                                        'Hours logged',
                                        textAlign: TextAlign.end,
                                        style: Theme.of(
                                          context,
                                        ).textTheme.bodyMedium,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: Space.s2),
                                _WeeklyChart(
                                  entries: weekEntries,
                                  weekStart: _weekStart,
                                  now: _effectiveNow,
                                  onTapDay: _openDay,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 30),
                      _InsightSection(
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Where time went',
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                              const SizedBox(height: 12),
                              SegmentedPill<_BreakdownMode>(
                                options: const {
                                  _BreakdownMode.category: 'Category',
                                  _BreakdownMode.project: 'Project',
                                },
                                value: _breakdownMode,
                                onChanged: (selected) {
                                  HapticFeedback.selectionClick();
                                  setState(() {
                                    _breakdownMode = selected;
                                    _selectedBreakdownLabel = null;
                                  });
                                },
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          GroveCard(
                            child: Column(
                              children: [
                                if (totalMinutes > 0 &&
                                    donutSegments.length > 1) ...[
                                  Semantics(
                                    label:
                                        'Time breakdown: ${donutSegments.map((segment) => '${segment.label}: ${formatDuration(Duration(minutes: segment.value))}').join(', ')}',
                                    child: DonutChart(
                                      segments: donutSegments,
                                      totalMinutes: totalMinutes,
                                      selectedIndex: selectedIndex,
                                      onSegmentSelected: (index) {
                                        HapticFeedback.selectionClick();
                                        setState(
                                          () => _selectedBreakdownLabel =
                                              index == null
                                              ? null
                                              : donutSegments[index].label,
                                        );
                                      },
                                    ),
                                  ),
                                  const SizedBox(height: 18),
                                  const Divider(height: 1),
                                  const SizedBox(height: 16),
                                ],
                                _breakdownMode == _BreakdownMode.category
                                    ? (categories.isEmpty
                                          ? Text(
                                              'Log a few entries to see your category breakdown.',
                                              style: Theme.of(
                                                context,
                                              ).textTheme.bodyMedium,
                                            )
                                          : Column(
                                              children: categories
                                                  .asMap()
                                                  .entries
                                                  .map(
                                                    (entry) => Padding(
                                                      padding:
                                                          const EdgeInsets.only(
                                                            bottom: 15,
                                                          ),
                                                      child: _CategoryRow(
                                                        category:
                                                            entry.value.key,
                                                        minutes:
                                                            entry.value.value,
                                                        totalMinutes:
                                                            totalMinutes,
                                                        isSelected:
                                                            selectedIndex ==
                                                            entry.key,
                                                        onTap: _openBreakdown(
                                                          category:
                                                              entry.value.key,
                                                        ),
                                                      ),
                                                    ),
                                                  )
                                                  .toList(),
                                            ))
                                    : (projects.isEmpty
                                          ? Text(
                                              'Log a few entries to see your project breakdown.',
                                              style: Theme.of(
                                                context,
                                              ).textTheme.bodyMedium,
                                            )
                                          : Column(
                                              children: projects
                                                  .asMap()
                                                  .entries
                                                  .map(
                                                    (entry) => Padding(
                                                      padding:
                                                          const EdgeInsets.only(
                                                            bottom: 15,
                                                          ),
                                                      child: _ProjectRow(
                                                        project:
                                                            entry.value.key,
                                                        minutes:
                                                            entry.value.value,
                                                        totalMinutes:
                                                            totalMinutes,
                                                        color:
                                                            projectColors[entry
                                                                    .key %
                                                                projectColors
                                                                    .length],
                                                        isSelected:
                                                            selectedIndex ==
                                                            entry.key,
                                                        onTap: _openBreakdown(
                                                          project:
                                                              entry.value.key,
                                                        ),
                                                      ),
                                                    ),
                                                  )
                                                  .toList(),
                                            )),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 30),
                      _InsightSection(
                        children: [
                          Text(
                            'Trend · last 4 weeks',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 12),
                          GroveCard(
                            child: _TrendChart(
                              entries: _queriedEntries ?? widget.entries,
                              anchorWeekStart: _weekStart,
                              today: calendarDate(_effectiveNow),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 28),
                      _InsightSection(
                        children: [
                          Text(
                            'Month view',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 12),
                          _MonthCalendar(
                            entries: widget.entries,
                            now: _effectiveNow,
                            weekStartsMonday: widget.weekStartsMonday,
                            onOpenDay: _openDay,
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      OutlinedButton.icon(
                        onPressed: () => showActivityHeatmap(
                          context,
                          widget.entries,
                          now: _effectiveNow,
                        ),
                        icon: const Icon(Icons.grid_view_rounded),
                        label: const Text('Activity heatmap'),
                      ),
                      const SizedBox(height: 28),
                      _InsightSection(
                        children: [
                          Text(
                            'Weekday pattern',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 12),
                          _WeekdayPattern(
                            entries: _queriedEntries ?? widget.entries,
                            weekStart: _weekStart,
                            today: calendarDate(_effectiveNow),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    _viewSignature = signature;
    _cachedView = view;
    return view;
  }
}

class _InsightSection extends StatelessWidget {
  const _InsightSection({required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: children,
  );
}

class _InsightsLayout extends StatelessWidget {
  const _InsightsLayout({required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      if (constraints.maxWidth < 700) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        );
      }
      final rows = <Widget>[];
      Widget? pending;
      void flush() {
        if (pending == null) return;
        rows.add(pending!);
        rows.add(const SizedBox(height: 28));
        pending = null;
      }

      for (final child in children) {
        if (child is SizedBox) continue;
        if (child is _InsightSection) {
          if (pending == null) {
            pending = child;
          } else {
            rows.add(
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: pending!),
                  const SizedBox(width: 28),
                  Expanded(child: child),
                ],
              ),
            );
            rows.add(const SizedBox(height: 28));
            pending = null;
          }
        } else {
          flush();
          rows.add(child);
          rows.add(const SizedBox(height: 28));
        }
      }
      flush();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: rows,
      );
    },
  );
}

class _WeekSummary {
  _WeekSummary(
    List<WorkEntry> source,
    DateTime start, {
    required DateTime today,
  }) {
    final end = _shiftDay(start, 7);
    final previous = _shiftDay(start, -7);
    final inProgress = today.isBefore(end);
    // The headline includes today's logged time; the comparison uses only
    // completed days. Entries have dates, not reliable time-of-day intervals.
    final visibleEnd = inProgress ? _shiftDay(today, 1) : end;
    final comparisonEnd = inProgress ? today : end;
    final previousComparisonEnd = _shiftDay(comparisonEnd, -7);
    var comparableMinutes = 0;
    var previousMinutes = 0;
    final categoryTotals = <String, int>{};
    final projectTotals = <String, int>{};
    final minutesByDay = <DateTime, int>{};
    for (final entry in source) {
      final day = calendarDate(entry.date);
      if (!day.isBefore(start) && day.isBefore(visibleEnd)) {
        entries.add(entry);
        totalMinutes += entry.minutes;
        if (day.isBefore(comparisonEnd)) comparableMinutes += entry.minutes;
        minutesByDay.update(
          day,
          (value) => value + entry.minutes,
          ifAbsent: () => entry.minutes,
        );
        categoryTotals.update(
          entry.category,
          (value) => value + entry.minutes,
          ifAbsent: () => entry.minutes,
        );
        projectTotals.update(
          entry.project,
          (value) => value + entry.minutes,
          ifAbsent: () => entry.minutes,
        );
      } else if (!day.isBefore(previous) &&
          day.isBefore(previousComparisonEnd)) {
        previousMinutes += entry.minutes;
      }
    }
    if (comparisonEnd.isAfter(start) &&
        (comparableMinutes > 0 || previousMinutes > 0)) {
      comparison = (
        period: inProgress
            ? 'Through ${shortWeekday(_shiftDay(comparisonEnd, -1).weekday)} '
                  '· same days last week'
            : 'Compared with the previous week',
        totals: _describeComparison(comparableMinutes, previousMinutes),
      );
    }
    activeDays = minutesByDay.length;
    if (activeDays > 1) {
      final rankedDays = minutesByDay.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      if (rankedDays.first.value > rankedDays[1].value) {
        busiestDay = (rankedDays.first.key, rankedDays.first.value);
      }
    }
    categories = categoryTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    projects = projectTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
  }
  final entries = <WorkEntry>[];
  int totalMinutes = 0, activeDays = 0;
  ({String period, String totals})? comparison;
  (DateTime, int)? busiestDay;
  late final List<MapEntry<String, int>> categories, projects;
}

String _describeComparison(int current, int previous) {
  final totals =
      '${formatDuration(Duration(minutes: current))} vs '
      '${formatDuration(Duration(minutes: previous))}';
  if (previous == 0) return totals;
  final difference = current - previous;
  final percent = (difference.abs() / previous * 100).round();
  if (percent == 0) return '$totals · 0% change';
  final direction = difference > 0 ? 'more' : 'less';
  return '$totals · $percent% $direction';
}

class _WeekdayPattern extends StatelessWidget {
  const _WeekdayPattern({
    required this.entries,
    required this.weekStart,
    required this.today,
  });

  final List<WorkEntry> entries;
  final DateTime weekStart;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final totals = List<int>.filled(7, 0);
    final beginning = _shiftDay(weekStart, -28);
    final weekEnd = _shiftDay(weekStart, 7);
    final end = today.isBefore(weekEnd) ? today : weekEnd;
    final occurrences = List<int>.filled(7, 0);
    for (var day = beginning; day.isBefore(end); day = _shiftDay(day, 1)) {
      occurrences[day.weekday - 1]++;
    }
    for (final entry in entries) {
      final day = calendarDate(entry.date);
      if (!day.isBefore(beginning) && day.isBefore(end)) {
        totals[day.weekday - 1] += entry.minutes;
      }
    }
    final averages = [
      for (var i = 0; i < 7; i++)
        occurrences[i] == 0 ? 0 : totals[i] ~/ occurrences[i],
    ];
    final total = totals.fold(0, (sum, value) => sum + value);
    final maxMinutes = math.max(1, averages.reduce(math.max));
    final localizations = MaterialLocalizations.of(context);
    final period =
        '${localizations.formatShortMonthDay(beginning)} – '
        '${localizations.formatShortMonthDay(_shiftDay(end, -1))}';
    return GroveCard(
      child: total == 0
          ? Text(
              'Log a few entries to see your busiest days.',
              style: theme.textTheme.bodyMedium,
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Average per weekday · $period',
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: Space.s2),
                for (var day = 0; day < 7; day++)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Semantics(
                      label:
                          '${shortWeekday(day + 1)} average '
                          '${averages[day]} minutes',
                      child: Row(
                        children: [
                          SizedBox(
                            width: 40,
                            child: Text(shortWeekday(day + 1)),
                          ),
                          Expanded(
                            child: LinearProgressIndicator(
                              value: averages[day] / maxMinutes,
                              minHeight: 6,
                              borderRadius: BorderRadius.circular(Radii.xs),
                              backgroundColor: theme.grove.brandSoft,
                              color: theme.grove.brand,
                            ),
                          ),
                          const SizedBox(width: 12),
                          SizedBox(
                            width: 68,
                            child: Text(
                              formatDuration(Duration(minutes: averages[day])),
                              textAlign: TextAlign.end,
                              style: AppText.caption,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

class _WeekNavigator extends StatelessWidget {
  const _WeekNavigator({
    required this.weekStart,
    required this.onPrevious,
    required this.onNext,
  });

  final DateTime weekStart;
  final VoidCallback onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final g = Theme.of(context).grove;
    final buttonStyle = IconButton.styleFrom(
      minimumSize: const Size.square(48),
      foregroundColor: g.ink,
      backgroundColor: g.surface,
      side: BorderSide(color: g.hairline),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.sm),
      ),
    );
    return Row(
      children: [
        IconButton.outlined(
          style: buttonStyle,
          onPressed: onPrevious,
          tooltip: 'Previous week',
          icon: const Icon(Icons.chevron_left_rounded),
        ),
        const SizedBox(width: Space.s2),
        Expanded(
          child: Text(
            _label,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        const SizedBox(width: Space.s2),
        IconButton.outlined(
          style: buttonStyle,
          onPressed: onNext,
          tooltip: 'Next week',
          icon: const Icon(Icons.chevron_right_rounded),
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
    final leadingDays = (monthStart.weekday - gridStart.weekday + 7) % 7;
    final daysInMonth = DateTime(monthStart.year, monthStart.month + 1, 0).day;
    final cellCount = ((leadingDays + daysInMonth + 6) ~/ 7) * 7;
    final cells = List.generate(
      cellCount,
      (index) =>
          DateTime(gridStart.year, gridStart.month, gridStart.day + index),
    );

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: theme.appSurface,
        borderRadius: BorderRadius.circular(Radii.lg),
        border: Border.all(color: theme.appLine),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.s3),
            child: Row(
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
          ),
          Text(
            activeDays == 0
                ? 'No entries this month yet'
                : '$activeDays active ${activeDays == 1 ? 'day' : 'days'} · '
                      '${formatDuration(Duration(minutes: totalMinutes))}',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: Space.s3),
          LayoutBuilder(
            builder: (context, constraints) {
              if (_usesDayList(context) || constraints.maxWidth < 7 * 48) {
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Space.s3),
                  child: Column(
                    children: [
                      for (var day = 1; day <= daysInMonth; day++)
                        if (minutesByDay[DateTime(
                              monthStart.year,
                              monthStart.month,
                              day,
                            )]
                            case final minutes?)
                          _DayBreakdownRow(
                            day: DateTime(
                              monthStart.year,
                              monthStart.month,
                              day,
                            ),
                            today: today,
                            minutes: minutes,
                            onOpenDay: widget.onOpenDay,
                          ),
                    ],
                  ),
                );
              }

              return Column(
                children: [
                  const SizedBox(height: 2),
                  Row(
                    children: List.generate(7, (index) {
                      final weekday = ((gridStart.weekday - 1 + index) % 7) + 1;
                      return Expanded(
                        child: Text(
                          shortWeekday(weekday),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium,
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
                            minutes: minutesByDay[day] ?? 0,
                            onOpenDay: widget.onOpenDay,
                          ),
                        );
                      }),
                    ),
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: Space.s3),
                    child: Semantics(
                      label:
                          'Activity intensity, from no entries to four or more hours',
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text('Less', style: theme.textTheme.bodyMedium),
                          const SizedBox(width: 8),
                          for (final color in theme.grove.heatRamp)
                            Container(
                              width: 12,
                              height: 12,
                              margin: const EdgeInsets.symmetric(horizontal: 2),
                              decoration: BoxDecoration(
                                color: color,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          const SizedBox(width: 8),
                          Text('More', style: theme.textTheme.bodyMedium),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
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
    required this.minutes,
    this.onOpenDay,
    super.key,
  });

  final DateTime day;
  final DateTime today;
  final int minutes;
  final ValueChanged<DateTime>? onOpenDay;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isToday = day == today;
    final isFuture = day.isAfter(today);
    final base = theme.colorScheme.primary;
    final hasMinutes = minutes > 0;
    final backgroundColor = theme.grove.heat(minutes);
    final contentColor = theme.grove.heatInk(minutes);
    final tappable = hasMinutes && onOpenDay != null;

    return _DayAnnouncement(
      day: day,
      today: today,
      minutes: minutes,
      onTap: tappable ? () => onOpenDay!(day) : null,
      child: Tooltip(
        excludeFromSemantics: true,
        message: isFuture
            ? '${shortDayLabel(day, now: today)} · Upcoming'
            : hasMinutes
            ? '${shortDayLabel(day, now: today)} · '
                  '${formatDuration(Duration(minutes: minutes))}'
            : shortDayLabel(day, now: today),
        child: InkWell(
          excludeFromSemantics: true,
          onTap: tappable ? () => onOpenDay!(day) : null,
          borderRadius: BorderRadius.circular(Radii.sm),
          child: Container(
            constraints: BoxConstraints(minHeight: 48),
            margin: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: backgroundColor,
              borderRadius: BorderRadius.circular(Radii.sm),
              border: isToday ? Border.all(color: base, width: 1.4) : null,
            ),
            alignment: Alignment.center,
            child: Text(
              '${day.day}',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: contentColor,
                fontWeight: isToday ? FontWeight.w800 : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

bool _usesDayList(BuildContext context) =>
    AppText.useChartDayList(MediaQuery.textScalerOf(context));

String _dayTimeLabel(DateTime day, DateTime today, int minutes) => minutes > 0
    ? formatDuration(Duration(minutes: minutes))
    : day.isAfter(today)
    ? 'Upcoming'
    : 'No time logged';

class _DayAnnouncement extends StatelessWidget {
  const _DayAnnouncement({
    required this.day,
    required this.today,
    required this.minutes,
    required this.child,
    this.onTap,
  });

  final DateTime day;
  final DateTime today;
  final int minutes;
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final date = MaterialLocalizations.of(context).formatFullDate(day);
    return Semantics(
      label: day == today ? 'Today, $date' : date,
      value: _dayTimeLabel(day, today, minutes),
      button: onTap != null,
      onTap: onTap,
      excludeSemantics: true,
      child: child,
    );
  }
}

class _DayBreakdownRow extends StatelessWidget {
  const _DayBreakdownRow({
    required this.day,
    required this.today,
    required this.minutes,
    required this.onOpenDay,
  });

  final DateTime day;
  final DateTime today;
  final int minutes;
  final ValueChanged<DateTime>? onOpenDay;

  @override
  Widget build(BuildContext context) {
    final action = minutes > 0 && onOpenDay != null
        ? () => onOpenDay!(day)
        : null;
    final label = MaterialLocalizations.of(context).formatMediumDate(day);
    return _DayAnnouncement(
      day: day,
      today: today,
      minutes: minutes,
      onTap: action,
      child: InkWell(
        onTap: action,
        excludeFromSemantics: true,
        borderRadius: BorderRadius.circular(Radii.sm),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: Space.s2,
              vertical: Space.s1,
            ),
            child: Wrap(
              spacing: Space.s3,
              runSpacing: Space.s1,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(label, style: Theme.of(context).textTheme.bodyMedium),
                Text(
                  _dayTimeLabel(day, today, minutes),
                  style: TextStyle(color: Theme.of(context).grove.inkMuted),
                ),
                if (action != null) const Icon(Icons.chevron_right_rounded),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WeeklyChart extends StatelessWidget {
  const _WeeklyChart({
    required this.entries,
    required this.weekStart,
    required this.now,
    this.onTapDay,
  });

  final List<WorkEntry> entries;
  final DateTime weekStart;
  final DateTime now;
  final ValueChanged<DateTime>? onTapDay;

  @override
  Widget build(BuildContext context) {
    final startUtc = DateTime.utc(
      weekStart.year,
      weekStart.month,
      weekStart.day,
    );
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
    final today = calendarDate(now);
    DateTime dayAt(int index) => _shiftDay(weekStart, index);
    Widget dayList() => Column(
      key: const Key('weekly-chart-day-list'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var index = 0; index < minutesByDay.length; index++)
          _DayBreakdownRow(
            day: dayAt(index),
            today: today,
            minutes: minutesByDay[index],
            onOpenDay: onTapDay,
          ),
      ],
    );
    if (_usesDayList(context)) return dayList();

    final theme = Theme.of(context);
    final g = theme.grove;
    final style = AppText.caption.copyWith(
      fontFamily: theme.textTheme.bodyMedium?.fontFamily,
      fontSize: AppText.chartDaySize,
      color: g.inkMuted,
    );
    final scaler = MediaQuery.textScalerOf(context);
    const divisions = 3;
    final peak = minutesByDay.reduce(math.max);
    final step = math.max(1, (peak / (divisions * 60)).ceil());
    final ceiling = step * divisions * 60;
    final axisLabels = [
      for (var tick = 0; tick <= divisions; tick++) '${tick * step}h',
    ];
    final measure = TextPainter(
      text: TextSpan(text: axisLabels.last, style: style),
      textDirection: Directionality.of(context),
      textScaler: scaler,
    )..layout();
    final axisWidth = measure.width + Space.s2;
    final tickHeight = measure.height;
    measure
      ..text = TextSpan(
        text: 'Wed',
        style: style.copyWith(fontWeight: FontWeight.w700),
      )
      ..layout();
    final columnMin = measure.width + Space.s1;
    measure.dispose();
    final valueRoom = tickHeight * 2 + Space.s1;
    const plotHeight = 104.0;

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < axisWidth + 7 * columnMin) {
          return dayList();
        }
        return Stack(
          key: const Key('weekly-chart-plot'),
          children: [
            for (var tick = 0; tick <= divisions; tick++)
              Positioned.fill(
                top:
                    valueRoom +
                    plotHeight * (1 - tick / divisions) -
                    tickHeight / 2,
                bottom: null,
                child: IgnorePointer(
                  child: ExcludeSemantics(
                    child: Row(
                      children: [
                        SizedBox(
                          width: axisWidth,
                          child: Text(axisLabels[tick], style: style),
                        ),
                        Expanded(child: Divider(color: g.hairline, height: 1)),
                      ],
                    ),
                  ),
                ),
              ),
            Padding(
              padding: EdgeInsetsDirectional.only(start: axisWidth),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var index = 0; index < minutesByDay.length; index++)
                    Expanded(
                      child: _ChartDay(
                        day: dayAt(index),
                        today: today,
                        minutes: minutesByDay[index],
                        style: style,
                        plotHeight: plotHeight,
                        valueRoom: valueRoom,
                        ceiling: ceiling,
                        onOpenDay: onTapDay,
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ChartDay extends StatelessWidget {
  const _ChartDay({
    required this.day,
    required this.today,
    required this.minutes,
    required this.style,
    required this.plotHeight,
    required this.valueRoom,
    required this.ceiling,
    this.onOpenDay,
  });

  final DateTime day, today;
  final int minutes, ceiling;
  final TextStyle style;
  final double plotHeight, valueRoom;
  final ValueChanged<DateTime>? onOpenDay;

  @override
  Widget build(BuildContext context) {
    final g = Theme.of(context).grove;
    final action = minutes > 0 && onOpenDay != null
        ? () => onOpenDay!(day)
        : null;
    final barHeight = minutes > 0
        ? math.max(3.0, plotHeight * minutes / ceiling)
        : 2.0;
    return _DayAnnouncement(
      day: day,
      today: today,
      minutes: minutes,
      onTap: action,
      child: InkWell(
        excludeFromSemantics: true,
        onTap: action,
        borderRadius: BorderRadius.circular(Radii.xs),
        child: Column(
          children: [
            SizedBox(
              height: valueRoom + plotHeight,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (minutes > 0)
                    AnimatedPositioned(
                      duration: Motion.duration(context, Motion.chart),
                      left: 0,
                      right: 0,
                      bottom: barHeight + Space.s1,
                      child: Text(
                        formatDuration(Duration(minutes: minutes)),
                        textAlign: TextAlign.center,
                        style: style.copyWith(
                          color: g.ink,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: AnimatedContainer(
                      duration: Motion.duration(context, Motion.chart),
                      width: 20,
                      height: barHeight,
                      decoration: BoxDecoration(
                        color: minutes > 0 ? g.brand : g.hairline,
                        borderRadius: BorderRadius.circular(Radii.xs / 2),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: Space.s2),
            Text(
              shortWeekday(day.weekday),
              style: day == today
                  ? style.copyWith(color: g.brand, fontWeight: FontWeight.w700)
                  : style,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _TrendChart extends StatelessWidget {
  const _TrendChart({
    required this.entries,
    required this.anchorWeekStart,
    required this.today,
  });

  final List<WorkEntry> entries;
  final DateTime anchorWeekStart;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final inProgress = today.isBefore(_shiftDay(anchorWeekStart, 7));
    final totals = <int>[];
    for (var offset = 3; offset >= 0; offset--) {
      final start = _shiftDay(anchorWeekStart, -offset * 7);
      final end = offset == 0 && inProgress
          ? _shiftDay(today, 1)
          : _shiftDay(start, 7);
      var total = 0;
      for (final entry in entries) {
        final day = calendarDate(entry.date);
        if (!day.isBefore(start) && day.isBefore(end)) total += entry.minutes;
      }
      totals.add(total);
    }
    final maxMinutes = math.max(60, totals.reduce(math.max));
    final completed = totals.length - (inProgress ? 1 : 0);
    final average =
        totals.take(completed).fold(0, (sum, value) => sum + value) ~/
        completed;

    return Semantics(
      label:
          'Last four weeks: ${totals.join(', ')} minutes; '
          '${inProgress ? 'the latest week is in progress; ' : ''}'
          'completed-week average $average minutes',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Completed-week average ${formatDuration(Duration(minutes: average))}',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (final total in totals)
                Expanded(
                  child: Text(
                    formatDuration(Duration(minutes: total)),
                    textAlign: TextAlign.center,
                    style: AppText.caption.copyWith(
                      color: Theme.of(context).grove.brand,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 80,
            child: CustomPaint(
              foregroundPainter: _AverageGuide(
                average / maxMinutes,
                Theme.of(context).grove.inkMuted,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (var index = 0; index < totals.length; index++)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: AnimatedContainer(
                          duration: Motion.duration(context, Motion.chart),
                          height: 6 + 66 * totals[index] / maxMinutes,
                          decoration: BoxDecoration(
                            color: totals[index] > 0
                                ? Theme.of(context).grove.brand
                                : Theme.of(context).grove.hairline,
                            borderRadius: BorderRadius.circular(Radii.xs),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var index = 0; index < totals.length; index++)
                Expanded(
                  child: Text(
                    inProgress && index == totals.length - 1
                        ? '${_weekLabel(index)}\nSo far'
                        : _weekLabel(index),
                    textAlign: TextAlign.center,
                    style: AppText.caption.copyWith(
                      color: Theme.of(context).grove.inkMuted,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  String _weekLabel(int index) {
    final start = DateTime(
      anchorWeekStart.year,
      anchorWeekStart.month,
      anchorWeekStart.day - (3 - index) * 7,
    );
    return '${monthName(start.month).substring(0, 3)} ${start.day}';
  }
}

class _AverageGuide extends CustomPainter {
  const _AverageGuide(this.fraction, this.color);
  final double fraction;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    if (fraction <= 0) return;
    final y = size.height - (6 + 66 * fraction);
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    for (var x = 0.0; x < size.width; x += 8) {
      canvas.drawLine(
        Offset(x, y),
        Offset(math.min(x + 4, size.width), y),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _AverageGuide oldDelegate) =>
      fraction != oldDelegate.fraction || color != oldDelegate.color;
}

class _InsightMetric extends StatelessWidget {
  const _InsightMetric({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Text(
          value,
          textAlign: TextAlign.center,
          style: AppText.numeralM.copyWith(color: theme.grove.ink),
        ),
        const SizedBox(height: 3),
        Text(
          label,
          textAlign: TextAlign.center,
          style: AppText.caption.copyWith(color: theme.grove.inkMuted),
        ),
      ],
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
      borderRadius: BorderRadius.circular(Radii.sm),
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: isSelected
              ? Theme.of(context).appForestLight.withValues(alpha: 0.4)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(Radii.sm),
        ),
        child: Column(
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 4,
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
                backgroundColor: Theme.of(
                  context,
                ).colorScheme.surfaceContainerHighest,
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
    final theme = Theme.of(context);
    final g = theme.grove;
    final percentage = totalMinutes == 0 ? 0.0 : minutes / totalMinutes;
    final title = Row(
      children: [
        Icon(Icons.folder_outlined, size: 16, color: color),
        const SizedBox(width: Space.s2),
        Expanded(child: Text(project, style: theme.textTheme.bodyLarge)),
      ],
    );
    final value = Text(
      '${(percentage * 100).round()}% · '
      '${formatDuration(Duration(minutes: minutes))}',
      style: theme.textTheme.bodyMedium,
      textAlign: TextAlign.end,
    );
    final bar = LinearProgressIndicator(
      value: percentage,
      color: g.brand,
      backgroundColor: g.surfaceSunken,
      minHeight: 5,
      borderRadius: BorderRadius.circular(Radii.xs),
    );
    final arrow = Icon(Icons.chevron_right_rounded, size: 18, color: g.brand);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(Radii.sm),
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(vertical: Space.s2),
        decoration: BoxDecoration(
          color: isSelected ? g.brandSoft : null,
          borderRadius: BorderRadius.circular(Radii.sm),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth <
                MediaQuery.textScalerOf(context).scale(280)) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(child: title),
                      if (onTap != null) arrow,
                    ],
                  ),
                  const SizedBox(height: Space.s1),
                  value,
                  const SizedBox(height: Space.s2),
                  bar,
                ],
              );
            }
            return Row(
              children: [
                Expanded(flex: 5, child: title),
                const SizedBox(width: Space.s3),
                Expanded(flex: 4, child: bar),
                const SizedBox(width: Space.s3),
                Flexible(
                  flex: 4,
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: value,
                  ),
                ),
                if (onTap != null) arrow,
              ],
            );
          },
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
    return InlineBanner(
      message: 'Insights could not refresh.',
      error: true,
      action: TextButton(onPressed: onRetry, child: const Text('Retry')),
    );
  }
}

class _InsightsSummary extends StatelessWidget {
  const _InsightsSummary({
    required this.totalMinutes,
    required this.entryCount,
    required this.activeDays,
    this.goalHours = 0,
    this.comparison,
    this.isCurrentWeek = true,
  });

  final int totalMinutes;
  final int entryCount;
  final int activeDays;
  final int goalHours;
  final ({String period, String totals})? comparison;
  final bool isCurrentWeek;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final g = theme.grove;
    final numeral = AnimatedCount(
      value: totalMinutes,
      format: (value) => formatDuration(Duration(minutes: value.round())),
      style: AppText.numeralXL.copyWith(color: g.ink),
    );
    final ratio = goalHours > 0 ? totalMinutes / (goalHours * 60) : null;
    final goal = ratio == null
        ? null
        : Text(
            '${(ratio * 100).round()}% of '
            '${isCurrentWeek ? '' : 'current '}${goalHours}h goal',
            style: theme.textTheme.bodyMedium,
          );
    return GroveCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isCurrentWeek ? 'THIS WEEK' : 'WEEK TOTAL',
            style: AppText.eyebrow.copyWith(color: g.brand),
          ),
          const SizedBox(height: Space.s1),
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: Space.s3,
              runSpacing: Space.s1,
              children: [numeral, ?goal],
            ),
          ),
          if (ratio != null) ...[
            const SizedBox(height: Space.s2),
            LinearProgressIndicator(
              value: ratio.clamp(0, 1),
              color: g.brand,
              backgroundColor: g.surfaceSunken,
              borderRadius: BorderRadius.circular(Radii.xs),
              minHeight: 5,
              semanticsLabel: 'Weekly goal progress',
            ),
          ],
          if (comparison case final comparison?) ...[
            const SizedBox(height: Space.s3),
            Text(comparison.period, style: theme.textTheme.bodyMedium),
            Text(
              comparison.totals,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: g.ink,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
          const SizedBox(height: Space.s4),
          Divider(height: 1, color: g.hairline),
          const SizedBox(height: Space.s3),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _InsightMetric(value: '$entryCount', label: 'entries'),
              ),
              Expanded(
                flex: 2,
                child: _InsightMetric(
                  value: formatDuration(
                    Duration(
                      minutes: activeDays == 0 ? 0 : totalMinutes ~/ activeDays,
                    ),
                  ),
                  label: 'avg / active day',
                ),
              ),
              Expanded(
                child: _InsightMetric(
                  value: '$activeDays',
                  label: 'active days',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
