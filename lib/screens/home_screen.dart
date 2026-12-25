import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/work_entry.dart';
import '../theme/app_theme.dart';
import '../theme/timer_display.dart';
import '../widgets/ui/ledger_duration.dart';
import '../widgets/ui/ledger_progress.dart';
import '../widgets/ui/section_header.dart';
import '../widgets/ui/week_strip.dart';
import '../widgets/appear_in.dart';
import '../widgets/ui/grove_card.dart';
import '../widgets/ui/category_pill.dart';
import '../widgets/ui/chip_row.dart';
import '../widgets/ui/project_picker.dart';
import '../widgets/ui/empty_state.dart';
import 'focus_session_page.dart';
import '../widgets/log_work_sheet.dart';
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
  DateTime? _lastSeenWeek;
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

  DateTime get _currentWeekStart =>
      weekStartFor(_effectiveNow, monday: widget.weekStartsMonday);

  /// The week on show is always the chosen day's week.
  DateTime get _weekStart =>
      weekStartFor(_activeDisplayDay, monday: widget.weekStartsMonday);

  DateTime get _weekEnd =>
      DateTime(_weekStart.year, _weekStart.month, _weekStart.day + 7);

  bool get _isCurrentWeek => _weekStart == _currentWeekStart;

  int get _weekMinutes => widget.entries
      .where((entry) {
        final day = calendarDate(entry.date);
        return !day.isBefore(_weekStart) &&
            day.isBefore(_weekEnd) &&
            !day.isAfter(calendarDate(_effectiveNow));
      })
      .fold(0, (sum, entry) => sum + entry.minutes);

  DateTime get _activeDisplayDay => _selectedDay ?? calendarDate(_effectiveNow);

  /// When a new week begins while the app stays open, start it on today
  /// rather than on a day chosen in an earlier week.
  void _forgetSelectionWhenWeekRollsOver() {
    final currentWeek = _currentWeekStart;
    final rolledOver = _lastSeenWeek != null && _lastSeenWeek != currentWeek;
    _lastSeenWeek = currentWeek;
    if (rolledOver && !_isCurrentWeek) _selectedDay = null;
  }

  void _selectDay(DateTime? day) {
    HapticFeedback.selectionClick();
    final isToday = day == calendarDate(_effectiveNow);
    setState(() => _selectedDay = isToday ? null : day);
  }

  /// Keeps the weekday, but never moves past today.
  void _showWeek(int delta) {
    if (delta > 0 && _isCurrentWeek) return;
    final day = _activeDisplayDay;
    final today = calendarDate(_effectiveNow);
    final target = DateTime(day.year, day.month, day.day + delta * 7);
    _selectDay(target.isAfter(today) ? today : target);
  }

  /// Focus outlives the button that opens it, because the summary changes once
  /// the timer runs. The screen therefore owns the route and its callback.
  void _startFocus() {
    HapticFeedback.lightImpact();
    widget.workspace.startTimer();
    unawaited(
      showFocusSession(
        context,
        workspace: widget.workspace,
        editTitle: true,
        onLog: () {
          if (mounted) showLiveTimerLogReview(context, widget.workspace);
        },
      ),
    );
  }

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

  @override
  Widget build(BuildContext context) {
    final today = calendarDate(_effectiveNow);
    _forgetSelectionWhenWeekRollsOver();
    final target = _activeDisplayDay;
    final dayEntries = _displayDayEntries;
    final canLogForDay = !_isDisplayingFuture;
    final theme = Theme.of(context);
    final size = MediaQuery.sizeOf(context);
    final compact = size.width < 600;
    final shortViewport = size.height < 740 && size.width < 900;
    final needsEarlyActions =
        shortViewport && MediaQuery.textScalerOf(context).scale(13) >= 20;
    final hasSharedPlayer = compact && widget.usesSharedTimerPlayer;
    final showLeadActions =
        compact && _isDisplayingToday && dayEntries.isEmpty && !_hasActiveTimer;
    final leadWithActiveActions =
        compact && !hasSharedPlayer && _hasActiveTimer && needsEarlyActions;
    final focusTimer = _LiveFocusTimer(
      key: const ValueKey('home-focus-timer'),
      workspace: widget.workspace,
      compact: compact,
      sharedPlayer: hasSharedPlayer,
      onStartFocus: _startFocus,
    );
    // A button sits beside the day's total. The full timer needs its own card.
    final timerFitsSummary = compact && (hasSharedPlayer || !_hasActiveTimer);
    final timerLeads =
        leadWithActiveActions || (showLeadActions && needsEarlyActions);
    final overview = <Widget>[
      if (leadWithActiveActions) ...[
        focusTimer,
        const SizedBox(height: Space.s4),
      ],
      if (showLeadActions && needsEarlyActions) ...[
        Wrap(
          spacing: Space.s2,
          runSpacing: Space.s1,
          children: [
            FilledButton.icon(
              key: const ValueKey('editorial-first-log'),
              style: _compactPrimaryButton(theme.grove),
              onPressed: () => _logWork(_activeDisplayDay),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Log entry'),
            ),
            focusTimer,
          ],
        ),
        const SizedBox(height: Space.s3),
      ],
      _Header(
        day: target,
        today: today,
        onToday: _isCurrentWeek ? null : () => _selectDay(null),
        onPreviousWeek: () => _showWeek(-1),
        onNextWeek: _isCurrentWeek ? null : () => _showWeek(1),
      ),
      const SizedBox(height: Space.s4),
      GestureDetector(
        // The arrows above do the same for anyone who cannot swipe.
        excludeFromSemantics: true,
        onHorizontalDragEnd: (details) {
          final velocity = details.primaryVelocity ?? 0;
          if (velocity.abs() > 200) _showWeek(velocity > 0 ? -1 : 1);
        },
        child: AnimatedSwitcher(
          duration: Motion.duration(context),
          child: WeekStrip(
            key: ValueKey(_weekStart),
            weekStart: _weekStart,
            selectedDay: target,
            today: today,
            entries: widget.entries,
            onSelectDay: _selectDay,
          ),
        ),
      ),
      const SizedBox(height: Space.s3),
      _SummaryCard(
        dayMinutes: dayEntries.fold(0, (sum, entry) => sum + entry.minutes),
        weekMinutes: _weekMinutes,
        pastWeekStart: _isCurrentWeek ? null : _weekStart,
        goalHours: widget.weeklyGoalHours,
        onOpenInsights: widget.onOpenInsights,
        action: timerFitsSummary && !timerLeads ? focusTimer : null,
      ),
      if (!timerFitsSummary && !timerLeads) ...[
        const SizedBox(height: Space.s3),
        focusTimer,
      ],
      const SizedBox(height: Space.s6),
    ];
    final dayLog = <Widget>[
      SectionHeader(
        title: 'Work log',
        trailing: dayEntries.isEmpty
            ? null
            : Text(
                '${dayEntries.length} '
                '${dayEntries.length == 1 ? 'entry' : 'entries'}',
                style: theme.textTheme.bodyMedium,
              ),
      ),
      const SizedBox(height: Space.s3),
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
        child: dayEntries.isEmpty
            ? _emptyDay(
                target: target,
                today: today,
                compact: compact,
                showLogAction:
                    canLogForDay && !(showLeadActions && needsEarlyActions),
              )
            : Column(
                key: ValueKey('home-entries-${target.toIso8601String()}'),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (index, entry) in dayEntries.indexed)
                    AppearIn(
                      delay: Duration(milliseconds: math.min(index, 5) * 30),
                      key: ValueKey('home-entry-${entry.id}'),
                      child: WorkEntryTile(
                        entry: entry,
                        isFirst: index == 0,
                        isLast: index == dayEntries.length - 1,
                        onTap: () => showEntryDetailSheet(
                          context,
                          dayLabelNow: today,
                          entry: entry,
                          onEdit: () => _editEntry(context, entry),
                          onDuplicate: () => _duplicateEntry(context, entry),
                          onDelete: () => _confirmDeleteEntry(context, entry),
                        ),
                        onEdit: () => _editEntry(context, entry),
                        onDelete: () => _confirmDeleteEntry(context, entry),
                      ),
                    ),
                ],
              ),
      ),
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
                                children: overview,
                              ),
                            ),
                            const SizedBox(width: 28),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: dayLog,
                              ),
                            ),
                          ],
                        ),
                      ],
                    )
                  : ListView(
                      padding: padding,
                      children: [...overview, ...dayLog],
                    ),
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

  Widget _emptyDay({
    required DateTime target,
    required DateTime today,
    required bool compact,
    required bool showLogAction,
  }) {
    return _EmptyEntries(
      key: ValueKey('home-empty-${target.toIso8601String()}'),
      label: target == today
          ? 'Start with the work you finished today.'
          : 'No work recorded for ${shortDayLabel(target, now: today)}.',
      onLog: showLogAction ? () => _logWork(target) : null,
      // The phone summary already has the timer button.
      onStartTimer: compact
          ? null
          : () {
              HapticFeedback.lightImpact();
              widget.workspace.startTimer();
            },
    );
  }

  Future<void> _duplicateEntry(BuildContext context, WorkEntry entry) async {
    final duplicated = await showWorkEntryEditorSheet(
      context: context,
      builder: (_) => WorkEntryEditor(
        projects: widget.projects,
        entry: entry,
        initialDate: calendarDate(_effectiveNow),
        isDuplicate: true,
        now: widget.now,
      ),
    );
    if (context.mounted && duplicated != null) widget.onAddEntry(duplicated);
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

  Future<void> _logWork(DateTime date) async {
    if (calendarDate(date).isAfter(calendarDate(_effectiveNow))) return;
    await showLogWorkSheet(
      context,
      entries: widget.entries,
      projects: widget.projects,
      date: date,
      now: widget.now,
      onAdd: widget.onAddEntry,
    );
  }

  Future<void> _editEntry(BuildContext context, WorkEntry entry) async {
    final updated = await showWorkEntryEditorSheet(
      context: context,
      builder: (_) => WorkEntryEditor(
        projects: widget.projects,
        entry: entry,
        now: widget.now,
      ),
    );
    if (context.mounted && updated != null) widget.onEditEntry(updated);
  }
}

/// The date below the title says which week the weekday is in.
String _dayTitle(DateTime day, DateTime today) {
  final relative = shortDayLabel(day, now: today);
  final isRelative = relative == 'Today' || relative == 'Yesterday';
  return isRelative ? relative : weekdayName(day.weekday);
}

class _LiveFocusTimer extends StatefulWidget {
  const _LiveFocusTimer({
    required this.workspace,
    this.compact = false,
    this.sharedPlayer = false,
    required this.onStartFocus,
    super.key,
  });

  final WorkspaceController workspace;
  final bool compact;
  final bool sharedPlayer;
  final VoidCallback onStartFocus;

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
          style: _softButton(g),
          onPressed: widget.onStartFocus,
          icon: const Icon(Icons.play_arrow_rounded),
          label: const Text('Start focus'),
        ),
      );
    }

    // The player above the dock already opens Focus and pauses the timer.
    if (widget.sharedPlayer) {
      return FilledButton.icon(
        key: const ValueKey('home-log-live-session'),
        style: _softButton(g),
        onPressed: _workspace.isReviewingTimerLog ? null : _logSession,
        icon: const Icon(Icons.check_rounded),
        label: const Text('Log session'),
      );
    }

    final title = _workspace.timerTitle.trim();
    return GroveCard(
      key: const ValueKey('editorial-active-timer'),
      padding: EdgeInsets.all(largeText ? Space.s3 : Space.s4),
      child: SizedBox(
        width: double.infinity,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (isRunning) ...[
                  Icon(Icons.circle, size: 9, color: g.live),
                  const SizedBox(width: Space.s2),
                ],
                Expanded(
                  child: Text(
                    isRunning ? 'FOCUS · RUNNING' : 'FOCUS · PAUSED',
                    style: AppText.eyebrow.copyWith(color: g.inkMuted),
                  ),
                ),
              ],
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
        color: theme.grove.surfaceRaised,
        borderRadius: BorderRadius.circular(Radii.lg),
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

ButtonStyle _softButton(GroveTokens g) => FilledButton.styleFrom(
  backgroundColor: g.brandSoft,
  foregroundColor: g.onBrandSoft,
);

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

/// Names the chosen day, so the page always says what it is showing.
class _Header extends StatelessWidget {
  const _Header({
    required this.day,
    required this.today,
    required this.onToday,
    required this.onPreviousWeek,
    required this.onNextWeek,
  });

  final DateTime day, today;

  /// Null while the current week is on show.
  final VoidCallback? onToday, onNextWeek;
  final VoidCallback onPreviousWeek;

  @override
  Widget build(BuildContext context) {
    final g = Theme.of(context).grove;
    final year = day.year == today.year ? '' : ', ${day.year}';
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
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    _dayTitle(day, today),
                    style: AppText.ledgerHeading.copyWith(color: g.ink),
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${weekdayName(day.weekday)}, '
                '${monthName(day.month)} ${day.day}$year',
                style: AppText.body.copyWith(color: g.inkMuted),
              ),
            ],
          ),
        ),
        if (onToday != null)
          IconButton(
            style: buttonStyle,
            tooltip: 'Back to today',
            onPressed: onToday,
            icon: const Icon(Icons.today_rounded, size: 22),
          ),
        IconButton(
          style: buttonStyle,
          tooltip: 'Previous week',
          onPressed: onPreviousWeek,
          icon: const Icon(Icons.chevron_left_rounded),
        ),
        IconButton(
          style: buttonStyle,
          tooltip: 'Next week',
          onPressed: onNextWeek,
          icon: const Icon(Icons.chevron_right_rounded),
        ),
      ],
    );
  }
}

/// The day's total with the timer beside it, then the week behind it.
class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.dayMinutes,
    required this.weekMinutes,
    required this.pastWeekStart,
    required this.goalHours,
    required this.onOpenInsights,
    required this.action,
  });

  final int dayMinutes, weekMinutes, goalHours;

  /// Set when the week on show is over.
  final DateTime? pastWeekStart;
  final VoidCallback? onOpenInsights;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final largeText = MediaQuery.textScalerOf(context).scale(13) >= 16;
    final caption = Theme.of(context).textTheme.bodyMedium;
    final week = InkWell(
      onTap: onOpenInsights,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          Space.s4,
          Space.s3,
          Space.s4,
          Space.s4,
        ),
        child: _week(context),
      ),
    );
    return GroveCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(Space.s4),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: Space.s3,
              runSpacing: Space.s3,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Time logged', style: caption),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: LedgerDuration(
                        key: const ValueKey('editorial-daily-time'),
                        minutes: dayMinutes,
                        fontSize: largeText ? 32 : 40,
                      ),
                    ),
                  ],
                ),
                ?action,
              ],
            ),
          ),
          const Divider(height: 1, indent: Space.s4, endIndent: Space.s4),
          if (onOpenInsights == null)
            week
          else
            Semantics(button: true, label: 'Open weekly insights', child: week),
        ],
      ),
    );
  }

  Widget _week(BuildContext context) {
    final g = Theme.of(context).grove;
    final muted = AppText.caption.copyWith(color: g.inkMuted);
    final strong = AppText.label.copyWith(
      color: g.ink,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final pastWeek = pastWeekStart;
    final hasGoal = goalHours > 0;
    final remainingMinutes = goalHours * 60 - weekMinutes;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: Space.s2,
                children: [
                  Text(
                    pastWeek == null
                        ? 'This week'
                        : 'Week of ${shortMonth(pastWeek.month)} '
                              '${pastWeek.day}',
                    style: muted,
                  ),
                  Text.rich(
                    key: const ValueKey('today-week-total'),
                    TextSpan(
                      text: formatDuration(Duration(minutes: weekMinutes)),
                      style: strong,
                      children: [
                        if (hasGoal)
                          TextSpan(text: ' of ${goalHours}h', style: muted),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (onOpenInsights != null) ...[
              const SizedBox(width: Space.s1),
              Icon(Icons.chevron_right_rounded, size: 18, color: g.inkMuted),
            ],
          ],
        ),
        if (hasGoal) ...[
          const SizedBox(height: Space.s2),
          LedgerProgress(value: weekMinutes / (goalHours * 60)),
          const SizedBox(height: Space.s2),
          Text(
            remainingMinutes > 0
                ? '${formatDuration(Duration(minutes: remainingMinutes))} '
                      '${pastWeek == null ? 'to go' : 'under goal'}'
                : 'Goal reached',
            style: muted,
          ),
        ],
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
  final VoidCallback? onStartTimer;

  @override
  Widget build(BuildContext context) {
    return GroveCard(
      padding: EdgeInsets.zero,
      child: SizedBox(
        width: double.infinity,
        child: EmptyState(
          icon: Icons.edit_note_rounded,
          title: 'Nothing logged yet',
          body: label,
          secondaryAction: onStartTimer == null
              ? null
              : FilledButton.tonalIcon(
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
                  key: const ValueKey('editorial-first-log'),
                  onPressed: onLog,
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Log entry'),
                ),
        ),
      ),
    );
  }
}
