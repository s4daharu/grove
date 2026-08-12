import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/work_entry.dart';
import '../models/active_work_session.dart';
import '../theme/app_theme.dart';
import '../widgets/work_entry_tile.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    required this.entries,
    required this.projects,
    required this.weeklyGoalHours,
    required this.weekStartsMonday,
    required this.onAddEntry,
    required this.onEditEntry,
    required this.onOpenTimeline,
    required this.onDeleteEntry,
    required this.activeSession,
    required this.onStartTimer,
    required this.onPauseTimer,
    required this.onResumeTimer,
    required this.onFinishTimer,
    required this.onDiscardTimer,
    required this.onAdjustTimer,
    super.key,
  });

  final List<WorkEntry> entries;
  final List<String> projects;
  final int weeklyGoalHours;
  final bool weekStartsMonday;
  final ValueChanged<WorkEntry> onAddEntry;
  final ValueChanged<WorkEntry> onEditEntry;
  final VoidCallback onOpenTimeline;
  final ValueChanged<WorkEntry> onDeleteEntry;
  final ActiveWorkSession? activeSession;
  final ValueChanged<TimerStartRequest> onStartTimer;
  final VoidCallback onPauseTimer;
  final VoidCallback onResumeTimer;
  final VoidCallback onFinishTimer;
  final VoidCallback onDiscardTimer;
  final ValueChanged<Duration> onAdjustTimer;

  List<WorkEntry> get _sortedEntries {
    final sorted = [...entries];
    sorted.sort((a, b) => b.date.compareTo(a.date));
    return sorted;
  }

  DateTime get _weekStart {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final daysFromStart = weekStartsMonday
        ? today.weekday - 1
        : today.weekday % 7;
    return DateTime(today.year, today.month, today.day - daysFromStart);
  }

  List<WorkEntry> get _thisWeekEntries => entries
      .where(
        (entry) =>
            !calendarDate(entry.date).isBefore(_weekStart) &&
            calendarDate(entry.date).isBefore(
              DateTime(_weekStart.year, _weekStart.month, _weekStart.day + 7),
            ) &&
            !calendarDate(entry.date).isAfter(calendarDate(DateTime.now())),
      )
      .toList();

  int get _weekMinutes =>
      _thisWeekEntries.fold(0, (total, entry) => total + entry.minutes);

  int get _todayMinutes {
    final now = DateTime.now();
    return entries
        .where((entry) => calendarDate(entry.date) == calendarDate(now))
        .fold(0, (total, entry) => total + entry.minutes);
  }

  @override
  Widget build(BuildContext context) {
    final recentEntries = _sortedEntries.take(4).toList();
    final weekMinutes = _weekMinutes;
    final targetMinutes = weeklyGoalHours * 60;
    final progress = math.min(weekMinutes / targetMinutes, 1.0).toDouble();
    final remaining = math.max(targetMinutes - weekMinutes, 0).toInt();
    final compact = MediaQuery.sizeOf(context).width < 390;

    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 780),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
            children: [
              _Header(date: DateTime.now()),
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
              _WeeklyPulseCard(
                loggedMinutes: weekMinutes,
                remainingMinutes: remaining,
                progress: progress,
                weeklyGoalHours: weeklyGoalHours,
              ),
              const SizedBox(height: 14),
              _TimerCard(
                session: activeSession,
                projects: projects,
                onStart: onStartTimer,
                onPause: onPauseTimer,
                onResume: onResumeTimer,
                onFinish: onFinishTimer,
                onDiscard: onDiscardTimer,
                onAdjust: onAdjustTimer,
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _MetricCard(
                      label: 'Today',
                      value: formatDuration(Duration(minutes: _todayMinutes)),
                      icon: Icons.wb_sunny_outlined,
                      color: AppColors.yellow,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _MetricCard(
                      label: 'Entries',
                      value: '${_thisWeekEntries.length}',
                      icon: Icons.check_circle_outline_rounded,
                      color: AppColors.coral,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _MetricCard(
                      label: 'Streak',
                      value: '${_activeDayCount}d',
                      icon: Icons.local_fire_department_outlined,
                      color: AppColors.lavender,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 30),
              _SectionHeader(
                title: 'Recent work',
                actionLabel: 'See timeline',
                onPressed: onOpenTimeline,
              ),
              const SizedBox(height: 12),
              if (recentEntries.isEmpty)
                const _EmptyEntries()
              else
                ...recentEntries.map(
                  (entry) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: WorkEntryTile(
                      key: ValueKey('home-entry-${entry.id}'),
                      entry: entry,
                      onEdit: () =>
                          _showEntrySheet(context, initialEntry: entry),
                      onDelete: () => onDeleteEntry(entry),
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
      if (!day.isAfter(calendarDate(DateTime.now()))) days.add(day);
    }
    var cursor = calendarDate(DateTime.now());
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
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 18) return 'Good afternoon';
    return 'Good evening';
  }

  Future<void> _showEntrySheet(
    BuildContext context, {
    WorkEntry? initialEntry,
  }) async {
    final result = await showModalBottomSheet<WorkEntry>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _AddWorkSheet(projects: projects, entry: initialEntry),
    );
    if (!context.mounted || result == null) return;
    if (initialEntry == null) {
      onAddEntry(result);
    } else {
      onEditEntry(result);
    }
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.date});

  final DateTime date;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: AppColors.forest,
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
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                letterSpacing: 1.4,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              _formatDate(date),
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
        const Spacer(),
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: AppColors.forestLight,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.white, width: 2),
          ),
          alignment: Alignment.center,
          child: Text(
            'WT',
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: AppColors.forest,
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
    if (compact) {
      return IconButton(
        onPressed: onPressed,
        tooltip: 'Log work',
        icon: const Icon(Icons.add_rounded),
        style: IconButton.styleFrom(
          backgroundColor: AppColors.forest,
          foregroundColor: AppColors.white,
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

class _WeeklyPulseCard extends StatelessWidget {
  const _WeeklyPulseCard({
    required this.loggedMinutes,
    required this.remainingMinutes,
    required this.progress,
    required this.weeklyGoalHours,
  });

  final int loggedMinutes;
  final int remainingMinutes;
  final double progress;
  final int weeklyGoalHours;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 19),
      decoration: BoxDecoration(
        color: AppColors.forest,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'WEEKLY PULSE',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: AppColors.forestLight,
                  letterSpacing: 1.4,
                  fontSize: 11,
                ),
              ),
              const Spacer(),
              const Icon(
                Icons.arrow_outward_rounded,
                color: AppColors.coral,
                size: 20,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                formatDuration(Duration(minutes: loggedMinutes)),
                style: Theme.of(context).textTheme.displaySmall?.copyWith(
                  color: AppColors.white,
                  fontSize: 38,
                ),
              ),
              const SizedBox(width: 9),
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  'logged this week',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppColors.forestLight,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 9,
              backgroundColor: AppColors.white.withValues(alpha: 0.17),
              valueColor: const AlwaysStoppedAnimation(AppColors.coral),
            ),
          ),
          const SizedBox(height: 11),
          Row(
            children: [
              Text(
                remainingMinutes == 0
                    ? 'Weekly goal reached'
                    : '${formatDuration(Duration(minutes: remainingMinutes))} to goal',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: AppColors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              Text(
                '${weeklyGoalHours}h goal',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(color: AppColors.forestLight),
              ),
            ],
          ),
        ],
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
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 13, 10, 12),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            child: Icon(icon, size: 17, color: AppColors.ink),
          ),
          const SizedBox(height: 12),
          Text(value, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 2),
          Text(label, style: Theme.of(context).textTheme.bodyMedium),
        ],
      ),
    );
  }
}

class _TimerCard extends StatefulWidget {
  const _TimerCard({
    required this.session,
    required this.projects,
    required this.onStart,
    required this.onPause,
    required this.onResume,
    required this.onFinish,
    required this.onDiscard,
    required this.onAdjust,
  });

  final ActiveWorkSession? session;
  final List<String> projects;
  final ValueChanged<TimerStartRequest> onStart;
  final VoidCallback onPause;
  final VoidCallback onResume;
  final VoidCallback onFinish;
  final VoidCallback onDiscard;
  final ValueChanged<Duration> onAdjust;

  @override
  State<_TimerCard> createState() => _TimerCardState();
}

class _TimerCardState extends State<_TimerCard> {
  Timer? _ticker;
  Duration _displayed = Duration.zero;

  @override
  void initState() {
    super.initState();
    _syncTimer();
  }

  @override
  void didUpdateWidget(covariant _TimerCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session?.id != widget.session?.id ||
        oldWidget.session?.isRunning != widget.session?.isRunning ||
        oldWidget.session?.elapsed != widget.session?.elapsed ||
        oldWidget.session?.resumedAt != widget.session?.resumedAt) {
      _syncTimer();
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    if (session == null) {
      return _TimerStartCard(
        projects: widget.projects,
        onStart: widget.onStart,
      );
    }

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: session.isRunning ? AppColors.coral : AppColors.yellow,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                session.isRunning ? 'TIMER RUNNING' : 'TIMER PAUSED',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: AppColors.forest,
                  letterSpacing: 1.1,
                  fontSize: 11,
                ),
              ),
              const Spacer(),
              Text(
                _formatTimer(_displayed),
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: AppColors.forest,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(session.title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 3),
          Text(
            '${session.project}  ·  ${session.category}',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: session.isRunning
                      ? widget.onPause
                      : widget.onResume,
                  icon: Icon(
                    session.isRunning
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
                  ),
                  label: Text(session.isRunning ? 'Pause' : 'Resume'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.forest,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: widget.onFinish,
                  icon: const Icon(Icons.check_rounded),
                  label: const Text('Log it'),
                ),
              ),
              PopupMenuButton<String>(
                tooltip: 'Timer actions',
                onSelected: (value) {
                  if (value == 'discard') _confirmDiscard();
                  if (value == 'adjust') _showAdjustDuration(context);
                },
                itemBuilder: (context) => const [
                  PopupMenuItem(
                    value: 'adjust',
                    child: Text('Adjust duration'),
                  ),
                  PopupMenuItem(value: 'discard', child: Text('Discard timer')),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _syncTimer() {
    _ticker?.cancel();
    final session = widget.session;
    if (session == null) {
      setState(() => _displayed = Duration.zero);
      return;
    }
    setState(() => _displayed = session.elapsedAt(DateTime.now()));
    if (session.isRunning) {
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted || widget.session == null) return;
        setState(() {
          _displayed = widget.session!.elapsedAt(DateTime.now());
        });
      });
    }
  }

  Future<void> _confirmDiscard() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Discard this timer?'),
        content: const Text(
          'The current session will be removed. You can undo this immediately after discarding.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep timer'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (mounted && confirmed == true) widget.onDiscard();
  }

  Future<void> _showAdjustDuration(BuildContext context) async {
    final session = widget.session;
    if (session == null) return;
    final duration = await showDialog<Duration>(
      context: context,
      builder: (_) =>
          _TimerDurationDialog(initial: session.elapsedAt(DateTime.now())),
    );
    if (!context.mounted || duration == null) return;
    widget.onAdjust(duration);
  }

  String _formatTimer(Duration duration) {
    final hours = duration.inHours.toString().padLeft(2, '0');
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$hours:$minutes:$seconds';
  }
}

class _TimerStartCard extends StatefulWidget {
  const _TimerStartCard({required this.projects, required this.onStart});

  final List<String> projects;
  final ValueChanged<TimerStartRequest> onStart;

  @override
  State<_TimerStartCard> createState() => _TimerStartCardState();
}

class _TimerDurationDialog extends StatefulWidget {
  const _TimerDurationDialog({required this.initial});

  final Duration initial;

  @override
  State<_TimerDurationDialog> createState() => _TimerDurationDialogState();
}

class _TimerDurationDialogState extends State<_TimerDurationDialog> {
  late final TextEditingController _hoursController = TextEditingController(
    text: '${widget.initial.inHours}',
  );
  late final TextEditingController _minutesController = TextEditingController(
    text: '${widget.initial.inMinutes.remainder(60)}'.padLeft(2, '0'),
  );

  @override
  void dispose() {
    _hoursController.dispose();
    _minutesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Adjust duration'),
      content: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _hoursController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Hours'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              controller: _minutesController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Minutes'),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Apply')),
      ],
    );
  }

  void _save() {
    final hours = int.tryParse(_hoursController.text);
    final minutes = int.tryParse(_minutesController.text);
    if (hours == null ||
        minutes == null ||
        hours < 0 ||
        minutes < 0 ||
        minutes > 59) {
      return;
    }
    Navigator.pop(context, Duration(hours: hours, minutes: minutes));
  }
}

class _TimerStartCardState extends State<_TimerStartCard> {
  late final TextEditingController _titleController;
  late String _project;
  String _category = workCategories.first;

  List<String> get _availableProjects =>
      widget.projects.isEmpty ? const ['Work Tracker'] : widget.projects;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController();
    _project = _availableProjects.first;
  }

  @override
  void didUpdateWidget(covariant _TimerStartCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_availableProjects.contains(_project)) {
      _project = _availableProjects.first;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      decoration: BoxDecoration(
        color: AppColors.forestLight,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.timer_outlined, color: AppColors.forest),
              const SizedBox(width: 9),
              Text(
                'Track a session',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _titleController,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              hintText: 'What are you working on?',
              fillColor: AppColors.white,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _project,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Project',
                    fillColor: AppColors.white,
                  ),
                  items: _availableProjects
                      .map(
                        (project) => DropdownMenuItem(
                          value: project,
                          child: Text(project, overflow: TextOverflow.ellipsis),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value != null) setState(() => _project = value);
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _category,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Category',
                    fillColor: AppColors.white,
                  ),
                  items: workCategories
                      .map(
                        (category) => DropdownMenuItem(
                          value: category,
                          child: Text(category),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value != null) setState(() => _category = value);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _start,
            icon: const Icon(Icons.play_arrow_rounded),
            label: const Text('Start timer'),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
              backgroundColor: AppColors.forest,
            ),
          ),
        ],
      ),
    );
  }

  void _start() {
    final title = _titleController.text.trim();
    if (title.isEmpty) return;
    widget.onStart(
      TimerStartRequest(title: title, project: _project, category: _category),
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
            foregroundColor: AppColors.forest,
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
  const _EmptyEntries();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.edit_note_rounded,
            size: 32,
            color: AppColors.forest,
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
        ],
      ),
    );
  }
}

class _AddWorkSheet extends StatefulWidget {
  const _AddWorkSheet({required this.projects, this.entry});

  final List<String> projects;
  final WorkEntry? entry;

  @override
  State<_AddWorkSheet> createState() => _AddWorkSheetState();
}

class _AddWorkSheetState extends State<_AddWorkSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _projectController;
  late final TextEditingController _hoursController;
  late final TextEditingController _minutesController;
  late final TextEditingController _noteController;
  String _category = 'Build';
  late DateTime _date;

  bool get _isEditing => widget.entry != null;

  @override
  void initState() {
    super.initState();
    final entry = widget.entry;
    _titleController = TextEditingController(text: entry?.title ?? '');
    _projectController = TextEditingController(
      text:
          entry?.project ??
          (widget.projects.isEmpty ? 'Work Tracker' : widget.projects.first),
    );
    _hoursController = TextEditingController(
      text: '${entry?.duration.inHours ?? 1}',
    );
    _minutesController = TextEditingController(
      text: '${entry?.duration.inMinutes.remainder(60) ?? 0}'.padLeft(2, '0'),
    );
    _noteController = TextEditingController(text: entry?.note ?? '');
    _category = workCategories.contains(entry?.category)
        ? entry!.category
        : workCategories.first;
    _date = calendarDate(entry?.date ?? DateTime.now());
  }

  @override
  void dispose() {
    _titleController.dispose();
    _projectController.dispose();
    _hoursController.dispose();
    _minutesController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _selectDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: _date.isBefore(DateTime(2020)) ? _date : DateTime(2020),
      lastDate: _date.isAfter(DateTime.now()) ? _date : DateTime.now(),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: Theme.of(
            context,
          ).colorScheme.copyWith(primary: AppColors.forest),
        ),
        child: child!,
      ),
    );
    if (!mounted || selected == null) return;
    setState(() => _date = selected);
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;

    final hours = int.parse(_hoursController.text);
    final minutes = int.parse(_minutesController.text);
    Navigator.of(context).pop(
      (widget.entry ??
              WorkEntry(
                id: DateTime.now().microsecondsSinceEpoch.toString(),
                title: '',
                project: '',
                duration: Duration.zero,
                date: _date,
                category: _category,
              ))
          .copyWith(
            title: _titleController.text.trim(),
            project: _projectController.text.trim(),
            duration: Duration(hours: hours, minutes: minutes),
            date: _date,
            category: _category,
            note: _noteController.text.trim(),
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 500;
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 10,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.line,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Text(
                    _isEditing ? 'Edit work' : 'Log work',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Text(
                'What did you work on?',
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: 7),
              TextFormField(
                controller: _titleController,
                autofocus: true,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  hintText: 'e.g. Fixed checkout edge case',
                ),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Add a short description'
                    : null,
              ),
              const SizedBox(height: 14),
              if (narrow) ...[
                _FieldLabel(label: 'Project', child: _projectField()),
                const SizedBox(height: 14),
                _FieldLabel(label: 'Category', child: _categoryField()),
              ] else
                Row(
                  children: [
                    Expanded(
                      child: _FieldLabel(
                        label: 'Project',
                        child: _projectField(),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _FieldLabel(
                        label: 'Category',
                        child: _categoryField(),
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 14),
              Text('Time spent', style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: 7),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _hoursController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(suffixText: 'hours'),
                      validator: _hoursValidator,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _minutesController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(suffixText: 'minutes'),
                      validator: _minutesValidator,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text('Date', style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: 7),
              InkWell(
                onTap: _selectDate,
                borderRadius: BorderRadius.circular(14),
                child: InputDecorator(
                  decoration: const InputDecoration(),
                  child: Row(
                    children: [
                      const Icon(Icons.calendar_today_outlined, size: 18),
                      const SizedBox(width: 10),
                      Text(_formatDate(_date)),
                      const Spacer(),
                      const Icon(Icons.expand_more_rounded),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Note (optional)',
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: 7),
              TextFormField(
                controller: _noteController,
                maxLines: 2,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  hintText: 'A detail worth remembering',
                ),
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _submit,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.forest,
                  foregroundColor: AppColors.white,
                  minimumSize: const Size.fromHeight(54),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: Text(_isEditing ? 'Save changes' : 'Save entry'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String? _hoursValidator(String? value) {
    final hours = int.tryParse(value ?? '');
    if (hours == null || hours < 0) return 'Use a whole number';
    if (hours == 0 && (int.tryParse(_minutesController.text) ?? 0) == 0) {
      return 'Add some time';
    }
    return null;
  }

  Widget _projectField() {
    return TextFormField(
      controller: _projectController,
      textCapitalization: TextCapitalization.words,
      decoration: InputDecoration(
        hintText: 'Project name',
        suffixIcon: widget.projects.isEmpty
            ? null
            : PopupMenuButton<String>(
                icon: const Icon(Icons.expand_more_rounded),
                tooltip: 'Choose project',
                onSelected: (project) => _projectController.text = project,
                itemBuilder: (context) => widget.projects
                    .map(
                      (project) => PopupMenuItem<String>(
                        value: project,
                        child: Text(project),
                      ),
                    )
                    .toList(),
              ),
      ),
      validator: (value) =>
          value == null || value.trim().isEmpty ? 'Required' : null,
    );
  }

  Widget _categoryField() {
    return DropdownButtonFormField<String>(
      initialValue: _category,
      decoration: const InputDecoration(),
      items: const [
        DropdownMenuItem(value: 'Build', child: Text('Build')),
        DropdownMenuItem(value: 'Meetings', child: Text('Meetings')),
        DropdownMenuItem(value: 'Planning', child: Text('Planning')),
        DropdownMenuItem(value: 'Learning', child: Text('Learning')),
        DropdownMenuItem(value: 'Other', child: Text('Other')),
      ],
      onChanged: (value) {
        if (value != null) setState(() => _category = value);
      },
    );
  }

  String? _minutesValidator(String? value) {
    final minutes = int.tryParse(value ?? '');
    if (minutes == null || minutes < 0 || minutes > 59) return '0–59 only';
    if ((int.tryParse(_hoursController.text) ?? 0) == 0 && minutes == 0) {
      return 'Add some time';
    }
    return null;
  }

  String _formatDate(DateTime value) =>
      '${value.day}/${value.month}/${value.year}';
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 7),
        child,
      ],
    );
  }
}
