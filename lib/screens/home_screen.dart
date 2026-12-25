import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/work_entry.dart';
import '../theme/app_theme.dart';
import '../theme/timer_display.dart';
import '../widgets/ui/ledger_duration.dart';
import '../widgets/ui/week_blocks.dart';
import '../widgets/animated_count.dart';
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
    required this.onDeleteEntry,
    this.onOpenInsights,
    this.onOpenSettings,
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

  /// Phones reach Settings from Today; the tablet rail has its own item.
  final VoidCallback? onOpenSettings;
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

  /// The chart shows only the current week. When the week rolls over, a day
  /// chosen in the old one can no longer be seen or changed there.
  void _forgetSelectionOutsideWeek() {
    final selected = _selectedDay;
    if (selected == null) return;
    final isInWeek =
        !selected.isBefore(_weekStart) && selected.isBefore(_weekEnd);
    if (!isInWeek) _selectedDay = null;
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
    _forgetSelectionOutsideWeek();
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
    final presets = canLogForDay
        ? _smartPresets(today)
        : const <_SmartPreset>[];

    final focusTimer = _LiveFocusTimer(
      key: const ValueKey('home-focus-timer'),
      workspace: widget.workspace,
      compact: compact,
      showStartFocus: dayEntries.isNotEmpty,
      sharedPlayer: hasSharedPlayer,
    );
    final overview = <Widget>[
      if (leadWithActiveActions) ...[
        _Inset(child: focusTimer),
        const SizedBox(height: Space.s4),
      ],
      if (showLeadActions && needsEarlyActions) ...[
        _Inset(
          child: Wrap(
            spacing: Space.s2,
            runSpacing: Space.s1,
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
        ),
        const SizedBox(height: Space.s3),
      ],
      _Inset(
        child: _Header(today: today, onOpenSettings: widget.onOpenSettings),
      ),
      const SizedBox(height: Space.s3),
      _WeekCard(
        weekMinutes: _thisWeekMinutes,
        goalHours: widget.weeklyGoalHours,
        onOpenInsights: widget.onOpenInsights,
        chart: ListenableBuilder(
          listenable: widget.workspace,
          builder: (context, _) => WeekBlocks(
            weekStart: _weekStart,
            selectedDay: target,
            today: today,
            entries: widget.entries,
            liveElapsed: widget.workspace.isTimerRunning
                ? widget.workspace.timerElapsed
                : null,
            chartHeight: shortViewport ? 96 : 134,
            onSelectDay: (day) {
              HapticFeedback.selectionClick();
              setState(() => _selectedDay = day == today ? null : day);
            },
          ),
        ),
      ),
      if (showLeadActions && !needsEarlyActions) ...[
        const SizedBox(height: Space.s3),
        FilledButton.icon(
          key: const ValueKey('editorial-first-log'),
          onPressed: () =>
              _showEntrySheet(context, targetDate: _activeDisplayDay),
          icon: const Icon(Icons.add_rounded),
          label: const Text('Log entry'),
        ),
      ],
      if (!leadWithActiveActions &&
          !(showLeadActions && needsEarlyActions)) ...[
        const SizedBox(height: Space.s2),
        focusTimer,
      ],
      const SizedBox(height: Space.s5),
    ];
    final dayLog = <Widget>[
      _DayHeading(
        title: _dayTitle(target, today),
        minutes: dayEntries.fold(0, (sum, entry) => sum + entry.minutes),
      ),
      const SizedBox(height: Space.s1),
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
                showLogAction: canLogForDay && !showLeadActions,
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
                        showDate: false,
                        showBlock: true,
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
                ],
              ),
      ),
      if (presets.isNotEmpty) ...[
        const SizedBox(height: Space.s5),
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
            Space.gutter(context) - _Inset.width,
            12,
            Space.gutter(context) - _Inset.width,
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
                              child: _Inset(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: dayLog,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    )
                  : ListView(
                      padding: padding,
                      children: [
                        ...overview,
                        for (final child in dayLog) _Inset(child: child),
                      ],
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
    final key = ValueKey('home-empty-${target.toIso8601String()}');
    void logEntry() => _showEntrySheet(context, targetDate: target);
    if (!compact) {
      return _EmptyEntries(
        key: key,
        label: target == today
            ? 'Start with the work you finished today.'
            : 'No work recorded for ${shortDayLabel(target, now: today)}.',
        onLog: showLogAction ? logEntry : null,
        onStartTimer: () {
          HapticFeedback.lightImpact();
          widget.workspace.startTimer();
        },
      );
    }
    return Padding(
      key: key,
      padding: const EdgeInsets.only(top: Space.s1),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            target == today
                ? 'No work logged yet.'
                : 'No work recorded for ${shortDayLabel(target, now: today)}.',
            style: AppText.body.copyWith(
              color: Theme.of(context).grove.inkMuted,
            ),
          ),
          if (showLogAction)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                style: TextButton.styleFrom(padding: EdgeInsets.zero),
                onPressed: logEntry,
                child: const Text('Log entry'),
              ),
            ),
        ],
      ),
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

/// Every selectable day is in the current week, so its weekday is unambiguous.
String _dayTitle(DateTime day, DateTime today) {
  final relative = shortDayLabel(day, now: today);
  final isRelative = relative == 'Today' || relative == 'Yesterday';
  return isRelative ? relative : weekdayName(day.weekday);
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
        for (final preset in presets) _presetRow(context, preset),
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
          style: _softButton(g),
          onPressed: _start,
          icon: const Icon(Icons.play_arrow_rounded),
          label: Text(widget.showStartFocus ? 'Start focus' : 'Start timer'),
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

/// Text lines up with the content inside [_WeekCard] and the wide buttons,
/// which reach a little further into the page margin.
class _Inset extends StatelessWidget {
  const _Inset({required this.child});

  static const width = 8.0;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: width),
    child: child,
  );
}

class _Header extends StatelessWidget {
  const _Header({required this.today, required this.onOpenSettings});

  final DateTime today;
  final VoidCallback? onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final g = Theme.of(context).grove;
    return Row(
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
                    weekdayName(today.weekday),
                    style: AppText.ledgerHeading.copyWith(color: g.ink),
                  ),
                ),
              ),
              Text(
                '${monthName(today.month)} ${today.day}',
                style: AppText.body.copyWith(color: g.inkMuted),
              ),
            ],
          ),
        ),
        if (onOpenSettings != null)
          IconButton(
            tooltip: 'Settings',
            onPressed: onOpenSettings,
            style: IconButton.styleFrom(
              minimumSize: const Size.square(48),
              backgroundColor: g.surfaceRaised,
              foregroundColor: g.ink,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(Radii.md),
              ),
            ),
            icon: const Icon(Icons.tune_rounded, size: 22),
          ),
      ],
    );
  }
}

class _WeekCard extends StatelessWidget {
  const _WeekCard({
    required this.weekMinutes,
    required this.goalHours,
    required this.onOpenInsights,
    required this.chart,
  });

  final int weekMinutes;
  final int goalHours;
  final VoidCallback? onOpenInsights;
  final Widget chart;

  @override
  Widget build(BuildContext context) {
    final g = Theme.of(context).grove;
    final muted = AppText.body.copyWith(color: g.inkMuted);
    // Larger text puts the goal under the total, so it aligns to the start.
    final largeText = MediaQuery.textScalerOf(context).scale(13) >= 16;
    final remainingMinutes = goalHours * 60 - weekMinutes;
    final summary = InkWell(
      onTap: onOpenInsights,
      borderRadius: BorderRadius.circular(Radii.sm),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Space.s2),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: Space.s4,
          runSpacing: Space.s1,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: LedgerDuration(
                    key: const ValueKey('today-week-total'),
                    minutes: weekMinutes,
                    fontSize: largeText ? 32 : 42,
                  ),
                ),
                Text('this week', style: muted),
              ],
            ),
            if (goalHours > 0)
              Column(
                crossAxisAlignment: largeText
                    ? CrossAxisAlignment.start
                    : CrossAxisAlignment.end,
                children: [
                  Text(
                    remainingMinutes > 0
                        ? '${formatDuration(Duration(minutes: remainingMinutes))} to go'
                        : 'Goal reached',
                    style: AppText.body.copyWith(
                      color: g.ink,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text('goal ${goalHours}h', style: muted),
                ],
              ),
          ],
        ),
      ),
    );
    return Material(
      color: g.surfaceRaised,
      borderRadius: BorderRadius.circular(Radii.lg),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          Space.s2,
          Space.s4,
          Space.s2,
          Space.s2,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (onOpenInsights == null)
              summary
            else
              Semantics(
                button: true,
                label: 'Open weekly insights',
                child: summary,
              ),
            const SizedBox(height: Space.s4),
            chart,
          ],
        ),
      ),
    );
  }
}

class _DayHeading extends StatelessWidget {
  const _DayHeading({required this.title, required this.minutes});

  final String title;
  final int minutes;

  @override
  Widget build(BuildContext context) {
    final g = Theme.of(context).grove;
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: Space.s2,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            style: AppText.ledgerSection.copyWith(color: g.ink),
          ),
        ),
        AnimatedCount(
          key: const ValueKey('editorial-daily-time'),
          value: minutes,
          format: (value) => formatDuration(Duration(minutes: value.round())),
          style: AppText.title3.copyWith(
            color: g.ink,
            fontWeight: FontWeight.w700,
          ),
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
