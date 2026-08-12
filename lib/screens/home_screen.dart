import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/work_entry.dart';
import '../theme/app_theme.dart';
import '../widgets/work_entry_editor.dart';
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

  List<WorkEntry> get _sortedEntries {
    final sorted = [...entries];
    sorted.sort((a, b) => b.date.compareTo(a.date));
    return sorted;
  }

  DateTime get _weekStart => weekStartFor(DateTime.now(), monday: weekStartsMonday);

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
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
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
  }) async {
    final result = await showModalBottomSheet<WorkEntry>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => WorkEntryEditor(projects: projects, entry: initialEntry),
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

