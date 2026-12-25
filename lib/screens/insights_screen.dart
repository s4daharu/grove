import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/work_entry.dart';
import '../theme/app_theme.dart';
import '../widgets/ui/ledger_progress.dart';
import '../widgets/ui/grove_card.dart';
import '../widgets/ui/grove_sheet.dart';
import '../widgets/ui/grove_sliver_header.dart';
import '../widgets/ui/inline_banner.dart';
import '../widgets/activity_heatmap.dart';
import '../widgets/work_entry_tile.dart';

enum _BreakdownMode {
  category('By category'),
  project('By project');

  const _BreakdownMode(this.label);
  final String label;

  String groupOf(WorkEntry entry) =>
      this == category ? entry.category : entry.project;

  Color colorOf(GroveTokens tokens, String group) => this == category
      ? tokens.category(group).solid
      : tokens.projectColor(group);
}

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

  Future<void> _showMonth(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) => GroveSheet(
      title: 'Month',
      child: _MonthCalendar(
        entries: widget.entries,
        now: _effectiveNow,
        weekStartsMonday: widget.weekStartsMonday,
        onOpenDay: _openDay == null
            ? null
            : (day) {
                Navigator.pop(sheetContext);
                _openDay?.call(day);
              },
      ),
    ),
  );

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

  /// The link from Today opens the week shown there, not the one last browsed
  /// here. Regular tab switches still preserve browsing position.
  void showWeekOf(DateTime day) {
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
    DateTime utcWeek(DateTime date) {
      final start = weekStartFor(date, monday: widget.weekStartsMonday);
      // Whole days even across a daylight-saving change.
      return DateTime.utc(start.year, start.month, start.day);
    }

    final days = utcWeek(day).difference(utcWeek(_effectiveNow)).inDays;
    final offset = days ~/ 7;
    if (offset != _weekOffset) _shiftWeek(offset - _weekOffset);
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
      widget.onOpenTimelineFiltered != null,
      _queryError,
      widget.weeklyGoalHours,
      widget.weekStartsMonday,
      Theme.of(context),
      MediaQuery.of(context),
    );
    if (signature == _viewSignature && _cachedView != null) return _cachedView!;
    final summary = _summary;
    final g = Theme.of(context).grove;
    final gutter = Space.gutter(context);
    final isByCategory = _breakdownMode == _BreakdownMode.category;
    final groups = isByCategory ? summary.categories : summary.projects;
    // Categories stack in their fixed order, as on Timeline, so weeks compare
    // at a glance. Projects have no such order; the largest sits lowest.
    final stackOrder = isByCategory
        ? {...workCategories, for (final group in groups) group.key}.toList()
        : [for (final group in groups) group.key];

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
                    math.max(56, MediaQuery.textScalerOf(context).scale(48)),
                  ),
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: gutter),
                    child: _WeekNavigator(
                      weekStart: _weekStart,
                      currentYear: _effectiveNow.year,
                      onPrevious: () => _shiftWeek(-1),
                      onNext: _isCurrentWeek ? null : () => _shiftWeek(1),
                    ),
                  ),
                ),
              ),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  gutter,
                  Space.s1,
                  gutter,
                  28 + MediaQuery.paddingOf(context).bottom,
                ),
                sliver: SliverToBoxAdapter(
                  child: _InsightsLayout(
                    children: [
                      if (_queryError != null)
                        _InsightsQueryError(onRetry: _refreshQuery),
                      _InsightSection(
                        children: [
                          _Conclusion(
                            summary: summary,
                            isCurrentWeek: _isCurrentWeek,
                          ),
                          const SizedBox(height: Space.s3),
                          _WeeklyChart(
                            entries: summary.entries,
                            weekStart: _weekStart,
                            now: _effectiveNow,
                            groupOf: _breakdownMode.groupOf,
                            colorOf: (group) =>
                                _breakdownMode.colorOf(g, group),
                            stackOrder: stackOrder,
                            onTapDay: _openDay,
                          ),
                        ],
                      ),
                      _InsightSection(
                        children: [
                          _BreakdownHeader(
                            mode: _breakdownMode,
                            onChanged: (selected) =>
                                setState(() => _breakdownMode = selected),
                          ),
                          if (groups.isEmpty)
                            Text(
                              'Log a few entries to see your ${_breakdownMode.name} breakdown.',
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          for (final group in groups)
                            _BreakdownRow(
                              label: group.key,
                              minutes: group.value,
                              largestMinutes: groups.first.value,
                              totalMinutes: summary.totalMinutes,
                              color: _breakdownMode.colorOf(g, group.key),
                              // Project names can be long; give them a line.
                              isInline: isByCategory,
                              onTap: isByCategory
                                  ? _openBreakdown(category: group.key)
                                  : _openBreakdown(project: group.key),
                            ),
                        ],
                      ),
                      if (summary.totalMinutes > 0 ||
                          widget.weeklyGoalHours > 0)
                        _InsightSection(
                          title: 'The week in numbers',
                          children: [
                            _WeekNumbers(
                              summary: summary,
                              goalHours: widget.weeklyGoalHours,
                              isCurrentWeek: _isCurrentWeek,
                            ),
                          ],
                        ),
                      _InsightSection(
                        title: 'Last four weeks',
                        children: [
                          _TrendChart(
                            entries: _queriedEntries ?? widget.entries,
                            anchorWeekStart: _weekStart,
                            today: calendarDate(_effectiveNow),
                          ),
                        ],
                      ),
                      _InsightSection(
                        title: 'Weekday pattern',
                        children: [
                          _WeekdayPattern(
                            entries: _queriedEntries ?? widget.entries,
                            weekStart: _weekStart,
                            today: calendarDate(_effectiveNow),
                          ),
                        ],
                      ),
                      _WiderViews(
                        onOpenMonth: () => _showMonth(context),
                        onOpenTwelveWeeks: () => showActivityHeatmap(
                          context,
                          widget.entries,
                          now: _effectiveNow,
                        ),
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
  const _InsightSection({required this.children, this.title});
  final String? title;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => GroveCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title != null) ...[
          _SectionTitle(title!),
          const SizedBox(height: Space.s2),
        ],
        ...children,
      ],
    ),
  );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      text,
      style: AppText.ledgerSection.copyWith(
        color: Theme.of(context).grove.ink,
        fontSize: 18,
      ),
    ),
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
          spacing: Space.s3,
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
        minutes: comparableMinutes,
        previousMinutes: previousMinutes,
        lastDay: inProgress ? _shiftDay(comparisonEnd, -1) : null,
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

  /// Matching stretches of this week and the one before. [lastDay] is where
  /// both stop while the week is still in progress.
  ({int minutes, int previousMinutes, DateTime? lastDay})? comparison;
  (DateTime, int)? busiestDay;
  late final List<MapEntry<String, int>> categories, projects;
}

String _formatMinutes(int minutes) =>
    formatDuration(Duration(minutes: minutes));

/// The week in one sentence, with the figures behind it.
class _Conclusion extends StatelessWidget {
  const _Conclusion({required this.summary, required this.isCurrentWeek});

  final _WeekSummary summary;
  final bool isCurrentWeek;

  /// Null when there is nothing before to compare with.
  String? get _comparedHeadline {
    final comparison = summary.comparison;
    if (comparison == null || comparison.previousMinutes == 0) return null;
    final difference = comparison.minutes - comparison.previousMinutes;
    final amount = _formatMinutes(difference.abs());
    if (isCurrentWeek) {
      if (difference == 0) return 'Level with last week';
      return '$amount ${difference > 0 ? 'ahead of' : 'behind'} last week';
    }
    if (difference == 0) return 'Level with the week before';
    return '$amount ${difference > 0 ? 'more' : 'less'} than the week before';
  }

  String get _headline {
    if (summary.totalMinutes == 0) {
      return isCurrentWeek
          ? 'Nothing logged yet this week'
          : 'Nothing logged this week';
    }
    return _comparedHeadline ??
        '${_formatMinutes(summary.totalMinutes)} logged'
            '${isCurrentWeek ? ' this week' : ''}';
  }

  /// What the figures cover, or what to say when there are none.
  String? get _note {
    final comparison = summary.comparison;
    final lastDay = comparison?.lastDay;
    final through = lastDay == null ? null : weekdayName(lastDay.weekday);
    final previous = comparison?.previousMinutes ?? 0;
    if (summary.totalMinutes == 0) {
      if (previous == 0) return 'Your work shows up here as you log it.';
      final before = isCurrentWeek ? 'Last week' : 'The week before';
      final by = through == null ? '' : ' by $through';
      return '$before had ${_formatMinutes(previous)}$by.';
    }
    if (_comparedHeadline == null) {
      final entryCount = summary.entries.length;
      final days = summary.activeDays;
      return '$entryCount ${entryCount == 1 ? 'entry' : 'entries'} on '
          '$days ${days == 1 ? 'day' : 'days'}.';
    }
    if (through == null) return null;
    final today = summary.totalMinutes - comparison!.minutes;
    return 'Both through $through.'
        '${today > 0 ? " Today's ${_formatMinutes(today)} isn't counted yet." : ''}';
  }

  @override
  Widget build(BuildContext context) {
    final g = Theme.of(context).grove;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            _headline,
            key: const Key('insights-conclusion'),
            style: AppText.ledgerSection.copyWith(color: g.ink, fontSize: 22),
          ),
        ),
        if (_comparedHeadline != null && summary.totalMinutes > 0) ...[
          const SizedBox(height: Space.s3),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: Space.s4,
            children: [
              Expanded(
                child: _Figure(
                  label: isCurrentWeek ? 'This week' : 'Week total',
                  minutes: summary.comparison!.minutes,
                  color: g.ink,
                ),
              ),
              Expanded(
                child: _Figure(
                  label: isCurrentWeek ? 'Last week' : 'Week before',
                  minutes: summary.comparison!.previousMinutes,
                  color: g.inkMuted,
                ),
              ),
            ],
          ),
        ],
        if (_note case final note?) ...[
          const SizedBox(height: Space.s1),
          Text(note, style: AppText.caption.copyWith(color: g.inkMuted)),
        ],
      ],
    );
  }
}

/// One side of the week comparison.
class _Figure extends StatelessWidget {
  const _Figure({
    required this.label,
    required this.minutes,
    required this.color,
  });

  final String label;
  final int minutes;
  final Color color;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppText.caption.copyWith(
            color: Theme.of(context).grove.inkMuted,
          ),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            _formatMinutes(minutes),
            style: AppText.ledgerSection.copyWith(color: color, fontSize: 24),
          ),
        ),
      ],
    ),
  );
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
    final scaler = MediaQuery.textScalerOf(context);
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
    return total == 0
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
                          width: scaler.scale(40),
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
                          width: scaler.scale(58),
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
          );
  }
}

class _WeekNavigator extends StatelessWidget {
  const _WeekNavigator({
    required this.weekStart,
    required this.currentYear,
    required this.onPrevious,
    required this.onNext,
  });

  final DateTime weekStart;
  final int currentYear;
  final VoidCallback onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final g = Theme.of(context).grove;
    final buttonStyle = IconButton.styleFrom(
      minimumSize: const Size.square(48),
      foregroundColor: g.ink,
      backgroundColor: g.surfaceRaised,
      disabledBackgroundColor: g.surfaceRaised,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.md),
      ),
    );
    return Row(
      spacing: Space.s2,
      children: [
        IconButton(
          style: buttonStyle,
          onPressed: onPrevious,
          tooltip: 'Previous week',
          icon: const Icon(Icons.chevron_left_rounded),
        ),
        Expanded(
          child: Text(
            _label,
            textAlign: TextAlign.center,
            style: AppText.title3.copyWith(color: g.ink),
          ),
        ),
        IconButton(
          style: buttonStyle,
          onPressed: onNext,
          tooltip: 'Next week',
          icon: const Icon(Icons.chevron_right_rounded),
        ),
      ],
    );
  }

  String get _label {
    final end = _shiftDay(weekStart, 6);
    final endMonth = end.month == weekStart.month
        ? ''
        : '${shortMonth(end.month)} ';
    final year = end.year == currentYear ? '' : ', ${end.year}';
    return '${shortMonth(weekStart.month)} ${weekStart.day} – '
        '$endMonth${end.day}$year';
  }
}

class _WiderViews extends StatelessWidget {
  const _WiderViews({
    required this.onOpenMonth,
    required this.onOpenTwelveWeeks,
  });

  final VoidCallback onOpenMonth, onOpenTwelveWeeks;

  @override
  Widget build(BuildContext context) {
    final g = Theme.of(context).grove;
    final style = FilledButton.styleFrom(
      minimumSize: const Size.fromHeight(48),
      backgroundColor: g.brandSoft,
      foregroundColor: g.onBrandSoft,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.md),
      ),
    );
    final month = FilledButton(
      style: style,
      onPressed: onOpenMonth,
      child: const Text('Month'),
    );
    final twelveWeeks = FilledButton(
      style: style,
      onPressed: onOpenTwelveWeeks,
      child: const Text('Last 12 weeks'),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final stacks =
            constraints.maxWidth < MediaQuery.textScalerOf(context).scale(290);
        if (stacks) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Space.s2,
            children: [month, twelveWeeks],
          );
        }
        return Row(
          spacing: Space.s2,
          children: [
            Expanded(child: month),
            Expanded(child: twelveWeeks),
          ],
        );
      },
    );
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

    return Column(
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
                          day: DateTime(monthStart.year, monthStart.month, day),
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

/// The week as seven stacks, with one block per category or project.
class _WeeklyChart extends StatelessWidget {
  const _WeeklyChart({
    required this.entries,
    required this.weekStart,
    required this.now,
    required this.groupOf,
    required this.colorOf,
    required this.stackOrder,
    this.onTapDay,
  });

  final List<WorkEntry> entries;
  final DateTime weekStart;
  final DateTime now;
  final String Function(WorkEntry entry) groupOf;
  final Color Function(String group) colorOf;

  /// Every group in the week, lowest block first.
  final List<String> stackOrder;
  final ValueChanged<DateTime>? onTapDay;

  /// As on Today, a six-hour day fills the chart unless a longer day rescales
  /// it, so a light week still looks light.
  static const _fullDayMinutes = 360;

  @override
  Widget build(BuildContext context) {
    final days = [for (var i = 0; i < 7; i++) _shiftDay(weekStart, i)];
    final minutesByDay = {for (final day in days) day: <String, int>{}};
    for (final entry in entries) {
      minutesByDay[calendarDate(entry.date)]?.update(
        groupOf(entry),
        (minutes) => minutes + entry.minutes,
        ifAbsent: () => entry.minutes,
      );
    }
    final totals = {
      for (final day in days)
        day: minutesByDay[day]!.values.fold(0, (sum, m) => sum + m),
    };
    final today = calendarDate(now);
    final g = Theme.of(context).grove;
    Widget dayList() => Column(
      key: const Key('weekly-chart-day-list'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final day in days)
          _DayBreakdownRow(
            day: day,
            today: today,
            minutes: totals[day]!,
            onOpenDay: onTapDay,
          ),
      ],
    );
    if (_usesDayList(context)) return dayList();

    final style = AppText.caption.copyWith(
      fontSize: AppText.chartDaySize,
      color: g.inkMuted,
    );
    final measure = TextPainter(
      text: TextSpan(
        text: 'Wed',
        style: style.copyWith(fontWeight: FontWeight.w700),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final narrowestDay = measure.width + Space.s1;
    // A total such as "10h 30m" may need two lines.
    final totalRoom = measure.height * 2 + Space.s1;
    measure.dispose();
    final scaleMinutes = totals.values.fold(_fullDayMinutes, math.max);

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 7 * narrowestDay) return dayList();
        return Row(
          key: const Key('weekly-chart-plot'),
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final day in days)
              Expanded(
                child: _ChartDay(
                  day: day,
                  today: today,
                  minutes: totals[day]!,
                  blocks: [
                    for (final group in stackOrder.reversed)
                      if (minutesByDay[day]![group] case final minutes?
                          when minutes > 0)
                        (minutes: minutes, color: colorOf(group)),
                  ],
                  style: style,
                  totalRoom: totalRoom,
                  scaleMinutes: scaleMinutes,
                  onOpenDay: onTapDay,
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
    required this.blocks,
    required this.style,
    required this.totalRoom,
    required this.scaleMinutes,
    this.onOpenDay,
  });

  final DateTime day, today;
  final int minutes, scaleMinutes;

  /// Top block first.
  final List<({int minutes, Color color})> blocks;
  final TextStyle style;
  final double totalRoom;
  final ValueChanged<DateTime>? onOpenDay;

  static const _plotHeight = 128.0;
  static const _blockWidth = 26.0;

  @override
  Widget build(BuildContext context) {
    final g = Theme.of(context).grove;
    final action = minutes > 0 && onOpenDay != null
        ? () => onOpenDay!(day)
        : null;
    return _DayAnnouncement(
      day: day,
      today: today,
      minutes: minutes,
      onTap: action,
      child: InkWell(
        excludeFromSemantics: true,
        onTap: action,
        borderRadius: BorderRadius.circular(Radii.sm),
        child: SizedBox(
          height: totalRoom + _plotHeight + Space.s2 + totalRoom / 2,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (minutes > 0)
                Text(
                  _formatMinutes(minutes),
                  textAlign: TextAlign.center,
                  style: style.copyWith(
                    color: g.ink,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0,
                  ),
                )
              else
                Container(
                  width: _blockWidth,
                  height: 4,
                  decoration: BoxDecoration(
                    color: g.track,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              const SizedBox(height: 2),
              for (final (index, block) in blocks.indexed)
                AnimatedContainer(
                  duration: Motion.duration(context, Motion.chart),
                  width: _blockWidth,
                  height: _plotHeight * block.minutes / scaleMinutes,
                  // The gap comes out of the block, so stacks keep their
                  // true height.
                  padding: EdgeInsets.only(
                    bottom: index == blocks.length - 1
                        ? 0
                        : math.min(
                            2,
                            _plotHeight * block.minutes / scaleMinutes * .3,
                          ),
                  ),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: block.color,
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                ),
              const SizedBox(height: Space.s2),
              Text(
                shortWeekday(day.weekday),
                style: day == today
                    ? style.copyWith(
                        color: g.brand,
                        fontWeight: FontWeight.w700,
                      )
                    : style,
              ),
            ],
          ),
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
    const plotHeight = 80.0;
    final maxMinutes = math.max(1, totals.reduce(math.max));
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
            height: plotHeight,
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
                          height: plotHeight * totals[index] / maxMinutes,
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
    final y = size.height * (1 - fraction);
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

class _BreakdownHeader extends StatelessWidget {
  const _BreakdownHeader({required this.mode, required this.onChanged});

  final _BreakdownMode mode;
  final ValueChanged<_BreakdownMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final g = Theme.of(context).grove;
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: Space.s2,
      children: [
        const _SectionTitle('Where time went'),
        PopupMenuButton<_BreakdownMode>(
          tooltip: 'Group time by',
          position: PopupMenuPosition.under,
          borderRadius: BorderRadius.circular(Radii.sm),
          onSelected: (selected) {
            HapticFeedback.selectionClick();
            onChanged(selected);
          },
          itemBuilder: (_) => [
            for (final option in _BreakdownMode.values)
              CheckedPopupMenuItem(
                value: option,
                checked: option == mode,
                child: Text(option.label),
              ),
          ],
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    mode.label,
                    style: AppText.label.copyWith(color: g.brand),
                  ),
                ),
                const SizedBox(width: Space.s1),
                Icon(Icons.expand_more_rounded, size: 18, color: g.brand),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// One category or project, with a bar against the largest of them. Opens
/// its entries on Timeline.
class _BreakdownRow extends StatelessWidget {
  const _BreakdownRow({
    required this.label,
    required this.minutes,
    required this.largestMinutes,
    required this.totalMinutes,
    required this.color,
    required this.isInline,
    this.onTap,
  });

  final String label;
  final int minutes, largestMinutes, totalMinutes;
  final Color color;
  final bool isInline;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final g = Theme.of(context).grove;
    final scaler = MediaQuery.textScalerOf(context);
    final time = _formatMinutes(minutes);
    final percent = totalMinutes == 0
        ? 0
        : (100 * minutes / totalMinutes).round();
    final fraction = largestMinutes == 0 ? 0.0 : minutes / largestMinutes;
    final name = Text(label, style: AppText.label.copyWith(color: g.ink));
    final value = Text(
      time,
      textAlign: TextAlign.end,
      style: AppText.label.copyWith(
        color: g.ink,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    final bar = Align(
      alignment: AlignmentDirectional.centerStart,
      child: FractionallySizedBox(
        widthFactor: fraction,
        child: Container(
          height: 8,
          constraints: const BoxConstraints(minWidth: 8),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(5),
          ),
        ),
      ),
    );
    return Semantics(
      label: label,
      value: '$time, $percent%',
      button: onTap != null,
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        excludeFromSemantics: true,
        borderRadius: BorderRadius.circular(Radii.sm),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final nameWidth = scaler.scale(76);
              final valueWidth = scaler.scale(66);
              final fitsBar =
                  constraints.maxWidth - nameWidth - valueWidth >= 100;
              if (isInline && fitsBar) {
                return Row(
                  spacing: Space.s2,
                  children: [
                    SizedBox(width: nameWidth, child: name),
                    Expanded(child: bar),
                    SizedBox(width: valueWidth, child: value),
                  ],
                );
              }
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: Space.s2),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: Space.s1,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: Space.s2,
                      children: [
                        Expanded(child: name),
                        value,
                      ],
                    ),
                    bar,
                  ],
                ),
              );
            },
          ),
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

class _WeekNumbers extends StatelessWidget {
  const _WeekNumbers({
    required this.summary,
    required this.goalHours,
    required this.isCurrentWeek,
  });

  final _WeekSummary summary;
  final int goalHours;
  final bool isCurrentWeek;

  @override
  Widget build(BuildContext context) {
    final g = Theme.of(context).grove;
    final total = summary.totalMinutes;
    final entryCount = summary.entries.length;
    final activeDays = summary.activeDays;
    final goalRatio = goalHours > 0 ? total / (goalHours * 60) : null;
    Widget fact(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: MergeSemantics(
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: Space.s3,
          children: [
            Text(label, style: AppText.body.copyWith(color: g.inkMuted)),
            Text(
              value,
              style: AppText.label.copyWith(
                color: g.ink,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (goalRatio != null) ...[
          fact(
            'Weekly goal',
            '${(goalRatio * 100).round()}% of '
                '${isCurrentWeek ? '' : 'current '}${goalHours}h goal',
          ),
          LedgerProgress(value: goalRatio),
          const SizedBox(height: Space.s2),
        ],
        if (entryCount > 0)
          fact(
            'Total',
            '${_formatMinutes(total)} in $entryCount '
                '${entryCount == 1 ? 'entry' : 'entries'}',
          ),
        if (activeDays > 0)
          fact(
            'Average',
            '${_formatMinutes(total ~/ activeDays)} over $activeDays active '
                '${activeDays == 1 ? 'day' : 'days'}',
          ),
        if (summary.busiestDay case (final day, final minutes))
          fact(
            'Busiest day',
            '${weekdayName(day.weekday)}, ${_formatMinutes(minutes)}',
          ),
      ],
    );
  }
}
