import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/work_entry.dart';
import '../theme/app_theme.dart';
import '../widgets/radial_goal_gauge.dart';
import '../widgets/work_entry_editor.dart';
import '../widgets/work_entry_tile.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    required this.entries,
    required this.projects,
    required this.weekStartsMonday,
    required this.onAddEntry,
    required this.onEditEntry,
    required this.onOpenTimeline,
    required this.onDeleteEntry,
    this.onOpenTimelineFiltered,
    this.onOpenInsights,
    this.weeklyGoalHours = 0,
    this.now,
    super.key,
  });

  final List<WorkEntry> entries;
  final List<String> projects;
  final bool weekStartsMonday;
  final ValueChanged<WorkEntry> onAddEntry;
  final ValueChanged<WorkEntry> onEditEntry;
  final VoidCallback onOpenTimeline;
  final ValueChanged<WorkEntry> onDeleteEntry;
  final void Function({
    String? category,
    String? project,
    DateTime? from,
    DateTime? through,
  })?
  onOpenTimelineFiltered;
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

  int get _todayMinutes {
    return widget.entries
        .where(
          (entry) => calendarDate(entry.date) == calendarDate(_effectiveNow),
        )
        .fold(0, (total, entry) => total + entry.minutes);
  }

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
    final compact = MediaQuery.sizeOf(context).width < 390;
    final today = calendarDate(_effectiveNow);

    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 780),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
            children: [
              _Header(date: _effectiveNow),
              const SizedBox(height: 20),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _greeting,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Make your work visible.',
                          style: Theme.of(context).textTheme.displaySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  _QuickLogButton(
                    compact: compact,
                    onPressed: () => _showEntrySheet(
                      context,
                      targetDate: _activeDisplayDay,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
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
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _MetricCard(
                      label: 'Today',
                      value: formatDuration(Duration(minutes: _todayMinutes)),
                      icon: Icons.wb_sunny_outlined,
                      color: AppColors.yellow,
                      onTap: () {
                        if (widget.onOpenTimelineFiltered != null) {
                          widget.onOpenTimelineFiltered!(
                            from: today,
                            through: today,
                          );
                        } else {
                          widget.onOpenTimeline();
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _MetricCard(
                      label: 'Entries',
                      value: '${_thisWeekEntries.length}',
                      icon: Icons.check_circle_outline_rounded,
                      color: Theme.of(context).brightness == Brightness.dark
                          ? AppColors.darkCoral
                          : AppColors.coral,
                      onTap: widget.onOpenInsights ?? widget.onOpenTimeline,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _MetricCard(
                      label: 'Streak',
                      value: '${_activeDayCount}d',
                      icon: Icons.local_fire_department_outlined,
                      color: AppColors.lavender,
                      onTap: () => showActivityHeatmap(
                        context,
                        widget.entries,
                        now: _effectiveNow,
                      ),
                    ),
                  ),
                ],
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
                projects: widget.projects,
                onLogSession: (entry) => widget.onAddEntry(entry),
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
                    : formatDuration(Duration(minutes: _activeDisplayDayMinutes)),
                onPressed: widget.onOpenTimeline,
              ),
              const SizedBox(height: 12),
              if ((_isDisplayingToday ? recentEntries : _displayDayEntries).isEmpty)
                _EmptyEntries(
                  label: _isDisplayingToday
                      ? 'Start with the work you finished today.'
                      : 'No work recorded for ${shortDayLabel(_activeDisplayDay)}.',
                  onLog: () => _showEntrySheet(
                    context,
                    targetDate: _activeDisplayDay,
                  ),
                )
              else
                ...(_isDisplayingToday ? recentEntries : _displayDayEntries).map(
                  (entry) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: WorkEntryTile(
                      key: ValueKey('home-entry-${entry.id}'),
                      entry: entry,
                      showDate: !_isDisplayingToday,
                      onTap: () => showEntryDetailSheet(
                        context,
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
  }

  int get _activeDayCount {
    final days = <DateTime>{};
    for (final entry in widget.entries) {
      final day = calendarDate(entry.date);
      if (!day.isAfter(calendarDate(_effectiveNow))) days.add(day);
    }
    var cursor = calendarDate(_effectiveNow);
    if (!days.contains(cursor)) {
      cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
    }

    var count = 0;
    while (days.contains(cursor)) {
      count++;
      cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
    }
    return count;
  }

  String get _greeting {
    final hour = _effectiveNow.hour;
    if (hour < 12) return 'Good morning';
    if (hour < 18) return 'Good afternoon';
    return 'Good evening';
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

  Future<void> _showEntrySheet(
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
    if (!context.mounted || result == null) return;
    if (isNew) {
      widget.onAddEntry(result);
    } else {
      widget.onEditEntry(result);
    }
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
                      ? theme.appForest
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
                            ? theme.appOnForest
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
                            ? theme.appOnForest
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
  const _LiveFocusTimer({
    required this.projects,
    required this.onLogSession,
    required this.onOpenEditor,
  });

  final List<String> projects;
  final ValueChanged<WorkEntry> onLogSession;
  final ValueChanged<WorkEntry> onOpenEditor;

  @override
  State<_LiveFocusTimer> createState() => _LiveFocusTimerState();
}

class _LiveFocusTimerState extends State<_LiveFocusTimer> {
  final Stopwatch _stopwatch = Stopwatch();
  Timer? _ticker;
  bool _isExpanded = false;
  late String _category;
  late TextEditingController _titleController;
  late TextEditingController _projectController;

  @override
  void initState() {
    super.initState();
    _category = workCategories.first;
    _titleController = TextEditingController();
    _projectController = TextEditingController(
      text: widget.projects.isEmpty ? 'Work Tracker' : widget.projects.first,
    );
  }

  @override
  void didUpdateWidget(covariant _LiveFocusTimer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_projectController.text.trim().isEmpty && widget.projects.isNotEmpty) {
      _projectController.text = widget.projects.first;
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _titleController.dispose();
    _projectController.dispose();
    super.dispose();
  }

  void _start() {
    HapticFeedback.lightImpact();
    _stopwatch.start();
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
    setState(() => _isExpanded = true);
  }

  void _pause() {
    HapticFeedback.lightImpact();
    _stopwatch.stop();
    _ticker?.cancel();
    setState(() {});
  }

  void _reset() {
    HapticFeedback.lightImpact();
    _stopwatch.reset();
    _stopwatch.stop();
    _ticker?.cancel();
    setState(() {});
  }

  void _logSession() {
    HapticFeedback.selectionClick();
    final elapsedSeconds = _stopwatch.elapsed.inSeconds;
    final minutes = math.max(1, (elapsedSeconds / 60).round());
    final title = _titleController.text.trim().isEmpty
        ? 'Focus session'
        : _titleController.text.trim();
    final project = _projectController.text.trim().isEmpty
        ? (widget.projects.isEmpty ? 'Work Tracker' : widget.projects.first)
        : _projectController.text.trim();

    final entry = WorkEntry(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      title: title,
      project: project,
      duration: Duration(minutes: minutes),
      date: calendarDate(DateTime.now()),
      category: _category,
    );

    _reset();
    _titleController.clear();
    widget.onOpenEditor(entry);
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
    final isRunning = _stopwatch.isRunning;
    final hasElapsed = _stopwatch.elapsedMilliseconds > 0;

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
                    _formatTimerDigits(_stopwatch.elapsed),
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
                    decoration: const InputDecoration(
                      hintText: 'What are you working on right now?',
                      isDense: true,
                      contentPadding:
                          EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: _category,
                          isDense: true,
                          decoration: const InputDecoration(
                            labelText: 'Category',
                            contentPadding: EdgeInsets.symmetric(
                                horizontal: 12, vertical: 10),
                          ),
                          items: workCategories
                              .map(
                                (c) => DropdownMenuItem(
                                  value: c,
                                  child: Text(c, style: const TextStyle(fontSize: 13)),
                                ),
                              )
                              .toList(),
                          onChanged: (value) {
                            if (value != null) setState(() => _category = value);
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          controller: _projectController,
                          decoration: InputDecoration(
                            labelText: 'Project',
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 10),
                            suffixIcon: widget.projects.isEmpty
                                ? null
                                : PopupMenuButton<String>(
                                    icon: const Icon(Icons.expand_more_rounded, size: 18),
                                    onSelected: (p) =>
                                        _projectController.text = p,
                                    itemBuilder: (context) => widget.projects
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
    final isDark = theme.brightness == Brightness.dark;
    return Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: theme.appForest,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(
            Icons.insights_rounded,
            color: isDark ? AppColors.darkPaper : AppColors.coral,
          ),
        ),
        const SizedBox(width: 11),
        Column(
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
        ),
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

class _QuickLogButton extends StatelessWidget {
  const _QuickLogButton({required this.onPressed, this.compact = false});

  final VoidCallback onPressed;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (compact) {
      return IconButton(
        onPressed: onPressed,
        tooltip: 'Log work',
        icon: const Icon(Icons.add_rounded),
        style: IconButton.styleFrom(
          backgroundColor: theme.appForest,
          foregroundColor: theme.appOnForest,
          minimumSize: const Size(46, 46),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      );
    }

    return FilledButton.icon(
      onPressed: onPressed,
      icon: const Icon(Icons.add_rounded, size: 19),
      label: const Text('Log work'),
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 14),
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final surface = theme.colorScheme.surface;
    final borderColor = theme.colorScheme.outline;

    return Material(
      color: surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 13, 10, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                child: Icon(
                  icon,
                  size: 17,
                  color: theme.brightness == Brightness.dark
                      ? AppColors.darkPaper
                      : AppColors.ink,
                ),
              ),
              const SizedBox(height: 12),
              Text(value, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 2),
              Text(label, style: Theme.of(context).textTheme.bodyMedium),
            ],
          ),
        ),
      ),
    );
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
  final String? trailingSubtitle;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleLarge),
            if (trailingSubtitle != null)
              Text(
                trailingSubtitle!,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).appForest,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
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

Future<void> showActivityHeatmap(
  BuildContext context,
  List<WorkEntry> entries, {
  DateTime? now,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    useSafeArea: true,
    builder: (context) => _ActivityHeatmap(entries: entries, now: now),
  );
}

class _ActivityHeatmap extends StatelessWidget {
  const _ActivityHeatmap({required this.entries, this.now});

  final List<WorkEntry> entries;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final effectiveNow = now ?? DateTime.now();
    final today = calendarDate(effectiveNow);
    final firstDay = DateTime(today.year, today.month, today.day - 83);
    final minutesByDay = <DateTime, int>{};
    for (final entry in entries) {
      final day = calendarDate(entry.date);
      if (!day.isBefore(firstDay) && !day.isAfter(today)) {
        minutesByDay.update(
          day,
          (value) => value + entry.minutes,
          ifAbsent: () => entry.minutes,
        );
      }
    }

    final weeks = <List<DateTime>>[];
    var cursor = DateTime(today.year, today.month, today.day - (today.weekday - 1));
    for (var week = 0; week < 12; week++) {
      final days = List.generate(7, (index) {
        return DateTime(cursor.year, cursor.month, cursor.day + index);
      });
      weeks.add(days);
      cursor = DateTime(cursor.year, cursor.month, cursor.day - 7);
    }
    weeks.sort((a, b) => a.first.compareTo(b.first));

    final activeDays = minutesByDay.length;
    final totalMinutes = minutesByDay.values.fold(
      0,
      (sum, minutes) => sum + minutes,
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 4, 22, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Activity', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 4),
          Text(
            '$activeDays active ${activeDays == 1 ? 'day' : 'days'}  ·  '
            '${formatDuration(Duration(minutes: totalMinutes))} in the last 12 weeks',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 18),
          Row(
            children: weeks.map((week) {
              return Expanded(
                child: Column(
                  children: week.map((day) {
                    final isFuture = day.isAfter(today);
                    final minutes = isFuture ? 0 : (minutesByDay[day] ?? 0);
                    final intensity = isFuture || minutes == 0
                        ? 0.0
                        : (0.35 + 0.65 * (minutes / 180)).clamp(0.0, 1.0);
                    final base = Theme.of(context).colorScheme.primary;
                    return Padding(
                      padding: const EdgeInsets.all(2),
                      child: Tooltip(
                        message: isFuture
                            ? '${shortDayLabel(day)} · Upcoming'
                            : minutes == 0
                                ? shortDayLabel(day)
                                : '${shortDayLabel(day)} · ${formatDuration(Duration(minutes: minutes))}',
                        child: Container(
                          height: 14,
                          width: double.infinity,
                          decoration: BoxDecoration(
                            color: isFuture
                                ? Theme.of(context)
                                    .colorScheme
                                    .surfaceContainerHighest
                                    .withValues(alpha: 0.35)
                                : minutes == 0
                                    ? Theme.of(context)
                                        .colorScheme
                                        .surfaceContainerHighest
                                    : base.withValues(alpha: intensity),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Text('Less', style: Theme.of(context).textTheme.labelSmall),
              const SizedBox(width: 6),
              _HeatLegendCell(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
              ),
              _HeatLegendCell(
                color: Theme.of(
                  context,
                ).colorScheme.primary.withValues(alpha: 0.4),
              ),
              _HeatLegendCell(
                color: Theme.of(
                  context,
                ).colorScheme.primary.withValues(alpha: 0.75),
              ),
              _HeatLegendCell(color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: 6),
              Text('More', style: Theme.of(context).textTheme.labelSmall),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeatLegendCell extends StatelessWidget {
  const _HeatLegendCell({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 12,
      height: 12,
      margin: const EdgeInsets.symmetric(horizontal: 2),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
    );
  }
}
