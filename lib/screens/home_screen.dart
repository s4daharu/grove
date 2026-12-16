import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/work_entry.dart';
import '../theme/app_theme.dart';
import '../theme/editorial_palette.dart';
import '../widgets/animated_count.dart';
import '../widgets/appear_in.dart';
import '../widgets/ui/hero_card.dart';
import '../widgets/ui/ring_progress.dart';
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
  State<HomeScreen> createState() => HomeScreenState();
}

class HomeScreenState extends State<HomeScreen> {
  DateTime get activeDisplayDay => _activeDisplayDay;
  DateTime? _selectedDay;
  List<WorkEntry>? _sortedSource;
  List<WorkEntry> _cachedSorted = const [];
  List<WorkEntry>? _presetSource;
  List<String>? _presetProjects;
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

  List<WorkEntry> get _displayDayEntries {
    return widget.entries
        .where(
          (entry) =>
              calendarDate(entry.date) == calendarDate(_activeDisplayDay),
        )
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));
  }

  int get _activeDisplayDayMinutes {
    return _displayDayEntries.fold(0, (total, entry) => total + entry.minutes);
  }

  List<_SmartPreset> get _smartPresets {
    if (identical(_presetSource, widget.entries) &&
        identical(_presetProjects, widget.projects)) {
      return _cachedPresets;
    }
    final presets = <_SmartPreset>[];
    final counts = <String, int>{};
    final entryMap = <String, WorkEntry>{};

    for (final entry in widget.entries) {
      final key =
          '${entry.title}|${entry.project}|${entry.category}|${entry.duration.inMinutes}';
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
          ? 'Grove'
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

    _presetSource = widget.entries;
    _presetProjects = widget.projects;
    _cachedPresets = presets;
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
    final displayEntries = _isDisplayingToday
        ? recentEntries
        : _displayDayEntries;
    final today = calendarDate(_effectiveNow);
    final editorial = MediaQuery.sizeOf(context).width < 600;
    final palette = EditorialPalette.of(context);
    final showLeadActions =
        editorial &&
        _isDisplayingToday &&
        displayEntries.isEmpty &&
        !_hasActiveTimer;
    final shortViewport =
        MediaQuery.sizeOf(context).height < 740 &&
        MediaQuery.sizeOf(context).width < 900;
    final quickLog = _SmartPresetsSection(
      presets: _smartPresets,
      onTapPreset: _logPreset,
      onLongPressPreset: (preset) => _showEntrySheet(
        context,
        initialEntry: WorkEntry(
          id: '',
          title: preset.title,
          project: preset.project,
          category: preset.category,
          duration: preset.duration,
          date: _activeDisplayDay,
        ),
        targetDate: _activeDisplayDay,
        isDuplicate: true,
      ),
    );

    final focusTimer = _LiveFocusTimer(
      key: const ValueKey('home-focus-timer'),
      workspace: widget.workspace,
      editorial: editorial,
      onOpenEditor: (initialEntry) => _showEntrySheet(
        context,
        initialEntry: initialEntry,
        isDuplicate: true,
      ),
    );
    final content = <Widget>[
      _Header(
        date: _activeDisplayDay,
        isToday: _isDisplayingToday,
        onBackToToday: () => setState(() => _selectedDay = null),
        editorial: editorial,
      ),
      const SizedBox(height: 12),
      if (editorial && _hasActiveTimer) ...[
        focusTimer,
        const SizedBox(height: 16),
      ],
      if (showLeadActions) ...[
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            FilledButton.icon(
              key: const ValueKey('editorial-first-log'),
              style: _editorialPrimaryButton(palette),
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
      if (editorial)
        _EditorialDaySummary(
          dayLabel: _isDisplayingToday
              ? 'Logged today'
              : shortDayLabel(_activeDisplayDay),
          dayMinutes: _activeDisplayDayMinutes,
          entryCount: _displayDayEntries.length,
          weekMinutes: _thisWeekMinutes,
          goalHours: widget.weeklyGoalHours,
          onOpenInsights: widget.onOpenInsights,
        )
      else
        HeroCard(
          eyebrow: _isDisplayingToday
              ? 'LOGGED TODAY'
              : shortDayLabel(_activeDisplayDay).toUpperCase(),
          numeral: AnimatedCount(
            value: _activeDisplayDayMinutes,
            format: (value) => formatDuration(Duration(minutes: value.round())),
          ),
          caption:
              '${_displayDayEntries.length} ${_displayDayEntries.length == 1 ? 'entry' : 'entries'}',
          trailing: widget.weeklyGoalHours > 0 && _isDisplayingToday
              ? RingProgress(
                  value: _thisWeekMinutes / (widget.weeklyGoalHours * 60),
                  child: _thisWeekMinutes >= widget.weeklyGoalHours * 60
                      ? Icon(
                          Icons.check_rounded,
                          color: Theme.of(context).grove.heroText,
                        )
                      : Text(
                          '${(_thisWeekMinutes / (widget.weeklyGoalHours * 60) * 100).round()}%',
                          style: AppText.label.copyWith(
                            color: Theme.of(context).grove.heroText,
                          ),
                        ),
                )
              : null,
          footer: InkWell(
            onTap: widget.onOpenInsights,
            child: Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(widget.weeklyGoalHours > 0 ? 'Weekly Goal' : 'This week'),
                Text(
                  widget.weeklyGoalHours > 0
                      ? '${formatDuration(Duration(minutes: _thisWeekMinutes))} of ${widget.weeklyGoalHours}h'
                      : formatDuration(Duration(minutes: _thisWeekMinutes)),
                ),
                if (widget.weeklyGoalHours > 0)
                  Text(
                    '${formatDuration(Duration(minutes: math.max(0, widget.weeklyGoalHours * 60 - _thisWeekMinutes)))} left',
                  ),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 16,
                  color: Theme.of(context).grove.heroMuted,
                ),
              ],
            ),
          ),
        ),
      const SizedBox(height: 8),
      _WeekDayStrip(
        weekStart: _weekStart,
        selectedDay: _activeDisplayDay,
        today: today,
        entries: widget.entries,
        editorial: editorial,
        onSelectDay: (day) {
          HapticFeedback.selectionClick();
          setState(() => _selectedDay = day);
        },
      ),
      if (!editorial || (!_hasActiveTimer && !showLeadActions)) ...[
        const SizedBox(height: 8),
        focusTimer,
      ],
      const SizedBox(height: 12),
      if (!shortViewport) ...[quickLog, const SizedBox(height: 12)],
      _SectionHeader(
        title: _isDisplayingToday
            ? 'Recent work'
            : '${shortDayLabel(_activeDisplayDay)} work',
        actionLabel: 'See timeline',
        editorial: editorial,
        trailingSubtitle: _isDisplayingToday
            ? null
            : AnimatedCount(
                value: _activeDisplayDayMinutes,
                format: (value) =>
                    formatDuration(Duration(minutes: value.round())),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).appForest,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
        onPressed: widget.onOpenTimeline,
      ),
      const SizedBox(height: 4),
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
            ? (editorial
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
                                : 'No work recorded for ${shortDayLabel(_activeDisplayDay)}.',
                            style: AppText.body.copyWith(
                              color: palette.inkMuted,
                            ),
                          ),
                          if (!showLeadActions)
                            TextButton(
                              onPressed: () => _showEntrySheet(
                                context,
                                targetDate: _activeDisplayDay,
                              ),
                              style: TextButton.styleFrom(
                                foregroundColor: palette.accentInk,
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
                          : 'No work recorded for ${shortDayLabel(_activeDisplayDay)}.',
                      onLog: () => _showEntrySheet(
                        context,
                        targetDate: _activeDisplayDay,
                      ),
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
                  for (final (index, entry) in displayEntries.indexed)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: AppearIn(
                        delay: Duration(milliseconds: math.min(index, 5) * 30),
                        key: ValueKey('home-entry-${entry.id}'),
                        child: WorkEntryTile(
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
                ],
              ),
      ),
      if (shortViewport) ...[const SizedBox(height: 12), quickLog],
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
      backgroundColor: editorial ? palette.canvas : null,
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

class _SmartPresetsSection extends StatefulWidget {
  const _SmartPresetsSection({
    required this.presets,
    required this.onTapPreset,
    required this.onLongPressPreset,
  });

  final List<_SmartPreset> presets;
  final ValueChanged<_SmartPreset> onTapPreset;
  final ValueChanged<_SmartPreset> onLongPressPreset;

  @override
  State<_SmartPresetsSection> createState() => _SmartPresetsSectionState();
}

class _SmartPresetsSectionState extends State<_SmartPresetsSection> {
  Timer? _confirmationTimer;
  String? _confirmedTitle;

  void _log(_SmartPreset preset) {
    widget.onTapPreset(preset);
    _confirmationTimer?.cancel();
    setState(() => _confirmedTitle = preset.title);
    _confirmationTimer = Timer(const Duration(milliseconds: 400), () {
      if (mounted) setState(() => _confirmedTitle = null);
    });
  }

  @override
  void dispose() {
    _confirmationTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.flash_on_rounded, size: 15, color: theme.grove.brand),
            const SizedBox(width: 5),
            Text(
              'Quick log',
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.appMutedInk,
                fontSize: 13,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: widget.presets.map((preset) {
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: SizedBox(
                  width: MediaQuery.sizeOf(context).width < 360 ? 120 : 132,
                  child: GroveCard(
                    padding: const EdgeInsets.all(10),
                    onTap: () => _log(preset),
                    onLongPress: () => widget.onLongPressPreset(preset),
                    child: Stack(
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              categoryIcon(preset.category),
                              size: 20,
                              color: theme.grove.category(preset.category).ink,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '+ ${preset.title}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.label,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              formatDuration(preset.duration),
                              style: AppText.caption.copyWith(
                                color: theme.grove.inkMuted,
                              ),
                            ),
                          ],
                        ),
                        if (_confirmedTitle == preset.title)
                          Positioned(
                            top: 0,
                            right: 0,
                            child: Icon(
                              Icons.check_circle_rounded,
                              size: 24,
                              color: theme.grove.brand,
                            ),
                          ),
                      ],
                    ),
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
    this.editorial = false,
  });

  final DateTime weekStart;
  final DateTime selectedDay;
  final DateTime today;
  final List<WorkEntry> entries;
  final ValueChanged<DateTime> onSelectDay;
  final bool editorial;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = EditorialPalette.of(context);
    final selectedFill = editorial ? palette.accentSoft : theme.appAccentFill;
    final selectedInk = editorial ? palette.accentInk : theme.appOnAccentFill;
    final muted = editorial ? palette.inkMuted : theme.appMutedInk;
    final ink = editorial ? palette.ink : theme.appInk;
    final accent = editorial ? palette.accent : theme.grove.brand;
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
    final maximumMinutes = math.max(1, minutesByDay.values.fold(0, math.max));

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 4),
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
              label: '${shortDayLabel(day)}${isFuture ? ', upcoming' : ''}',
              value: '${formatDuration(Duration(minutes: dayMinutes))} logged',
              onTap: () => onSelectDay(day),
              child: InkWell(
                onTap: () => onSelectDay(day),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? selectedFill
                        : (isToday
                              ? (editorial
                                        ? palette.accentSoft
                                        : theme.appForestLight)
                                    .withValues(alpha: 0.5)
                              : Colors.transparent),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      width: 1.5,
                      color: isToday && !isSelected
                          ? accent
                          : Colors.transparent,
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        shortWeekday(day.weekday),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: isSelected ? selectedInk : muted,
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
                              ? selectedInk
                              : (isFuture ? muted : ink),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        width: dayMinutes > 0
                            ? (dayMinutes / maximumMinutes * 22).clamp(5, 22)
                            : 5,
                        height: 3,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(Radii.xs),
                          color: dayMinutes > 0
                              ? (editorial
                                    ? accent
                                    : (isSelected
                                          ? theme.grove.accent
                                          : theme.appForest))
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
    required this.onOpenEditor,
    this.editorial = false,
    super.key,
  });

  final WorkspaceController workspace;
  final bool editorial;

  /// Opens the entry editor for the finished session and resolves to true
  /// when the entry was saved.
  final Future<bool> Function(WorkEntry entry) onOpenEditor;

  @override
  State<_LiveFocusTimer> createState() => _LiveFocusTimerState();
}

class _LiveFocusTimerState extends State<_LiveFocusTimer> {
  bool _isExpanded = false;
  bool _isLogging = false;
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
    if (!widget.editorial) setState(() => _isExpanded = true);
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
    if (_isLogging) return;
    setState(() => _isLogging = true);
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

    try {
      final saved = await widget.onOpenEditor(entry);
      if (saved && mounted) {
        _workspace.resetTimer();
        _titleController.clear();
      }
    } finally {
      if (mounted) setState(() => _isLogging = false);
    }
  }

  Widget _buildEditorialTimer(
    BuildContext context,
    bool isRunning,
    Duration elapsed,
  ) {
    final palette = EditorialPalette.of(context);
    if (!isRunning && !_workspace.hasTimerActive) {
      return Tooltip(
        message: 'Start Timer',
        child: OutlinedButton.icon(
          style: _editorialSecondaryButton(palette),
          onPressed: _start,
          icon: const Icon(Icons.play_arrow_rounded),
          label: const Text('Start timer'),
        ),
      );
    }

    final title = _workspace.timerTitle.trim();
    return DecoratedBox(
      key: const ValueKey('editorial-active-timer'),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(Radii.md),
        border: Border.all(color: palette.line),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isRunning ? 'FOCUS · RUNNING' : 'FOCUS · PAUSED',
              style: AppText.eyebrow.copyWith(color: palette.accentInk),
            ),
            const SizedBox(height: 3),
            Text(
              _formatTimerDigits(elapsed),
              style: AppText.numeralXL.copyWith(color: palette.ink),
            ),
            if (title.isNotEmpty)
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppText.title3.copyWith(color: palette.ink),
              ),
            Text(
              '${_workspace.timerProject} · ${_workspace.timerCategory}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppText.caption.copyWith(color: palette.inkMuted),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                FilledButton.icon(
                  style: _editorialPrimaryButton(palette),
                  onPressed: isRunning ? _pause : _start,
                  icon: Icon(
                    isRunning ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  ),
                  label: Text(isRunning ? 'Pause' : 'Resume'),
                ),
                OutlinedButton(
                  style: _editorialSecondaryButton(palette),
                  onPressed: _isLogging ? null : _logSession,
                  child: const Text('Log'),
                ),
                TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: palette.accentInk,
                    minimumSize: const Size(48, 48),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  onPressed: () => unawaited(
                    showFocusSession(
                      context,
                      workspace: _workspace,
                      onLog: () => unawaited(_logSession()),
                    ),
                  ),
                  child: const Text('Open Focus'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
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
    if (widget.editorial) {
      return _buildEditorialTimer(context, isRunning, elapsed);
    }
    final hasElapsed = elapsed > Duration.zero;
    final category = workCategories.contains(_workspace.timerCategory)
        ? _workspace.timerCategory
        : workCategories.first;

    return Container(
      decoration: BoxDecoration(
        color: isRunning
            ? Color.alphaBlend(
                theme.grove.accent.withValues(alpha: .12),
                theme.grove.surface,
              )
            : theme.appSurface,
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
                          ? theme.grove.accent.withValues(alpha: .25)
                          : theme.appForestLight,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isRunning ? Icons.timer_rounded : Icons.timer_outlined,
                      size: 20,
                      color: isRunning
                          ? theme.grove.category('Build').ink
                          : theme.appForest,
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
                    _formatTimerDigits(elapsed),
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
                                  backgroundColor: theme.grove.accent,
                                  foregroundColor: theme.grove.onAccent,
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

ButtonStyle _editorialPrimaryButton(EditorialPalette palette) =>
    FilledButton.styleFrom(
      backgroundColor: palette.accent,
      foregroundColor: palette.onAccent,
      minimumSize: const Size(48, 48),
      padding: const EdgeInsets.symmetric(horizontal: 12),
    );

ButtonStyle _editorialSecondaryButton(EditorialPalette palette) =>
    OutlinedButton.styleFrom(
      foregroundColor: palette.accentInk,
      side: BorderSide(color: palette.outline),
      minimumSize: const Size(48, 48),
      padding: const EdgeInsets.symmetric(horizontal: 12),
    );

class _EditorialDaySummary extends StatelessWidget {
  const _EditorialDaySummary({
    required this.dayLabel,
    required this.dayMinutes,
    required this.entryCount,
    required this.weekMinutes,
    required this.goalHours,
    required this.onOpenInsights,
  });

  final String dayLabel;
  final int dayMinutes;
  final int entryCount;
  final int weekMinutes;
  final int goalHours;
  final VoidCallback? onOpenInsights;

  @override
  Widget build(BuildContext context) {
    final palette = EditorialPalette.of(context);
    final goalMinutes = goalHours * 60;
    final hasGoal = goalMinutes > 0;
    final progress = hasGoal
        ? (weekMinutes / goalMinutes).clamp(0.0, 1.0).toDouble()
        : 0.0;
    final weekTotal = formatDuration(Duration(minutes: weekMinutes));
    final weeklyLabel = hasGoal ? 'Weekly Goal' : 'This week';
    final weeklyText = hasGoal ? '$weekTotal of ${goalHours}h' : weekTotal;
    final goalRow = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                Text(
                  weeklyLabel,
                  style: AppText.caption.copyWith(color: palette.inkMuted),
                ),
                Text(
                  weeklyText,
                  style: AppText.label.copyWith(color: palette.accentInk),
                ),
              ],
            ),
            const SizedBox(height: 6),
            if (hasGoal)
              LinearProgressIndicator(
                value: progress,
                minHeight: 3,
                borderRadius: BorderRadius.circular(3),
                color: palette.accent,
                backgroundColor: palette.line,
                semanticsLabel: weeklyLabel,
              )
            else
              Divider(height: 1, thickness: 1, color: palette.line),
          ],
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          dayLabel.toUpperCase(),
          style: AppText.eyebrow.copyWith(color: palette.inkMuted),
        ),
        const SizedBox(height: 3),
        AnimatedCount(
          key: const ValueKey('editorial-daily-time'),
          value: dayMinutes,
          format: (value) => formatDuration(Duration(minutes: value.round())),
          style: AppText.numeralXL.copyWith(
            color: palette.ink,
            fontSize: 48,
            height: 1.06,
          ),
        ),
        Text(
          '$entryCount ${entryCount == 1 ? 'entry' : 'entries'}',
          style: AppText.caption.copyWith(color: palette.inkMuted),
        ),
        const SizedBox(height: 6),
        if (onOpenInsights == null)
          goalRow
        else
          Semantics(
            button: true,
            label: 'Open weekly insights',
            child: InkWell(
              onTap: onOpenInsights,
              borderRadius: BorderRadius.circular(Radii.sm),
              child: goalRow,
            ),
          ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.date,
    required this.isToday,
    required this.onBackToToday,
    this.editorial = false,
  });

  final DateTime date;
  final bool isToday;
  final VoidCallback onBackToToday;
  final bool editorial;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = EditorialPalette.of(context);
    if (editorial) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'GROVE',
            style: AppText.eyebrow.copyWith(color: palette.accentInk),
          ),
          const SizedBox(height: 3),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 2,
            children: [
              Semantics(
                header: true,
                child: Text(
                  isToday ? 'Today' : shortDayLabel(date),
                  style: AppText.title1.copyWith(color: palette.ink),
                ),
              ),
              if (isToday)
                Text(
                  _formatDate(date),
                  style: AppText.caption.copyWith(color: palette.inkMuted),
                )
              else
                TextButton(
                  onPressed: onBackToToday,
                  style: TextButton.styleFrom(
                    foregroundColor: palette.accentInk,
                  ),
                  child: const Text('Back to today'),
                ),
            ],
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'GROVE',
          style: theme.textTheme.labelLarge?.copyWith(
            letterSpacing: 1.4,
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 2),
        Row(
          children: [
            Expanded(
              child: Text(
                isToday
                    ? 'Today'
                    : '${shortWeekday(date.weekday)}, ${date.month}/${date.day}',
                style: AppText.title1.copyWith(color: theme.grove.ink),
              ),
            ),
            if (isToday)
              Text(_formatDate(date), style: theme.textTheme.bodyMedium)
            else
              TextButton(
                onPressed: onBackToToday,
                child: const Text('Back to today'),
              ),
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
    return '${weekdays[value.weekday - 1].substring(0, 3)}, ${months[value.month - 1].substring(0, 3)} ${value.day}';
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.actionLabel,
    this.trailingSubtitle,
    this.editorial = false,
    required this.onPressed,
  });

  final String title;
  final String actionLabel;
  final Widget? trailingSubtitle;
  final bool editorial;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: editorial
                    ? AppText.title2.copyWith(
                        color: EditorialPalette.of(context).ink,
                      )
                    : Theme.of(context).textTheme.titleLarge,
              ),
              ?trailingSubtitle,
            ],
          ),
        ),
        TextButton(
          onPressed: onPressed,
          style: TextButton.styleFrom(
            foregroundColor: editorial
                ? EditorialPalette.of(context).accentInk
                : Theme.of(context).appForest,
            padding: EdgeInsets.zero,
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
    required this.onStartTimer,
    super.key,
  });

  final String label;
  final VoidCallback onLog;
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
        action: FilledButton.icon(
          onPressed: onLog,
          icon: const Icon(Icons.add_rounded),
          label: const Text('Log entry'),
        ),
      ),
    );
  }
}
