import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/work_entry.dart';
import '../theme/app_theme.dart';
import '../widgets/animated_count.dart';
import '../widgets/appear_in.dart';
import '../widgets/radial_goal_gauge.dart';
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
  final DateTime? now;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  DateTime? _selectedDay;

  DateTime get _effectiveNow => widget.now ?? DateTime.now();

  List<WorkEntry> get _sortedEntries {
    final sorted = [...widget.entries];
    sorted.sort((a, b) => b.date.compareTo(a.date));
    return sorted;
  }

  DateTime get _weekStart =>
      weekStartFor(_effectiveNow, monday: widget.weekStartsMonday);

  DateTime get _weekEnd => DateTime(
        _weekStart.year,
        _weekStart.month,
        _weekStart.day + 7,
      );

  List<WorkEntry> get _thisWeekEntries => widget.entries
      .where(
        (entry) =>
            !calendarDate(entry.date).isBefore(_weekStart) &&
            calendarDate(entry.date).isBefore(_weekEnd) &&
            !calendarDate(entry.date).isAfter(calendarDate(_effectiveNow)),
      )
      .toList();

  int get _thisWeekMinutes => _thisWeekEntries.fold(
        0,
        (sum, entry) => sum + entry.minutes,
      );

  DateTime get _activeDisplayDay => _selectedDay ?? calendarDate(_effectiveNow);

  bool get _isDisplayingToday =>
      calendarDate(_activeDisplayDay) == calendarDate(_effectiveNow);

  List<WorkEntry> get _displayDayEntries {
    return widget.entries
        .where(
          (entry) => calendarDate(entry.date) == calendarDate(_activeDisplayDay),
        )
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));
  }

  int get _activeDisplayDayMinutes {
    return _displayDayEntries.fold(0, (total, entry) => total + entry.minutes);
  }

  List<_SmartPreset> get _smartPresets {
    final presets = <_SmartPreset>[];
    final counts = <String, int>{};
    final entryMap = <String, WorkEntry>{};

    for (final entry in widget.entries) {
      final key = '${entry.title}|${entry.project}|${entry.category}|${entry.duration.inMinutes}';
      counts[key] = (counts[key] ?? 0) + 1;
      entryMap[key] = entry;
    }

    final sortedKeys = counts.keys.toList()
      ..sort((a, b) => counts[b]!.compareTo(counts[a]!));

    for (final key in sortedKeys.take(3)) {
      final entry = entryMap[key]!;
      presets.add(
        _SmartPreset(
          title: entry.title,
          project: entry.project,
          category: entry.category,
          duration: entry.duration,
        ),
      );
    }

    if (presets.isEmpty) {
      final defaultProject = widget.projects.isEmpty
          ? 'Work Tracker'
          : widget.projects.first;
      presets.addAll([
        _SmartPreset(
          title: 'Daily standup',
          project: defaultProject,
          category: 'Meetings',
          duration: const Duration(minutes: 15),
        ),
        _SmartPreset(
          title: 'Code review',
          project: defaultProject,
          category: 'Build',
          duration: const Duration(minutes: 30),
        ),
        _SmartPreset(
          title: 'Deep work sprint',
          project: defaultProject,
          category: 'Build',
          duration: const Duration(hours: 1, minutes: 30),
        ),
      ]);
    }

    return presets;
  }

  void _logPreset(_SmartPreset preset) {
    HapticFeedback.selectionClick();
    final newEntry = WorkEntry(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      title: preset.title,
      project: preset.project,
      duration: preset.duration,
      date: _activeDisplayDay,
      category: preset.category,
    );
    widget.onAddEntry(newEntry);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Logged "${preset.title}"'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () => widget.onDeleteEntry(newEntry),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final recentEntries = _sortedEntries.take(4).toList();
    final displayEntries = _isDisplayingToday ? recentEntries : _displayDayEntries;
    final today = calendarDate(_effectiveNow);

    final body = SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 780),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 96),
            children: [
              _Header(date: _effectiveNow),
              const SizedBox(height: 16),
              _WeekDayStrip(
                weekStart: _weekStart,
                selectedDay: _activeDisplayDay,
                today: today,
                entries: widget.entries,
                onSelectDay: (day) {
                  HapticFeedback.selectionClick();
                  setState(() => _selectedDay = day);
                },
              ),
              if (widget.weeklyGoalHours > 0) ...[
                const SizedBox(height: 16),
                RadialGoalGauge(
                  goalHours: widget.weeklyGoalHours,
                  loggedMinutes: _thisWeekMinutes,
                  onTap: widget.onOpenInsights,
                ),
              ],
              const SizedBox(height: 20),
              _LiveFocusTimer(
                workspace: widget.workspace,
                onOpenEditor: (initialEntry) => _showEntrySheet(
                  context,
                  initialEntry: initialEntry,
                  isDuplicate: true,
                ),
              ),
              const SizedBox(height: 20),
              _SmartPresetsSection(
                presets: _smartPresets,
                onTapPreset: _logPreset,
              ),
              const SizedBox(height: 26),
              _SectionHeader(
                title: _isDisplayingToday
                    ? 'Recent work'
                    : '${shortDayLabel(_activeDisplayDay)} work',
                actionLabel: 'See timeline',
                trailingSubtitle: _isDisplayingToday
                    ? null
                    : AnimatedCount(
                        value: _activeDisplayDayMinutes,
                        format: (value) => formatDuration(
                          Duration(minutes: value.round()),
                        ),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).appForest,
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
                      ),
                onPressed: widget.onOpenTimeline,
              ),
              const SizedBox(height: 12),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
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
                    ? _EmptyEntries(
                        key: ValueKey(
                          'home-empty-${_activeDisplayDay.toIso8601String()}',
                        ),
                        label: _isDisplayingToday
                            ? 'Start with the work you finished today.'
                            : 'No work recorded for ${shortDayLabel(_activeDisplayDay)}.',
                        onLog: () => _showEntrySheet(
                          context,
                          targetDate: _activeDisplayDay,
                        ),
                      )
                    : Column(
                        key: ValueKey(
                          'home-entries-${_activeDisplayDay.toIso8601String()}',
                        ),
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final entry in displayEntries)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: AppearIn(
                                key: ValueKey('home-entry-${entry.id}'),
                                child: WorkEntryTile(
                                  entry: entry,
                                  showDate: !_isDisplayingToday,
                                  onTap: () => showEntryDetailSheet(
                                    context,
                                    entry: entry,
                                    onEdit: () => _showEntrySheet(
                                      context,
                                      initialEntry: entry,
                                    ),
                                    onDuplicate: () =>
                                        _duplicateEntry(context, entry),
                                    onDelete: () =>
                                        _confirmDeleteEntry(context, entry),
                                  ),
                                  onEdit: () => _showEntrySheet(
                                    context,
                                    initialEntry: entry,
                                  ),
                                  onDuplicate: () =>
                                      _duplicateEntry(context, entry),
                                  onDelete: () =>
                                      _confirmDeleteEntry(context, entry),
                                ),
                              ),
                            ),
                        ],
                      ),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => _showEntrySheet(
                  context,
                  targetDate: _activeDisplayDay,
                ),
                icon: const Icon(Icons.add_rounded),
                label: Text(
                  _isDisplayingToday
                      ? 'Log another entry'
                      : 'Log entry for ${shortDayLabel(_activeDisplayDay)}',
                ),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(50),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: body,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showEntrySheet(
          context,
          targetDate: _activeDisplayDay,
        ),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Log work'),
        backgroundColor: Theme.of(context).appAccentFill,
        foregroundColor: Theme.of(context).appOnAccentFill,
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
              backgroundColor: AppColors.danger,
              foregroundColor: Colors.white,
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
    final isNew = initialEntry == null || isDuplicate;
    final suggestedProject = isNew && _sortedEntries.isNotEmpty
        ? _sortedEntries.first.project
        : null;
    final suggestedCategory = isNew && _sortedEntries.isNotEmpty
        ? _sortedEntries.first.category
        : null;

    final result = await showModalBottomSheet<WorkEntry>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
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

class _SmartPreset {
  const _SmartPreset({
    required this.title,
    required this.project,
    required this.category,
    required this.duration,
  });

  final String title;
  final String project;
  final String category;
  final Duration duration;
}

class _SmartPresetsSection extends StatelessWidget {
  const _SmartPresetsSection({
    required this.presets,
    required this.onTapPreset,
  });

  final List<_SmartPreset> presets;
  final ValueChanged<_SmartPreset> onTapPreset;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              Icons.flash_on_rounded,
              size: 15,
              color: AppColors.yellow,
            ),
            const SizedBox(width: 5),
            Text(
              'QUICK PRESETS',
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.appMutedInk,
                fontSize: 11,
                letterSpacing: 1.1,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: presets.map((preset) {
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ActionChip(
                  avatar: Icon(
                    categoryIcon(preset.category),
                    size: 15,
                    color: categoryColor(
                      preset.category,
                      dark: theme.brightness == Brightness.dark,
                    ),
                  ),
                  label: Text(
                    '+ ${preset.title} (${formatDuration(preset.duration)})',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  onPressed: () => onTapPreset(preset),
                  side: BorderSide(color: theme.appLine),
                  backgroundColor: theme.appSurface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              );
            }).toList(),
          ),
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
    final days = List.generate(
      7,
      (i) => DateTime(weekStart.year, weekStart.month, weekStart.day + i),
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: theme.appSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: theme.appLine),
      ),
      child: Row(
        children: days.map((day) {
          final isSelected = calendarDate(day) == calendarDate(selectedDay);
          final isToday = calendarDate(day) == calendarDate(today);
          final isFuture = calendarDate(day).isAfter(calendarDate(today));

          final dayMinutes = entries
              .where((e) => calendarDate(e.date) == calendarDate(day))
              .fold(0, (sum, e) => sum + e.minutes);

          return Expanded(
            child: InkWell(
              onTap: () => onSelectDay(day),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: isSelected
                      ? theme.appAccentFill
                      : (isToday
                          ? theme.appForestLight.withValues(alpha: 0.5)
                          : Colors.transparent),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      shortWeekday(day.weekday),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: isSelected
                            ? theme.appOnAccentFill
                            : (isFuture
                                ? theme.appMutedInk.withValues(alpha: 0.5)
                                : theme.appMutedInk),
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
                            ? theme.appOnAccentFill
                            : (isFuture
                                ? theme.appInk.withValues(alpha: 0.4)
                                : theme.appInk),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      width: 5,
                      height: 5,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: dayMinutes > 0
                            ? (isSelected
                                ? (theme.brightness == Brightness.dark
                                    ? AppColors.darkPaper
                                    : AppColors.coral)
                                : theme.appForest)
                            : Colors.transparent,
                      ),
                    ),
                  ],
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
  const _LiveFocusTimer({required this.workspace, required this.onOpenEditor});

  final WorkspaceController workspace;

  /// Opens the entry editor for the finished session and resolves to true
  /// when the entry was saved.
  final Future<bool> Function(WorkEntry entry) onOpenEditor;

  @override
  State<_LiveFocusTimer> createState() => _LiveFocusTimerState();
}

class _LiveFocusTimerState extends State<_LiveFocusTimer> {
  bool _isExpanded = false;
  late TextEditingController _titleController;
  late TextEditingController _projectController;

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
    if (_projectController.text.trim().isEmpty &&
        _workspace.projects.isNotEmpty) {
      _projectController.text = _workspace.projects.first;
    }
  }

  @override
  void dispose() {
    _workspace.removeListener(_onWorkspaceChanged);
    _titleController.dispose();
    _projectController.dispose();
    super.dispose();
  }

  void _onWorkspaceChanged() {
    if (mounted) setState(() {});
  }

  void _start() {
    HapticFeedback.lightImpact();
    _workspace.startTimer();
    setState(() => _isExpanded = true);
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

  Future<void> _logSession() async {
    HapticFeedback.selectionClick();
    final elapsedSeconds = _workspace.timerElapsed.inSeconds;
    final minutes = math.max(1, (elapsedSeconds / 60).round());
    final title = _workspace.timerTitle.trim().isEmpty
        ? 'Focus session'
        : _workspace.timerTitle.trim();

    final entry = WorkEntry(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      title: title,
      project: _workspace.timerProject,
      duration: Duration(minutes: minutes),
      date: calendarDate(DateTime.now()),
      category: _workspace.timerCategory,
    );

    final saved = await widget.onOpenEditor(entry);
    if (!saved || !mounted) return;
    _workspace.resetTimer();
    _titleController.clear();
  }

  String _formatTimerDigits(Duration duration) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (hours > 0) {
      return '$hours:$minutes:$seconds';
    }
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isRunning = _workspace.isTimerRunning;
    final elapsed = _workspace.timerElapsed;
    final hasElapsed = elapsed > Duration.zero;
    final category = workCategories.contains(_workspace.timerCategory)
        ? _workspace.timerCategory
        : workCategories.first;

    return Container(
      decoration: BoxDecoration(
        color: theme.appSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isRunning ? theme.appForest : theme.appLine,
          width: isRunning ? 1.5 : 1.0,
        ),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: () => setState(() => _isExpanded = !_isExpanded),
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: isRunning
                          ? (theme.brightness == Brightness.dark
                                ? AppColors.darkCoral.withValues(alpha: 0.25)
                                : AppColors.coral.withValues(alpha: 0.25))
                          : theme.appForestLight,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isRunning ? Icons.timer_rounded : Icons.timer_outlined,
                      size: 20,
                      color: isRunning
                          ? (theme.brightness == Brightness.dark
                                ? AppColors.darkCoral
                                : AppColors.coral)
                          : theme.appForest,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Column(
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
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  Text(
                    _formatTimerDigits(elapsed),
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: isRunning ? theme.appForest : theme.appInk,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(
                    _isExpanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    color: theme.appMutedInk,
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
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: category,
                          isDense: true,
                          decoration: const InputDecoration(
                            labelText: 'Category',
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                          ),
                          items: workCategories
                              .map(
                                (c) => DropdownMenuItem(
                                  value: c,
                                  child: Text(
                                    c,
                                    style: const TextStyle(fontSize: 13),
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (value) {
                            if (value != null) {
                              _workspace.updateTimerDetails(category: value);
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          controller: _projectController,
                          onChanged: (value) =>
                              _workspace.updateTimerDetails(project: value),
                          decoration: InputDecoration(
                            labelText: 'Project',
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            suffixIcon: _workspace.projects.isEmpty
                                ? null
                                : PopupMenuButton<String>(
                                    icon: const Icon(
                                      Icons.expand_more_rounded,
                                      size: 18,
                                    ),
                                    onSelected: (p) =>
                                        _projectController.text = p,
                                    itemBuilder: (context) => _workspace
                                        .projects
                                        .map(
                                          (p) => PopupMenuItem(
                                            value: p,
                                            child: Text(p),
                                          ),
                                        )
                                        .toList(),
                                  ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      if (!isRunning)
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: _start,
                            icon: const Icon(Icons.play_arrow_rounded),
                            label: Text(hasElapsed ? 'Resume' : 'Start Timer'),
                          ),
                        )
                      else
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _pause,
                            icon: const Icon(Icons.pause_rounded),
                            label: const Text('Pause'),
                          ),
                        ),
                      if (hasElapsed) ...[
                        const SizedBox(width: 8),
                        IconButton.outlined(
                          onPressed: _reset,
                          tooltip: 'Reset timer',
                          icon: const Icon(Icons.refresh_rounded),
                        ),
                        const SizedBox(width: 8),
                        FilledButton.icon(
                          onPressed: _logSession,
                          style: FilledButton.styleFrom(
                            backgroundColor: theme.brightness == Brightness.dark
                                ? AppColors.darkCoral
                                : AppColors.coral,
                            foregroundColor: theme.brightness == Brightness.dark
                                ? AppColors.darkPaper
                                : AppColors.ink,
                          ),
                          icon: const Icon(Icons.check_rounded),
                          label: const Text('Log'),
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

class _Header extends StatelessWidget {
  const _Header({required this.date});

  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'WORK TRACKER',
          style: theme.textTheme.labelLarge?.copyWith(
            letterSpacing: 1.4,
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 2),
        Text(_formatDate(date), style: theme.textTheme.bodyMedium),
      ],
    );
  }

  String _formatDate(DateTime value) {
    const weekdays = <String>[
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];
    const months = <String>[
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return '${weekdays[value.weekday - 1]}, ${months[value.month - 1]} ${value.day}';
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.actionLabel,
    this.trailingSubtitle,
    required this.onPressed,
  });

  final String title;
  final String actionLabel;
  final Widget? trailingSubtitle;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleLarge),
            ?trailingSubtitle,
          ],
        ),
        const Spacer(),
        TextButton(
          onPressed: onPressed,
          style: TextButton.styleFrom(
            foregroundColor: Theme.of(context).appForest,
            padding: EdgeInsets.zero,
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: Row(
            children: [
              Text(actionLabel),
              const SizedBox(width: 3),
              const Icon(Icons.arrow_forward_rounded, size: 16),
            ],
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
    super.key,
  });

  final String label;
  final VoidCallback onLog;

  @override
  Widget build(BuildContext context) {
    final surface = Theme.of(context).colorScheme.surface;
    final borderColor = Theme.of(context).colorScheme.outline;

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        children: [
          Icon(
            Icons.edit_note_rounded,
            size: 32,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(height: 8),
          Text(
            'Nothing logged yet',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(
            label,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: onLog,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Log entry'),
          ),
        ],
      ),
    );
  }
}
