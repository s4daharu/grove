import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/work_entry.dart';
import '../theme/app_theme.dart';
import '../theme/timer_display.dart';
import '../widgets/ui/ledger_duration.dart';
import '../widgets/ui/ledger_progress.dart';
import '../widgets/ui/grove_sliver_header.dart';
import '../widgets/appear_in.dart';
import '../widgets/ui/grove_card.dart';
import '../widgets/ui/category_pill.dart';
import '../widgets/ui/chip_row.dart';
import '../widgets/ui/project_picker.dart';
import '../widgets/ui/empty_state.dart';
import 'focus_session_page.dart';
import '../widgets/work_entry_editor.dart';
import '../widgets/work_entry_tile.dart';
import 'workspace_controller.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    required this.workspace,
    required this.entries,
    required this.projects,
    required this.weekStartsMonday,
    required this.onAddEntry,
    required this.onEditEntry,
    required this.onOpenTimeline,
    required this.onDeleteEntry,
    this.onOpenInsights,
    this.weeklyGoalHours = 0,
    this.usesSharedTimerPlayer = false,
    this.now,
    super.key,
  });

  final WorkspaceController workspace;
  final List<WorkEntry> entries;
  final List<String> projects;
  final bool weekStartsMonday;
  final ValueChanged<WorkEntry> onAddEntry;
  final ValueChanged<WorkEntry> onEditEntry;
  final VoidCallback onOpenTimeline;
  final ValueChanged<WorkEntry> onDeleteEntry;
  final VoidCallback? onOpenInsights;
  final int weeklyGoalHours;

  /// The shell shows the shared timer player on compact tabs.
  final bool usesSharedTimerPlayer;
  final DateTime? now;

  @override
  State<HomeScreen> createState() => HomeScreenState();
}

class HomeScreenState extends State<HomeScreen> {
  DateTime get activeDisplayDay => _activeDisplayDay;
  DateTime? _selectedDay;
  List<WorkEntry>? _sortedSource;
  List<WorkEntry> _cachedSorted = const [];
  List<WorkEntry>? _presetSource;
  DateTime? _presetDay;
  bool _savingPreset = false;
  bool _showWeek = true;
  List<_SmartPreset> _cachedPresets = const [];
  late bool _hasActiveTimer;

  bool get _timerIsActive =>
      widget.workspace.isTimerRunning || widget.workspace.hasTimerActive;

  @override
  void initState() {
    super.initState();
    _hasActiveTimer = _timerIsActive;
    widget.workspace.addListener(_onTimerActivityChanged);
  }

  @override
  void didUpdateWidget(covariant HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.workspace != widget.workspace) {
      oldWidget.workspace.removeListener(_onTimerActivityChanged);
      _hasActiveTimer = _timerIsActive;
      widget.workspace.addListener(_onTimerActivityChanged);
    }
  }

  @override
  void dispose() {
    widget.workspace.removeListener(_onTimerActivityChanged);
    super.dispose();
  }

  void _onTimerActivityChanged() {
    final active = _timerIsActive;
    if (active != _hasActiveTimer) setState(() => _hasActiveTimer = active);
  }

  DateTime get _effectiveNow => widget.now ?? DateTime.now();

  List<WorkEntry> get _sortedEntries {
    if (identical(_sortedSource, widget.entries)) return _cachedSorted;
    final sorted = [...widget.entries];
    sorted.sort((a, b) => b.date.compareTo(a.date));
    _sortedSource = widget.entries;
    _cachedSorted = sorted;
    return sorted;
  }

  DateTime get _weekStart =>
      weekStartFor(_effectiveNow, monday: widget.weekStartsMonday);

  DateTime get _weekEnd =>
      DateTime(_weekStart.year, _weekStart.month, _weekStart.day + 7);

  List<WorkEntry> get _thisWeekEntries => widget.entries
      .where(
        (entry) =>
            !calendarDate(entry.date).isBefore(_weekStart) &&
            calendarDate(entry.date).isBefore(_weekEnd) &&
            !calendarDate(entry.date).isAfter(calendarDate(_effectiveNow)),
      )
      .toList();

  int get _thisWeekMinutes =>
      _thisWeekEntries.fold(0, (sum, entry) => sum + entry.minutes);

  DateTime get _activeDisplayDay => _selectedDay ?? calendarDate(_effectiveNow);

  bool get _isDisplayingToday =>
      calendarDate(_activeDisplayDay) == calendarDate(_effectiveNow);

  bool get _isDisplayingFuture =>
      _activeDisplayDay.isAfter(calendarDate(_effectiveNow));

  List<WorkEntry> get _displayDayEntries {
    return widget.entries
        .where(
          (entry) =>
              calendarDate(entry.date) == calendarDate(_activeDisplayDay),
        )
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));
  }

  List<_SmartPreset> _smartPresets(DateTime today) {
    if (identical(_presetSource, widget.entries) && _presetDay == today) {
      return _cachedPresets;
    }
    final counts = <_SmartPreset, int>{};
    for (final entry in widget.entries) {
      if (calendarDate(entry.date).isAfter(today)) continue;
      final preset = (
        title: entry.title,
        project: entry.project,
        category: entry.category,
        duration: entry.duration,
      );
      counts[preset] = (counts[preset] ?? 0) + 1;
    }
    final ranked = counts.keys.toList()
      ..sort((a, b) => counts[b]!.compareTo(counts[a]!));
    _presetSource = widget.entries;
    _presetDay = today;
    return _cachedPresets = ranked.take(3).toList();
  }

  WorkEntry _presetEntry(_SmartPreset preset, DateTime day, {String id = ''}) =>
      WorkEntry(
        id: id,
        title: preset.title,
        project: preset.project,
        duration: preset.duration,
        date: day,
        category: preset.category,
      );

  // The phone may have sat idle over midnight without rebuilding. Today
  // follows the clock; an explicitly selected past day stays fixed.
  DateTime _presetTarget(DateTime renderedToday) {
    final today = calendarDate(_effectiveNow);
    if (today != renderedToday) setState(() {});
    return _selectedDay ?? today;
  }

  Future<void> _logPreset(_SmartPreset preset, DateTime day) async {
    if (_savingPreset || day.isAfter(calendarDate(_effectiveNow))) return;
    final workspace = widget.workspace;
    final entry = _presetEntry(
      preset,
      day,
      id: 'quick-log:${DateTime.now().microsecondsSinceEpoch}',
    );
    setState(() => _savingPreset = true);
    final saved = await workspace.addQuickLog(entry, now: widget.now);
    if (!mounted) return;
    setState(() => _savingPreset = false);
    if (widget.workspace != workspace) return;
    final messenger = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
    if (saved == null) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Quick log could not be saved. Try again.'),
        ),
      );
      return;
    }
    HapticFeedback.selectionClick();
    messenger.showSnackBar(
      SnackBar(
        persist: false,
        duration: const Duration(seconds: 6),
        content: Text(
          'Logged "${entry.title}" · ${_datedLabel(day, calendarDate(_effectiveNow))}',
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
        ),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () async {
            if (!mounted || widget.workspace != workspace) return;
            final undone = await workspace.undoQuickLog(saved);
            if (!undone && mounted && messenger.mounted) {
              messenger.showSnackBar(
                const SnackBar(content: Text('Quick log could not be undone.')),
              );
            }
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final today = calendarDate(_effectiveNow);
    final target = _activeDisplayDay;
    final recentEntries = _sortedEntries
        .where((entry) => !calendarDate(entry.date).isAfter(today))
        .take(4)
        .toList();
    final dayEntries = _displayDayEntries;
    final displayEntries = _isDisplayingToday ? recentEntries : dayEntries;
    final canLogForDay = !_isDisplayingFuture;
    final theme = Theme.of(context);
    final size = MediaQuery.sizeOf(context);
    final compact = size.width < 600;
    final shortViewport = size.height < 740 && size.width < 900;
    final needsEarlyActions =
        shortViewport && MediaQuery.textScalerOf(context).scale(13) >= 20;
    final hasSharedPlayer = compact && widget.usesSharedTimerPlayer;
    final showLeadActions =
        compact &&
        _isDisplayingToday &&
        displayEntries.isEmpty &&
        !_hasActiveTimer;
    final leadWithActiveActions =
        compact && !hasSharedPlayer && _hasActiveTimer && needsEarlyActions;
    final presets = canLogForDay
        ? _smartPresets(today)
        : const <_SmartPreset>[];

    final focusTimer = _LiveFocusTimer(
      key: const ValueKey('home-focus-timer'),
      workspace: widget.workspace,
      compact: compact,
      showStartFocus: displayEntries.isNotEmpty,
      sharedPlayer: hasSharedPlayer,
    );
    final content = <Widget>[
      if (leadWithActiveActions) ...[focusTimer, const SizedBox(height: 16)],
      if (showLeadActions && needsEarlyActions) ...[
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            FilledButton.icon(
              key: const ValueKey('editorial-first-log'),
              style: _compactPrimaryButton(theme.grove),
              onPressed: () =>
                  _showEntrySheet(context, targetDate: _activeDisplayDay),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Log entry'),
            ),
            focusTimer,
          ],
        ),
        const SizedBox(height: 12),
      ],
      _Header(
        date: target,
        weekExpanded: _showWeek,
        onToggleWeek: () => setState(() => _showWeek = !_showWeek),
      ),
      if (_showWeek)
        _WeekDayStrip(
          weekStart: _weekStart,
          selectedDay: _activeDisplayDay,
          today: today,
          entries: widget.entries,
          onSelectDay: (day) {
            HapticFeedback.selectionClick();
            setState(() => _selectedDay = day == today ? null : day);
          },
        ),
      const SizedBox(height: Space.s2),
      _DaySummary(
        dayLabel: shortDayLabel(target, now: today),
        onBackToToday: _isDisplayingToday
            ? null
            : () => setState(() => _selectedDay = null),
        dayMinutes: dayEntries.fold<int>(
          0,
          (sum, entry) => sum + entry.minutes,
        ),
        entryCount: dayEntries.length,
        weekMinutes: _thisWeekMinutes,
        goalHours: widget.weeklyGoalHours,
        onOpenInsights: widget.onOpenInsights,
        startFocus:
            compact &&
                !_hasActiveTimer &&
                !(showLeadActions && needsEarlyActions)
            ? focusTimer
            : null,
      ),
      if (showLeadActions && !needsEarlyActions) ...[
        const SizedBox(height: Space.s3),
        FilledButton.icon(
          key: const ValueKey('editorial-first-log'),
          style: _compactPrimaryButton(theme.grove),
          onPressed: () =>
              _showEntrySheet(context, targetDate: _activeDisplayDay),
          icon: const Icon(Icons.add_rounded),
          label: const Text('Log entry'),
        ),
      ],
      if (!compact || (_hasActiveTimer && !leadWithActiveActions)) ...[
        const SizedBox(height: Space.s2),
        focusTimer,
      ],
      const SizedBox(height: Space.s3),
      _SectionHeader(
        title: _isDisplayingToday
            ? 'Work log'
            : '${shortDayLabel(target, now: today)} work',
        actionLabel: 'Timeline',
        onPressed: widget.onOpenTimeline,
      ),
      Divider(height: 1, color: theme.grove.hairline),
      const SizedBox(height: Space.s2),
      AnimatedSwitcher(
        duration: Motion.duration(context),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.04),
              end: Offset.zero,
            ).animate(animation),
            child: child,
          ),
        ),
        child: displayEntries.isEmpty
            ? (compact
                  ? Padding(
                      key: ValueKey(
                        'home-empty-${_activeDisplayDay.toIso8601String()}',
                      ),
                      padding: const EdgeInsets.only(bottom: 12, top: 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _isDisplayingToday
                                ? 'No work logged yet.'
                                : 'No work recorded for ${shortDayLabel(target, now: today)}.',
                            style: AppText.body.copyWith(
                              color: theme.grove.inkMuted,
                            ),
                          ),
                          if (!showLeadActions && canLogForDay)
                            TextButton(
                              onPressed: () => _showEntrySheet(
                                context,
                                targetDate: _activeDisplayDay,
                              ),
                              style: TextButton.styleFrom(
                                foregroundColor: theme.grove.brand,
                              ),
                              child: const Text('Log entry'),
                            ),
                        ],
                      ),
                    )
                  : _EmptyEntries(
                      key: ValueKey(
                        'home-empty-${_activeDisplayDay.toIso8601String()}',
                      ),
                      label: _isDisplayingToday
                          ? 'Start with the work you finished today.'
                          : 'No work recorded for ${shortDayLabel(target, now: today)}.',
                      onLog: canLogForDay
                          ? () => _showEntrySheet(
                              context,
                              targetDate: _activeDisplayDay,
                            )
                          : null,
                      onStartTimer: () {
                        HapticFeedback.lightImpact();
                        widget.workspace.startTimer();
                      },
                    ))
            : Column(
                key: ValueKey(
                  'home-entries-${_activeDisplayDay.toIso8601String()}',
                ),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (index, entry) in displayEntries.indexed) ...[
                    if (_isDisplayingToday &&
                        (calendarDate(entry.date) != today ||
                            calendarDate(displayEntries.last.date) != today) &&
                        (index == 0 ||
                            calendarDate(entry.date) !=
                                calendarDate(displayEntries[index - 1].date)))
                      Padding(
                        padding: const EdgeInsets.only(bottom: Space.s2),
                        child: Semantics(
                          header: true,
                          child: Text(
                            _datedLabel(calendarDate(entry.date), today),
                            style: AppText.caption.copyWith(
                              color: theme.grove.inkMuted,
                            ),
                          ),
                        ),
                      ),
                    Padding(
                      padding: EdgeInsets.only(
                        bottom:
                            index + 1 < displayEntries.length &&
                                calendarDate(displayEntries[index + 1].date) !=
                                    calendarDate(entry.date)
                            ? Space.s2
                            : 0,
                      ),
                      child: AppearIn(
                        delay: Duration(milliseconds: math.min(index, 5) * 30),
                        key: ValueKey('home-entry-${entry.id}'),
                        child: WorkEntryTile(
                          entry: entry,
                          showDate: false,
                          showTimelineNode: true,
                          isFirstInGroup:
                              index == 0 ||
                              calendarDate(displayEntries[index - 1].date) !=
                                  calendarDate(entry.date),
                          isLastInGroup:
                              index == displayEntries.length - 1 ||
                              calendarDate(displayEntries[index + 1].date) !=
                                  calendarDate(entry.date),
                          onTap: () => showEntryDetailSheet(
                            context,
                            dayLabelNow: today,
                            entry: entry,
                            onEdit: () =>
                                _showEntrySheet(context, initialEntry: entry),
                            onDuplicate: () => _duplicateEntry(context, entry),
                            onDelete: () => _confirmDeleteEntry(context, entry),
                          ),
                          onEdit: () =>
                              _showEntrySheet(context, initialEntry: entry),
                          onDuplicate: () => _duplicateEntry(context, entry),
                          onDelete: () => _confirmDeleteEntry(context, entry),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
      ),
      if (presets.isNotEmpty) ...[
        const SizedBox(height: Space.s2),
        Divider(height: 1, color: theme.grove.hairline),
        const SizedBox(height: Space.s4),
        _SmartPresetsSection(
          presets: presets,
          target: _datedLabel(target, today, forLogging: true),
          saving: _savingPreset,
          onTapPreset: (preset) => _logPreset(preset, _presetTarget(today)),
          onEditPreset: (preset) {
            final day = _presetTarget(today);
            _showEntrySheet(
              context,
              initialEntry: _presetEntry(preset, day),
              targetDate: day,
              isDuplicate: true,
            );
          },
        ),
        const SizedBox(height: Space.s2),
      ],
    ];
    final body = SafeArea(
      bottom: false,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide =
              MediaQuery.sizeOf(context).width >= 840 &&
              constraints.maxWidth >= 700;
          final padding = EdgeInsets.fromLTRB(
            Space.gutter(context),
            12,
            Space.gutter(context),
            24 + MediaQuery.paddingOf(context).bottom,
          );
          final recentIndex = content.indexWhere(
            (child) => child is _SectionHeader,
          );
          return Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: wide ? 1200 : 640),
              child: wide
                  ? ListView(
                      padding: padding,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: content.take(recentIndex).toList(),
                              ),
                            ),
                            const SizedBox(width: 28),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: content.skip(recentIndex).toList(),
                              ),
                            ),
                          ],
                        ),
                      ],
                    )
                  : ListView(padding: padding, children: content),
            ),
          );
        },
      ),
    );

    return Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: theme.grove.canvas,
      body: body,
    );
  }

  void _duplicateEntry(BuildContext context, WorkEntry entry) {
    _showEntrySheet(
      context,
      initialEntry: entry,
      targetDate: calendarDate(_effectiveNow),
      isDuplicate: true,
    );
  }

  Future<void> _confirmDeleteEntry(
    BuildContext context,
    WorkEntry entry,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this entry?'),
        content: Text(
          '"${entry.title}" will be removed. You can undo this immediately after deleting.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).grove.danger,
              foregroundColor: Theme.of(context).grove.canvas,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (context.mounted && confirmed == true) widget.onDeleteEntry(entry);
  }

  /// Opens the entry editor and reports whether the entry was saved.
  Future<bool> _showEntrySheet(
    BuildContext context, {
    WorkEntry? initialEntry,
    DateTime? targetDate,
    bool isDuplicate = false,
  }) async {
    if (targetDate != null &&
        calendarDate(targetDate).isAfter(calendarDate(_effectiveNow))) {
      return false;
    }
    final isNew = initialEntry == null || isDuplicate;
    final suggestedProject = isNew && _sortedEntries.isNotEmpty
        ? _sortedEntries.first.project
        : null;
    final suggestedCategory = isNew && _sortedEntries.isNotEmpty
        ? _sortedEntries.first.category
        : null;

    final result = await showWorkEntryEditorSheet(
      context: context,
      builder: (_) => WorkEntryEditor(
        projects: widget.projects,
        entry: initialEntry,
        initialDate: targetDate,
        suggestedProject: suggestedProject,
        suggestedCategory: suggestedCategory,
        isDuplicate: isDuplicate,
      ),
    );
    if (!context.mounted || result == null) return false;
    if (isNew) {
      widget.onAddEntry(result);
    } else {
      widget.onEditEntry(result);
    }
    return true;
  }
}

String _datedLabel(DateTime date, DateTime today, {bool forLogging = false}) {
  final day = '${shortMonth(date.month)} ${date.day}';
  final absolute = date.year == today.year ? day : '$day, ${date.year}';
  final relative = shortDayLabel(date, now: today);
  if (relative == day) return forLogging ? 'For $absolute' : absolute;
  return forLogging
      ? 'For ${relative.toLowerCase()} · $absolute'
      : '$relative · $absolute';
}

typedef _SmartPreset = ({
  String title,
  String project,
  String category,
  Duration duration,
});

class _SmartPresetsSection extends StatelessWidget {
  const _SmartPresetsSection({
    required this.presets,
    required this.target,
    required this.saving,
    required this.onTapPreset,
    required this.onEditPreset,
  });

  final List<_SmartPreset> presets;
  final String target;
  final bool saving;
  final ValueChanged<_SmartPreset> onTapPreset;
  final ValueChanged<_SmartPreset> onEditPreset;

  @override
  Widget build(BuildContext context) {
    final g = Theme.of(context).grove;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: Space.s2,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Semantics(
              header: true,
              child: Text(
                'Quick repeat',
                style: AppText.ledgerSection.copyWith(color: g.ink),
              ),
            ),
            Text(
              saving ? 'Saving…' : target,
              style: AppText.caption.copyWith(color: g.inkMuted),
            ),
          ],
        ),
        const SizedBox(height: Space.s2),
        for (final (index, preset) in presets.indexed) ...[
          if (index > 0) Divider(height: 1, color: g.hairline),
          _presetRow(context, preset),
        ],
      ],
    );
  }

  Widget _presetRow(BuildContext context, _SmartPreset preset) {
    final g = Theme.of(context).grove;
    final duration = formatEntryDuration(preset.duration);
    final large = MediaQuery.textScalerOf(context).scale(13) >= 17;
    void edit() => onEditPreset(preset);
    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '+ ${preset.title}',
          maxLines: large ? 3 : 2,
          overflow: TextOverflow.ellipsis,
          style: AppText.title3.copyWith(color: g.ink),
        ),
        const SizedBox(height: Space.s1),
        Wrap(
          spacing: Space.s2,
          runSpacing: 2,
          children: [
            Text(duration, style: AppText.label.copyWith(color: g.brand)),
            Text(
              preset.category,
              style: AppText.caption.copyWith(color: g.inkMuted),
            ),
            Text(
              preset.project,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppText.caption.copyWith(color: g.inkMuted),
            ),
          ],
        ),
      ],
    );
    final repeat = DecoratedBox(
      decoration: BoxDecoration(
        color: g.brandSoft,
        borderRadius: BorderRadius.circular(Radii.sm),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Space.s2,
          vertical: Space.s3,
        ),
        child: Text(
          'Repeat',
          style: AppText.label.copyWith(color: g.onBrandSoft),
        ),
      ),
    );
    return Row(
      children: [
        Expanded(
          child: Semantics(
            button: true,
            label:
                'Log ${preset.title}, $duration, ${preset.project}, ${preset.category}. $target',
            child: InkWell(
              onTap: saving ? null : () => onTapPreset(preset),
              onLongPress: edit,
              borderRadius: BorderRadius.circular(Radii.sm),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: Space.s3),
                child: ExcludeSemantics(
                  child: large
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            details,
                            const SizedBox(height: Space.s2),
                            repeat,
                          ],
                        )
                      : Row(
                          children: [
                            Icon(
                              Icons.schedule_outlined,
                              size: 22,
                              color: g.inkMuted,
                            ),
                            const SizedBox(width: Space.s3),
                            Expanded(child: details),
                            const SizedBox(width: Space.s2),
                            repeat,
                          ],
                        ),
                ),
              ),
            ),
          ),
        ),
        IconButton(
          tooltip: 'Edit before logging ${preset.title}',
          onPressed: edit,
          icon: Icon(Icons.edit_outlined, size: 19, color: g.brand),
          style: IconButton.styleFrom(minimumSize: const Size.square(48)),
        ),
      ],
    );
  }
}

class _WeekDayStrip extends StatelessWidget {
  const _WeekDayStrip({
    required this.weekStart,
    required this.selectedDay,
    required this.today,
    required this.entries,
    required this.onSelectDay,
  });

  final DateTime weekStart;
  final DateTime selectedDay;
  final DateTime today;
  final List<WorkEntry> entries;
  final ValueChanged<DateTime> onSelectDay;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final g = theme.grove;
    final useShortLabels =
        MediaQuery.sizeOf(context).width < 400 &&
        MediaQuery.textScalerOf(context).scale(11) >= 18;
    final days = List.generate(
      7,
      (i) => DateTime(weekStart.year, weekStart.month, weekStart.day + i),
    );
    final minutesByDay = <DateTime, int>{for (final day in days) day: 0};
    for (final entry in entries) {
      final day = calendarDate(entry.date);
      if (minutesByDay.containsKey(day)) {
        minutesByDay[day] = minutesByDay[day]! + entry.minutes;
      }
    }

    return Container(
      padding: const EdgeInsets.only(top: Space.s2),
      decoration: BoxDecoration(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(Radii.md),
      ),
      child: Row(
        children: days.map((day) {
          final isSelected = calendarDate(day) == calendarDate(selectedDay);
          final isToday = calendarDate(day) == calendarDate(today);
          final isFuture = calendarDate(day).isAfter(calendarDate(today));

          final dayMinutes = minutesByDay[day]!;

          return Expanded(
            child: Semantics(
              button: true,
              selected: isSelected,
              excludeSemantics: true,
              label:
                  '${shortDayLabel(day, now: today)}${isFuture ? ', upcoming' : ''}',
              value: '${formatDuration(Duration(minutes: dayMinutes))} logged',
              onTap: () => onSelectDay(day),
              child: InkWell(
                onTap: () => onSelectDay(day),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: Space.s1),
                  decoration: BoxDecoration(
                    color: isSelected ? g.brandSoft : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isToday || isSelected
                          ? g.brand
                          : Colors.transparent,
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        useShortLabels
                            ? shortWeekday(day.weekday).substring(0, 2)
                            : shortWeekday(day.weekday),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: isSelected ? g.brand : g.inkMuted,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${day.day}',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: isToday || isSelected
                              ? FontWeight.w800
                              : FontWeight.w600,
                          color: isSelected
                              ? g.brand
                              : (isFuture ? g.inkMuted : g.ink),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        width: 4,
                        height: 4,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(Radii.xs),
                          color: dayMinutes > 0
                              ? g.brandFill
                              : Colors.transparent,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _LiveFocusTimer extends StatefulWidget {
  const _LiveFocusTimer({
    required this.workspace,
    this.compact = false,
    this.showStartFocus = false,
    this.sharedPlayer = false,
    super.key,
  });

  final WorkspaceController workspace;
  final bool compact;
  final bool showStartFocus;
  final bool sharedPlayer;

  @override
  State<_LiveFocusTimer> createState() => _LiveFocusTimerState();
}

class _LiveFocusTimerState extends State<_LiveFocusTimer> {
  bool _isExpanded = false;
  late TextEditingController _titleController;
  late TextEditingController _projectController;
  final _projectFocus = FocusNode();

  WorkspaceController get _workspace => widget.workspace;

  @override
  void initState() {
    super.initState();
    _isExpanded = _workspace.hasTimerActive;
    _titleController = TextEditingController(text: _workspace.timerTitle);
    _projectController = TextEditingController(text: _workspace.timerProject);
    _workspace.addListener(_onWorkspaceChanged);
  }

  @override
  void didUpdateWidget(covariant _LiveFocusTimer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.workspace != widget.workspace) {
      oldWidget.workspace.removeListener(_onWorkspaceChanged);
      widget.workspace.addListener(_onWorkspaceChanged);
    }
    if (_projectController.text.trim().isEmpty &&
        !_projectFocus.hasFocus &&
        _workspace.projects.isNotEmpty) {
      _projectController.text = _workspace.projects.first;
    }
  }

  @override
  void dispose() {
    _workspace.removeListener(_onWorkspaceChanged);
    _titleController.dispose();
    _projectController.dispose();
    _projectFocus.dispose();
    super.dispose();
  }

  void _onWorkspaceChanged() {
    if (_titleController.text != _workspace.timerTitle) {
      _titleController.text = _workspace.timerTitle;
    }
    if (!_projectFocus.hasFocus &&
        _projectController.text != _workspace.timerProject) {
      _projectController.text = _workspace.timerProject;
    }
    if (mounted) setState(() {});
  }

  void _start() {
    HapticFeedback.lightImpact();
    _workspace.startTimer();
    if (!widget.compact) setState(() => _isExpanded = true);
  }

  void _pause() {
    HapticFeedback.lightImpact();
    _workspace.pauseTimer();
  }

  void _reset() {
    HapticFeedback.lightImpact();
    _workspace.resetTimer();
    _titleController.clear();
  }

  Future<void> _logSession() => showLiveTimerLogReview(context, _workspace);

  Widget _buildCompactTimer(
    BuildContext context,
    bool isRunning,
    Duration elapsed,
  ) {
    final g = Theme.of(context).grove;
    final largeText = MediaQuery.textScalerOf(context).scale(13) >= 20;
    if (!isRunning && !_workspace.hasTimerActive) {
      return Tooltip(
        message: 'Start Timer',
        child: FilledButton.icon(
          style: _compactPrimaryButton(g),
          onPressed: _start,
          icon: const Icon(Icons.play_arrow_rounded),
          label: Text(widget.showStartFocus ? 'Start focus' : 'Start timer'),
        ),
      );
    }

    if (widget.sharedPlayer) {
      final focus = OutlinedButton.icon(
        style: _compactSecondaryButton(context),
        onPressed: _openFocus,
        icon: const Icon(Icons.timer_outlined),
        label: const Text('Open Focus'),
      );
      final log = TextButton.icon(
        key: const ValueKey('home-log-live-session'),
        onPressed: _workspace.isReviewingTimerLog ? null : _logSession,
        icon: const Icon(Icons.check_rounded),
        label: const Text('Log session'),
      );
      if (largeText || MediaQuery.sizeOf(context).width < 360) {
        return Wrap(
          spacing: Space.s2,
          runSpacing: Space.s1,
          children: [focus, log],
        );
      }
      return Row(
        children: [
          Expanded(child: focus),
          const SizedBox(width: Space.s2),
          Expanded(child: log),
        ],
      );
    }

    final title = _workspace.timerTitle.trim();
    return DecoratedBox(
      key: const ValueKey('editorial-active-timer'),
      decoration: BoxDecoration(
        color: g.surface,
        borderRadius: BorderRadius.circular(Radii.md),
        border: Border.all(color: g.hairline),
      ),
      child: Padding(
        padding: EdgeInsets.all(largeText ? 12 : 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isRunning ? 'FOCUS · RUNNING' : 'FOCUS · PAUSED',
              style: AppText.eyebrow.copyWith(color: g.brand),
            ),
            const SizedBox(height: 3),
            Text(
              formatLiveTimer(elapsed),
              style: (largeText ? AppText.numeralL : AppText.numeralXL)
                  .copyWith(color: g.ink),
            ),
            if (title.isNotEmpty)
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppText.title3.copyWith(color: g.ink),
              ),
            Text(
              '${_workspace.timerProject} · ${_workspace.timerCategory}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppText.caption.copyWith(color: g.inkMuted),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                FilledButton.icon(
                  style: _compactPrimaryButton(g),
                  onPressed: isRunning ? _pause : _start,
                  icon: Icon(
                    isRunning ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  ),
                  label: Text(isRunning ? 'Pause' : 'Resume'),
                ),
                OutlinedButton(
                  style: _compactSecondaryButton(context),
                  onPressed: _workspace.isReviewingTimerLog
                      ? null
                      : _logSession,
                  child: const Text('Log'),
                ),
                TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: g.brand,
                    minimumSize: const Size(48, 48),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  onPressed: _openFocus,
                  child: const Text('Open Focus'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _openFocus() => unawaited(
    showFocusSession(context, workspace: _workspace, onLog: _logSession),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isRunning = _workspace.isTimerRunning;
    final elapsed = _workspace.timerElapsed;
    if (widget.compact) {
      return _buildCompactTimer(context, isRunning, elapsed);
    }
    final hasElapsed = elapsed > Duration.zero;
    final category = workCategories.contains(_workspace.timerCategory)
        ? _workspace.timerCategory
        : workCategories.first;

    return Container(
      decoration: BoxDecoration(
        color: theme.grove.surface,
        borderRadius: BorderRadius.circular(Radii.lg),
        border: Border.all(
          color: isRunning ? theme.grove.accent : theme.appLine,
          width: isRunning ? 1.5 : 1.0,
        ),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: () => setState(() => _isExpanded = !_isExpanded),
            borderRadius: BorderRadius.circular(Radii.lg),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: isRunning
                          ? theme.grove.brandSoft
                          : theme.appForestLight,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isRunning ? Icons.timer_rounded : Icons.timer_outlined,
                      size: 20,
                      color: isRunning ? theme.grove.brand : theme.appForest,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Live Tracker',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontSize: 14,
                          ),
                        ),
                        Text(
                          isRunning
                              ? 'Tracking active session...'
                              : hasElapsed
                              ? 'Session paused'
                              : 'Track work in real-time',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                  Text(
                    formatLiveTimer(elapsed),
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: isRunning ? theme.appForest : theme.appInk,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 6),
                  if (_workspace.hasTimerActive)
                    IconButton(
                      tooltip: 'Focus',
                      onPressed: () => showFocusSession(
                        context,
                        workspace: _workspace,
                        onLog: _logSession,
                      ),
                      icon: const Icon(Icons.open_in_full_rounded, size: 20),
                    )
                  else
                    IconButton(
                      tooltip: 'Start Timer',
                      onPressed: _start,
                      icon: const Icon(Icons.play_arrow_rounded),
                    ),
                ],
              ),
            ),
          ),
          if (_isExpanded || hasElapsed) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _titleController,
                    onChanged: (value) =>
                        _workspace.updateTimerDetails(title: value),
                    decoration: const InputDecoration(
                      hintText: 'What are you working on right now?',
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  ChipRow(
                    selectedIndex: workCategories.indexOf(category),
                    children: [
                      for (final name in workCategories)
                        CategoryPill(
                          category: name,
                          selected: category == name,
                          onTap: () =>
                              _workspace.updateTimerDetails(category: name),
                        ),
                    ],
                  ),
                  ProjectPicker(
                    projects: _workspace.projects,
                    controller: _projectController,
                    focusNode: _projectFocus,
                    onChanged: (value) {
                      if (value.trim().isNotEmpty) {
                        _workspace.updateTimerDetails(project: value);
                      }
                    },
                  ),
                  const SizedBox(height: 14),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (!isRunning)
                        FilledButton.icon(
                          onPressed: _start,
                          icon: const Icon(Icons.play_arrow_rounded),
                          label: Text(hasElapsed ? 'Resume' : 'Start Timer'),
                        )
                      else
                        FilledButton.tonalIcon(
                          style: FilledButton.styleFrom(
                            backgroundColor: Theme.of(context).grove.brandSoft,
                            foregroundColor: Theme.of(context).grove.brand,
                          ),
                          onPressed: _pause,
                          icon: const Icon(Icons.pause_rounded),
                          label: const Text('Pause'),
                        ),
                      if (hasElapsed) ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            IconButton.outlined(
                              onPressed: _reset,
                              tooltip: 'Reset timer',
                              icon: const Icon(Icons.refresh_rounded),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: _logSession,
                                style: FilledButton.styleFrom(
                                  backgroundColor: theme.grove.brandFill,
                                  foregroundColor: theme.grove.onBrandFill,
                                ),
                                icon: const Icon(Icons.check_rounded),
                                label: const Text('Log'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

ButtonStyle _compactPrimaryButton(GroveTokens g) => FilledButton.styleFrom(
  backgroundColor: g.brandFill,
  foregroundColor: g.onBrandFill,
  minimumSize: const Size(48, 48),
  padding: const EdgeInsets.symmetric(horizontal: 12),
);

ButtonStyle _compactSecondaryButton(BuildContext context) {
  final theme = Theme.of(context);
  return OutlinedButton.styleFrom(
    foregroundColor: theme.grove.brand,
    side: BorderSide(color: theme.colorScheme.outline),
    minimumSize: const Size(48, 48),
    padding: const EdgeInsets.symmetric(horizontal: 12),
  );
}

class _DaySummary extends StatelessWidget {
  const _DaySummary({
    required this.dayLabel,
    required this.onBackToToday,
    required this.dayMinutes,
    required this.entryCount,
    required this.weekMinutes,
    required this.goalHours,
    required this.onOpenInsights,
    required this.startFocus,
  });

  final String dayLabel;
  final VoidCallback? onBackToToday;
  final int dayMinutes;
  final int entryCount;
  final int weekMinutes;
  final int goalHours;
  final VoidCallback? onOpenInsights;
  final Widget? startFocus;

  @override
  Widget build(BuildContext context) {
    final g = Theme.of(context).grove;
    final hasGoal = goalHours > 0;
    final weekTotal = formatDuration(Duration(minutes: weekMinutes));
    final large = MediaQuery.textScalerOf(context).scale(13) >= 18;
    final goal = InkWell(
      borderRadius: BorderRadius.circular(Radii.sm),
      onTap: onOpenInsights,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: Space.s2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: Space.s2,
                runSpacing: 2,
                children: [
                  Text(
                    hasGoal && MediaQuery.sizeOf(context).width >= 600
                        ? 'Weekly Goal'
                        : 'This week',
                    style: AppText.body.copyWith(color: g.inkMuted),
                  ),
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: weekTotal,
                          style: TextStyle(
                            color: g.ink,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (hasGoal) TextSpan(text: ' of ${goalHours}h'),
                      ],
                    ),
                    style: AppText.body.copyWith(color: g.inkMuted),
                  ),
                ],
              ),
              if (hasGoal) ...[
                const SizedBox(height: Space.s2),
                LedgerProgress(
                  value: (weekMinutes / (goalHours * 60)).clamp(0.0, 1.0),
                ),
              ],
            ],
          ),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: Space.s2,
          children: [
            Semantics(
              header: true,
              child: Text(
                dayLabel,
                style: AppText.ledgerHeading.copyWith(color: g.ink),
              ),
            ),
            if (onBackToToday != null)
              TextButton(
                onPressed: onBackToToday,
                child: const Text('Back to today'),
              )
            else
              Text(
                '$entryCount ${entryCount == 1 ? 'entry' : 'entries'}',
                style: AppText.body.copyWith(color: g.inkMuted),
              ),
          ],
        ),
        const SizedBox(height: Space.s1),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: Space.s2,
          runSpacing: Space.s2,
          children: [
            LedgerDuration(
              key: const ValueKey('editorial-daily-time'),
              minutes: dayMinutes,
              fontSize: large ? 40 : 64,
            ),
            ?startFocus,
          ],
        ),
        const SizedBox(height: Space.s2),
        if (onOpenInsights == null)
          goal
        else
          Semantics(button: true, label: 'Open weekly insights', child: goal),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.date,
    required this.weekExpanded,
    required this.onToggleWeek,
  });

  final DateTime date;
  final bool weekExpanded;
  final VoidCallback onToggleWeek;

  @override
  Widget build(BuildContext context) {
    final g = Theme.of(context).grove;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: Space.s2,
          children: [
            const LedgerWordmark(),
            Tooltip(
              message: weekExpanded ? 'Hide week' : 'Show week',
              child: TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: g.inkMuted,
                  minimumSize: const Size(48, 48),
                  padding: const EdgeInsets.symmetric(vertical: Space.s2),
                ),
                onPressed: onToggleWeek,
                child: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: Space.s2,
                  children: [
                    const Icon(Icons.calendar_today_outlined, size: 18),
                    Text(
                      '${shortWeekday(date.weekday)}, ${shortMonth(date.month)} ${date.day}',
                    ),
                    Icon(
                      weekExpanded
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      size: 18,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        Divider(height: 1, color: g.hairline),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.actionLabel,
    required this.onPressed,
  });

  final String title;
  final String actionLabel;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: Space.s2,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            style: AppText.ledgerSection.copyWith(
              color: Theme.of(context).grove.ink,
            ),
          ),
        ),
        TextButton.icon(
          onPressed: onPressed,
          style: TextButton.styleFrom(
            foregroundColor: Theme.of(context).grove.brand,
            padding: EdgeInsets.zero,
          ),
          iconAlignment: IconAlignment.end,
          label: Text(actionLabel),
          icon: const Icon(Icons.arrow_forward_rounded, size: 16),
        ),
      ],
    );
  }
}

class _EmptyEntries extends StatelessWidget {
  const _EmptyEntries({
    this.label = 'Start with the work you finished today.',
    required this.onLog,
    required this.onStartTimer,
    super.key,
  });

  final String label;
  final VoidCallback? onLog;
  final VoidCallback onStartTimer;

  @override
  Widget build(BuildContext context) {
    return GroveCard(
      padding: EdgeInsets.zero,
      child: EmptyState(
        icon: Icons.edit_note_rounded,
        title: 'Nothing logged yet',
        body: label,
        secondaryAction: FilledButton.tonalIcon(
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(context).grove.brandSoft,
            foregroundColor: Theme.of(context).grove.brand,
          ),
          onPressed: onStartTimer,
          icon: const Icon(Icons.play_arrow_rounded),
          label: const Text('Start timer'),
        ),
        action: onLog == null
            ? null
            : FilledButton.icon(
                onPressed: onLog,
                icon: const Icon(Icons.add_rounded),
                label: const Text('Log entry'),
              ),
      ),
    );
  }
}
