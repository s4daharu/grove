import 'package:flutter/material.dart';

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
    super.key,
  });

  final List<WorkEntry> entries;
  final List<String> projects;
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

  int get _todayMinutes {
    final now = DateTime.now();
    return entries
        .where((entry) => calendarDate(entry.date) == calendarDate(now))
        .fold(0, (total, entry) => total + entry.minutes);
  }

  @override
  Widget build(BuildContext context) {
    final recentEntries = _sortedEntries.take(4).toList();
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
                      onTap: () => showActivityHeatmap(context, entries),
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
                        onDelete: () => _confirmDeleteEntry(context, entry),
                      ),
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
  }) async {
    final suggestedProject = initialEntry == null && _sortedEntries.isNotEmpty
        ? _sortedEntries.first.project
        : null;
    final suggestedCategory = initialEntry == null && _sortedEntries.isNotEmpty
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
      ),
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

Future<void> showActivityHeatmap(BuildContext context, List<WorkEntry> entries) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    useSafeArea: true,
    builder: (context) => _ActivityHeatmap(entries: entries),
  );
}

class _ActivityHeatmap extends StatelessWidget {
  const _ActivityHeatmap({required this.entries});

  final List<WorkEntry> entries;

  @override
  Widget build(BuildContext context) {
    final today = calendarDate(DateTime.now());
    final firstDay = today.subtract(const Duration(days: 83));
    final minutesByDay = <DateTime, int>{};
    for (final entry in entries) {
      final day = calendarDate(entry.date);
      if (!day.isBefore(firstDay) && !day.isAfter(today)) {
        minutesByDay.update(day, (value) => value + entry.minutes,
            ifAbsent: () => entry.minutes);
      }
    }

    final weeks = <List<DateTime>>[];
    var cursor = today.subtract(Duration(days: (today.weekday + 6) % 7));
    for (var week = 0; week < 12; week++) {
      final days = List.generate(7, (index) {
        final day = cursor.add(Duration(days: index));
        return day.isAfter(today) ? today : day;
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
                    final minutes = minutesByDay[day] ?? 0;
                    final intensity = minutes == 0
                        ? 0.0
                        : (0.35 + 0.65 * (minutes / 180)).clamp(0.0, 1.0);
                    final base = Theme.of(context).colorScheme.primary;
                    return Padding(
                      padding: const EdgeInsets.all(2),
                      child: Tooltip(
                        message: minutes == 0
                            ? shortDayLabel(day)
                            : '${shortDayLabel(day)} · ${formatDuration(Duration(minutes: minutes))}',
                        child: Container(
                          height: 14,
                          width: double.infinity,
                          decoration: BoxDecoration(
                            color: minutes == 0
                                ? Theme.of(context).colorScheme.surfaceContainerHighest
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

