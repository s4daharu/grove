import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/work_entry.dart';
import '../theme/app_theme.dart';
import '../widgets/work_entry_editor.dart';
import '../widgets/work_entry_tile.dart';

class HomeScreen extends StatelessWidget {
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
  final void Function({String? category, String? project, DateTime? from, DateTime? through})?
      onOpenTimelineFiltered;
  final VoidCallback? onOpenInsights;
  final int weeklyGoalHours;
  final DateTime? now;

  DateTime get _effectiveNow => now ?? DateTime.now();

  List<WorkEntry> get _sortedEntries {
    final sorted = [...entries];
    sorted.sort((a, b) => b.date.compareTo(a.date));
    return sorted;
  }

  DateTime get _weekStart => weekStartFor(_effectiveNow, monday: weekStartsMonday);

  DateTime get _weekEnd => DateTime(
        _weekStart.year,
        _weekStart.month,
        _weekStart.day + 7,
      );

  List<WorkEntry> get _thisWeekEntries => entries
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
    return entries
        .where((entry) => calendarDate(entry.date) == calendarDate(_effectiveNow))
        .fold(0, (total, entry) => total + entry.minutes);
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
              const SizedBox(height: 22),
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
                    onPressed: () => _showEntrySheet(context),
                  ),
                ],
              ),
              SizedBox(height: compact ? 18 : 22),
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
                        if (onOpenTimelineFiltered != null) {
                          onOpenTimelineFiltered!(from: today, through: today);
                        } else {
                          onOpenTimeline();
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
                      color: AppColors.coral,
                      onTap: onOpenInsights ?? onOpenTimeline,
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
                        entries,
                        now: _effectiveNow,
                      ),
                    ),
                  ),
                ],
              ),
              if (weeklyGoalHours > 0) ...[
                const SizedBox(height: 16),
                _WeeklyGoalCard(
                  goalHours: weeklyGoalHours,
                  loggedMinutes: _thisWeekMinutes,
                  onTap: onOpenInsights,
                ),
              ],
              const SizedBox(height: 20),
              _LiveFocusTimer(
                projects: projects,
                onLogSession: (entry) => onAddEntry(entry),
                onOpenEditor: (initialEntry) => _showEntrySheet(
                  context,
                  initialEntry: initialEntry,
                  isNewEntry: true,
                ),
              ),
              const SizedBox(height: 26),
              _SectionHeader(
                title: 'Recent work',
                actionLabel: 'See timeline',
                onPressed: onOpenTimeline,
              ),
              const SizedBox(height: 12),
              if (recentEntries.isEmpty)
                _EmptyEntries(onLog: () => _showEntrySheet(context))
              else
                ...recentEntries.map(
                  (entry) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: WorkEntryTile(
                      key: ValueKey('home-entry-${entry.id}'),
                      entry: entry,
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
                onPressed: () => _showEntrySheet(context),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Log another entry'),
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
    for (final entry in entries) {
      final day = calendarDate(entry.date);
      if (!day.isAfter(calendarDate(_effectiveNow))) days.add(day);
    }
    var cursor = calendarDate(_effectiveNow);
    if (!days.contains(cursor)) {
      cursor = cursor.subtract(const Duration(days: 1));
    }

    var count = 0;
    while (days.contains(cursor)) {
      count++;
      cursor = cursor.subtract(const Duration(days: 1));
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
      initialEntry: entry.copyWith(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        date: calendarDate(_effectiveNow),
      ),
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
    if (context.mounted && confirmed == true) onDeleteEntry(entry);
  }

  Future<void> _showEntrySheet(
    BuildContext context, {
    WorkEntry? initialEntry,
    bool isDuplicate = false,
    bool isNewEntry = false,
  }) async {
    final isNew = initialEntry == null || isDuplicate || isNewEntry;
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
        projects: projects,
        entry: initialEntry,
        suggestedProject: suggestedProject,
        suggestedCategory: suggestedCategory,
        isDuplicate: isDuplicate || isNewEntry,
      ),
    );
    if (!context.mounted || result == null) return;
    if (isNew) {
      onAddEntry(result);
    } else {
      onEditEntry(result);
    }
  }
}

class _WeeklyGoalCard extends StatelessWidget {
  const _WeeklyGoalCard({
    required this.goalHours,
    required this.loggedMinutes,
    this.onTap,
  });

  final int goalHours;
  final int loggedMinutes;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final goalMinutes = goalHours * 60;
    final progress = goalMinutes == 0
        ? 0.0
        : (loggedMinutes / goalMinutes).clamp(0.0, 1.0);
    final percent = (progress * 100).round();
    final remainingMinutes = math.max(0, goalMinutes - loggedMinutes);
    final theme = Theme.of(context);

    return Material(
      color: theme.appSurface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: theme.appLine),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.flag_outlined,
                    size: 18,
                    color: theme.appForest,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Weekly Goal',
                    style: theme.textTheme.titleMedium,
                  ),
                  const Spacer(),
                  Text(
                    '$percent%  ·  ${formatDuration(Duration(minutes: loggedMinutes))} / ${goalHours}h',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: theme.appForest,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 8,
                  backgroundColor: theme.colorScheme.surfaceContainerHighest,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    progress >= 1.0 ? AppColors.coral : theme.appForest,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                remainingMinutes == 0
                    ? 'Goal reached for this week! 🎉'
                    : '${formatDuration(Duration(minutes: remainingMinutes))} remaining to reach your ${goalHours}h target',
                style: theme.textTheme.bodyMedium?.copyWith(fontSize: 12),
              ),
            ],
          ),
        ),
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
                          ? AppColors.coral.withValues(alpha: 0.25)
                          : theme.appForestLight,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isRunning ? Icons.timer_rounded : Icons.timer_outlined,
                      size: 20,
                      color: isRunning ? AppColors.coral : theme.appForest,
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
                            backgroundColor: AppColors.coral,
                            foregroundColor: AppColors.ink,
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
    return Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: theme.appForest,
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Icon(Icons.insights_rounded, color: AppColors.coral),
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
        const Spacer(),
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: theme.appForestLight,
            shape: BoxShape.circle,
            border: Border.all(color: theme.appSurface, width: 2),
          ),
          alignment: Alignment.center,
          child: Text(
            'WT',
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.appForest,
              fontSize: 12,
            ),
          ),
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
    required this.onPressed,
  });

  final String title;
  final String actionLabel;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(title, style: Theme.of(context).textTheme.titleLarge),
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
  const _EmptyEntries({required this.onLog});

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
            'Start with the work you finished today.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: onLog,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Log your first entry'),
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
    final firstDay = today.subtract(const Duration(days: 83));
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
    var cursor = today.subtract(Duration(days: (today.weekday - 1)));
    for (var week = 0; week < 12; week++) {
      final days = List.generate(7, (index) {
        return cursor.add(Duration(days: index));
      });
      weeks.add(days);
      cursor = cursor.subtract(const Duration(days: 7));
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
