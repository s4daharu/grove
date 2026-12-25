import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../models/work_entry.dart';
import '../theme/app_theme.dart';
import '../widgets/animated_count.dart';
import '../widgets/appear_in.dart';
import '../widgets/work_entry_editor.dart';
import '../widgets/work_entry_tile.dart';
import '../widgets/ui/grove_sliver_header.dart';
import '../widgets/ui/grove_sheet.dart';
import '../widgets/ui/action_tile.dart';
import '../widgets/ui/day_mix_bar.dart';

class TimelineScreen extends StatefulWidget {
  const TimelineScreen({
    required this.entries,
    required this.projects,
    this.weekStartsMonday = true,
    this.dayLabelNow,
    this.queryEntries,
    this.onAddEntry,
    required this.onEditEntry,
    required this.onDeleteEntry,
    super.key,
  });

  final List<WorkEntry> entries;
  final List<String> projects;
  final bool weekStartsMonday;
  final DateTime? dayLabelNow;
  final Future<List<WorkEntry>> Function({
    DateTime? from,
    DateTime? through,
    String? project,
    String? category,
    String? search,
  })?
  queryEntries;
  final ValueChanged<WorkEntry>? onAddEntry;
  final ValueChanged<WorkEntry> onEditEntry;
  final ValueChanged<WorkEntry> onDeleteEntry;

  @override
  State<TimelineScreen> createState() => TimelineScreenState();
}

class TimelineScreenState extends State<TimelineScreen> {
  // Keep the field and its input connection when the keyboard makes the
  // viewport too short to pin the header.
  final _searchHeaderKey = GlobalKey();
  late final TextEditingController _searchController;
  Timer? _searchDebounce;
  String _filter = 'All';
  String? _projectFilter;
  String _searchQuery = '';
  DateTimeRange? _dateRange;
  List<WorkEntry>? _queriedEntries;
  Object? _queryError;
  int _queryVersion = 0;
  List<WorkEntry>? _cachedSource;
  (String, String?, String, DateTimeRange?)? _cachedFilter;
  List<WorkEntry>? _cachedResults;
  List<WorkEntry>? _groupSource;
  List<_TimelineDay> _days = const [];

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
    _refreshQuery();
  }

  @override
  void didUpdateWidget(covariant TimelineScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.entries != widget.entries ||
        oldWidget.projects != widget.projects ||
        oldWidget.queryEntries != widget.queryEntries) {
      final project = _projectFilter;
      // Project names are the filter keys. If a workspace change removed
      // that name, keep the remaining filters but stop querying the old one.
      if (project != null && !widget.projects.contains(project)) {
        _projectFilter = null;
      }
      _queriedEntries = null;
      _queryError = null;
      _refreshQuery();
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void applyFilter({
    String? category,
    String? project,
    DateTime? from,
    DateTime? through,
  }) {
    _searchDebounce?.cancel();
    _searchController.clear();
    setState(() {
      _searchQuery = '';
      _filter = category ?? 'All';
      _projectFilter = project;
      _dateRange = from == null || through == null
          ? null
          : DateTimeRange(start: from, end: through);
      _queriedEntries = null;
      _queryError = null;
    });
    _refreshQuery();
  }

  List<WorkEntry> get _filteredEntries {
    if (_queriedEntries != null) return _queriedEntries!;
    final filter = (_filter, _projectFilter, _searchQuery, _dateRange);
    if (identical(widget.entries, _cachedSource) && filter == _cachedFilter) {
      return _cachedResults!;
    }
    final filtered = widget.entries.where((entry) {
      final matchesCategory = _filter == 'All' || entry.category == _filter;
      final query = _searchQuery.trim().toLowerCase();
      final matchesSearch =
          query.isEmpty ||
          entry.title.toLowerCase().contains(query) ||
          entry.project.toLowerCase().contains(query) ||
          entry.category.toLowerCase().contains(query) ||
          entry.note.toLowerCase().contains(query);
      final range = _dateRange;
      final day = calendarDate(entry.date);
      final matchesDate =
          range == null ||
          !day.isBefore(_dateOnly(range.start)) &&
              !day.isAfter(_dateOnly(range.end));
      final matchesProject =
          _projectFilter == null || entry.project == _projectFilter;
      return matchesCategory && matchesSearch && matchesDate && matchesProject;
    }).toList();
    filtered.sort((a, b) => b.date.compareTo(a.date));
    _cachedSource = widget.entries;
    _cachedFilter = filter;
    _cachedResults = filtered;
    return filtered;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final entries = _filteredEntries;
    final filterCount =
        (_filter == 'All' ? 0 : 1) +
        (_dateRange == null ? 0 : 1) +
        (_projectFilter == null ? 0 : 1);
    final hasSearch = _searchQuery.trim().isNotEmpty;
    final isNarrowed = filterCount > 0 || hasSearch;

    return SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: CustomScrollView(
            slivers: [
              GroveSliverHeader(
                title: 'Timeline',
                showWordmark: false,
                actions: [
                  if (entries.isNotEmpty)
                    Padding(
                      // The header insets its actions by 12, as icon buttons
                      // usually bring their own space.
                      padding: EdgeInsetsDirectional.only(
                        end: math.max(0, Space.gutter(context) - 12),
                      ),
                      child: IconButton(
                        style: _actionStyle(theme),
                        tooltip: 'Export CSV',
                        onPressed: () => _showExportOptions(context, entries),
                        icon: const Icon(Icons.download_outlined, size: 22),
                      ),
                    ),
                ],
                pinnedBottom: PreferredSize(
                  key: _searchHeaderKey,
                  preferredSize: Size.fromHeight(
                    64 * MediaQuery.textScalerOf(context).scale(1),
                  ),
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      Space.gutter(context),
                      4,
                      Space.gutter(context),
                      8,
                    ),
                    child: _searchBar(theme, filterCount),
                  ),
                ),
              ),
              SliverPadding(
                padding: EdgeInsets.symmetric(
                  horizontal: Space.gutter(context),
                ),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (isNarrowed) ...[
                        const SizedBox(height: Space.s2),
                        _narrowedSummary(theme, entries, filterCount),
                      ],
                      if (_queryError != null)
                        _QueryError(onRetry: _refreshQuery)
                      else if (entries.isEmpty)
                        _NoResults(
                          hasSearch: hasSearch,
                          hasDateRange: _dateRange != null,
                          hasOtherFilter:
                              _filter != 'All' || _projectFilter != null,
                        ),
                    ],
                  ),
                ),
              ),
              if (_queryError == null && entries.isNotEmpty)
                ..._buildGroupedEntries(context, entries),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 28 + MediaQuery.paddingOf(context).bottom,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  ButtonStyle _actionStyle(ThemeData theme) => IconButton.styleFrom(
    minimumSize: const Size.square(48),
    backgroundColor: theme.grove.surfaceRaised,
    foregroundColor: theme.grove.ink,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(Radii.md),
    ),
  );

  Widget _searchBar(ThemeData theme, int filterCount) {
    final g = theme.grove;
    final hasFilters = filterCount > 0;
    final fitsLabel =
        MediaQuery.sizeOf(context).width >=
        MediaQuery.textScalerOf(context).scale(300);
    final background = hasFilters ? g.brandSoft : g.surfaceRaised;
    final foreground = hasFilters ? g.onBrandSoft : g.ink;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(Radii.md),
    );
    return Row(
      children: [
        Expanded(
          child: TextField(
            key: const ValueKey('timeline-search'),
            controller: _searchController,
            onChanged: _onSearchChanged,
            decoration: InputDecoration(
              hintText: 'Search entries',
              filled: true,
              fillColor: g.surfaceRaised,
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(Radii.md),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(Radii.md),
                borderSide: BorderSide(color: g.brand, width: 2),
              ),
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _searchQuery.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () {
                        _searchController.clear();
                        _onSearchChanged('');
                      },
                    ),
            ),
          ),
        ),
        const SizedBox(width: Space.s2),
        Tooltip(
          message: 'Filters',
          child: Badge(
            isLabelVisible: hasFilters,
            backgroundColor: g.brandFill,
            textColor: g.onBrandFill,
            label: Text('$filterCount'),
            child: fitsLabel
                ? FilledButton(
                    onPressed: _showFilters,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      padding: const EdgeInsets.symmetric(horizontal: Space.s4),
                      backgroundColor: background,
                      foregroundColor: foreground,
                      shape: shape,
                    ),
                    child: const Text('Filter'),
                  )
                : IconButton(
                    style: IconButton.styleFrom(
                      minimumSize: const Size.square(48),
                      backgroundColor: background,
                      foregroundColor: foreground,
                      shape: shape,
                    ),
                    onPressed: _showFilters,
                    icon: const Icon(Icons.tune_rounded),
                  ),
          ),
        ),
      ],
    );
  }

  /// What the list is narrowed to, shown only while a filter or search is on.
  Widget _narrowedSummary(
    ThemeData theme,
    List<WorkEntry> entries,
    int filterCount,
  ) {
    final totalMinutes = entries.fold(0, (sum, entry) => sum + entry.minutes);
    final range = _dateRange;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (filterCount > 0)
          Wrap(
            spacing: Space.s2,
            runSpacing: Space.s1,
            children: [
              if (_filter != 'All')
                InputChip(
                  avatar: _CategorySwatch(_filter),
                  label: Text(_filter),
                  onDeleted: () => _applyUiFilters(
                    project: _projectFilter,
                    from: range?.start,
                    through: range?.end,
                  ),
                ),
              if (range != null)
                InputChip(
                  label: Text(_rangeLabel(range)),
                  onPressed: _selectDateRange,
                  onDeleted: () => _applyUiFilters(
                    category: _filter == 'All' ? null : _filter,
                    project: _projectFilter,
                  ),
                ),
              if (_projectFilter != null)
                InputChip(
                  label: Text(
                    _projectFilter!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onDeleted: () => _applyUiFilters(
                    category: _filter == 'All' ? null : _filter,
                    from: range?.start,
                    through: range?.end,
                  ),
                ),
            ],
          ),
        if (filterCount > 0) const SizedBox(height: Space.s1),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Wrap(
              spacing: Space.s3,
              children: [
                Text(
                  entries.isEmpty ? 'No entries' : _entryCount(entries.length),
                  style: theme.textTheme.labelLarge,
                ),
                if (entries.isNotEmpty)
                  AnimatedCount(
                    value: totalMinutes,
                    format: (value) =>
                        '${formatDuration(Duration(minutes: value.round()))} total',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: theme.grove.brand,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
              ],
            ),
            TextButton.icon(
              onPressed: () {
                HapticFeedback.selectionClick();
                _clearFilters();
              },
              icon: const Icon(Icons.filter_alt_off_outlined, size: 16),
              label: const Text('Clear all'),
            ),
          ],
        ),
      ],
    );
  }

  static String _entryCount(int count) =>
      '$count ${count == 1 ? 'entry' : 'entries'}';

  DateTime get _now => widget.dayLabelNow ?? DateTime.now();

  List<Widget> _buildGroupedEntries(
    BuildContext context,
    List<WorkEntry> entries,
  ) {
    if (!identical(_groupSource, entries)) {
      _groupSource = entries;
      _days = _TimelineDay.group(entries);
    }
    final longestDay = _days
        .map((day) => day.total)
        .reduce((a, b) => a > b ? a : b);
    final gutter = EdgeInsets.symmetric(horizontal: Space.gutter(context));
    return [
      for (final day in _days)
        SliverMainAxisGroup(
          slivers: [
            _DayHeader(day: day.date, now: _now, totalMinutes: day.minutes),
            SliverPadding(
              padding: gutter,
              sliver: SliverToBoxAdapter(
                child: DayMixBar(
                  timeByCategory: day.timeByCategory,
                  longestDay: longestDay,
                ),
              ),
            ),
            SliverPadding(
              padding: gutter.copyWith(top: Space.s1, bottom: Space.s3),
              sliver: SliverList.builder(
                itemCount: day.entries.length,
                itemBuilder: (context, i) {
                  final entry = day.entries[i];
                  return AppearIn(
                    key: ValueKey('timeline-entry-${entry.id}'),
                    child: WorkEntryTile(
                      entry: entry,
                      onTap: () => showEntryDetailSheet(
                        context,
                        entry: entry,
                        dayLabelNow: widget.dayLabelNow,
                        onEdit: () => _editEntry(context, entry),
                        onDuplicate: () => _duplicateEntry(context, entry),
                        onDelete: () => _deleteEntry(entry),
                      ),
                      onEdit: () => _editEntry(context, entry),
                      onDelete: () => _deleteEntry(entry),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
    ];
  }

  Future<void> _editEntry(BuildContext context, WorkEntry entry) async {
    final updated = await showWorkEntryEditorSheet(
      context: context,
      backgroundColor: Theme.of(context).appSurface,
      builder: (_) => WorkEntryEditor(entry: entry, projects: widget.projects),
    );
    if (!context.mounted || updated == null) return;
    widget.onEditEntry(updated);
  }

  Future<void> _showFilters() async {
    var category = _filter;
    var project = _projectFilter;
    var range = _dateRange;
    final presets = _datePresets;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => GroveSheet(
          title: 'Filters',
          actions: Row(
            children: [
              TextButton(
                onPressed: () {
                  _clearFilters();
                  Navigator.pop(context);
                },
                child: const Text('Reset'),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: () {
                    _applyUiFilters(
                      category: category == 'All' ? null : category,
                      project: project,
                      from: range?.start,
                      through: range?.end,
                    );
                    Navigator.pop(context);
                  },
                  child: Text(_filterActionLabel(category, project, range)),
                ),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Category', style: Theme.of(context).textTheme.titleMedium),
              Wrap(
                spacing: 8,
                children: [
                  for (final name in ['All', ...workCategories])
                    ChoiceChip(
                      showCheckmark: false,
                      avatar: category == name
                          ? const Icon(Icons.check, size: 16)
                          : name == 'All'
                          ? null
                          : _CategorySwatch(name),
                      label: Text(name),
                      selected: category == name,
                      onSelected: (_) => update(() => category = name),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Text('Project', style: Theme.of(context).textTheme.titleMedium),
              LayoutBuilder(
                builder: (context, constraints) {
                  const padding = EdgeInsets.all(8);
                  const labelPadding = EdgeInsets.symmetric(horizontal: 4);
                  const checkSize = 16.0;
                  return Wrap(
                    spacing: 8,
                    children: [
                      for (final name in [null, ...widget.projects])
                        ChoiceChip(
                          // RawChip measures the label before reserving room
                          // for its checkmark; reserve that room in both passes.
                          padding: padding,
                          labelPadding: labelPadding,
                          showCheckmark: false,
                          avatar: project == name
                              ? const Icon(Icons.check, size: checkSize)
                              : null,
                          avatarBoxConstraints: const BoxConstraints.tightFor(
                            width: checkSize,
                            height: checkSize,
                          ),
                          label: ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth:
                                  (constraints.maxWidth -
                                          padding.horizontal -
                                          labelPadding.horizontal -
                                          checkSize)
                                      .clamp(0.0, double.infinity),
                            ),
                            child: Builder(
                              builder: (context) => DefaultTextStyle(
                                // Keep the chip's colors, not its single line.
                                style: DefaultTextStyle.of(context).style,
                                child: Text(name ?? 'All projects'),
                              ),
                            ),
                          ),
                          selected: project == name,
                          onSelected: (_) => update(() => project = name),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),
              Text('Date', style: Theme.of(context).textTheme.titleMedium),
              Wrap(
                spacing: 8,
                children: [
                  for (final (label, preset) in presets)
                    ChoiceChip(
                      label: Text(label),
                      selected: range == preset,
                      onSelected: (_) => update(() => range = preset),
                    ),
                  ChoiceChip(
                    label: Text(
                      presets.any((preset) => preset.$2 == range)
                          ? 'Custom…'
                          : _rangeLabel(range!),
                    ),
                    selected: !presets.any((preset) => preset.$2 == range),
                    onSelected: (_) async {
                      final selected = await showDateRangePicker(
                        context: context,
                        firstDate: DateTime(2020),
                        lastDate: DateTime.now(),
                        initialDateRange: range,
                      );
                      if (context.mounted && selected != null) {
                        update(() => range = selected);
                      }
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<(String, DateTimeRange?)> get _datePresets {
    final today = calendarDate(DateTime.now());
    DateTimeRange since(DateTime start) =>
        DateTimeRange(start: start, end: today);
    return [
      ('Any date', null),
      ('Today', since(today)),
      (
        'This week',
        since(weekStartFor(today, monday: widget.weekStartsMonday)),
      ),
      ('Last 7 days', since(DateTime(today.year, today.month, today.day - 6))),
      ('This month', since(DateTime(today.year, today.month))),
    ];
  }

  void _applyUiFilters({
    String? category,
    String? project,
    DateTime? from,
    DateTime? through,
  }) {
    _searchDebounce?.cancel();
    setState(() {
      _searchQuery = _searchController.text;
      _filter = category ?? 'All';
      _projectFilter = project;
      _dateRange = from == null || through == null
          ? null
          : DateTimeRange(start: from, end: through);
      _queriedEntries = null;
      _queryError = null;
    });
    _refreshQuery();
  }

  String _filterActionLabel(
    String category,
    String? project,
    DateTimeRange? range,
  ) {
    final count = _countFilterResults(category, project, range);
    return 'Show ${_entryCount(count)}';
  }

  int _countFilterResults(
    String category,
    String? project,
    DateTimeRange? range,
  ) => widget.entries.where((entry) {
    final day = calendarDate(entry.date);
    final query = _searchController.text.trim().toLowerCase();
    final matchesSearch =
        query.isEmpty ||
        [
          entry.title,
          entry.project,
          entry.category,
          entry.note,
        ].any((value) => value.toLowerCase().contains(query));
    return (category == 'All' || category == entry.category) &&
        matchesSearch &&
        (project == null || project == entry.project) &&
        (range == null ||
            !day.isBefore(calendarDate(range.start)) &&
                !day.isAfter(calendarDate(range.end)));
  }).length;

  Future<void> _duplicateEntry(BuildContext context, WorkEntry entry) async {
    final duplicated = await showWorkEntryEditorSheet(
      context: context,
      backgroundColor: Theme.of(context).appSurface,
      builder: (_) => WorkEntryEditor(
        entry: entry,
        initialDate: calendarDate(DateTime.now()),
        projects: widget.projects,
        isDuplicate: true,
      ),
    );
    if (!context.mounted || duplicated == null) return;
    widget.onAddEntry?.call(duplicated);
  }

  Future<void> _deleteEntry(WorkEntry entry) async {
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
    if (mounted && confirmed == true) widget.onDeleteEntry(entry);
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      setState(() {
        _searchQuery = value;
        _queriedEntries = null;
        _queryError = null;
      });
      _refreshQuery();
    });
  }

  void _refreshQuery() {
    final version = ++_queryVersion;
    final queryEntries = widget.queryEntries;
    if (queryEntries == null) return;
    queryEntries(
          from: _dateRange?.start,
          through: _dateRange?.end,
          project: _projectFilter,
          category: _filter == 'All' ? null : _filter,
          search: _searchQuery,
        )
        .then((entries) {
          if (!mounted || version != _queryVersion) return;
          setState(() {
            _queriedEntries = entries;
            _queryError = null;
          });
        })
        .catchError((error) {
          if (!mounted || version != _queryVersion) return;
          setState(() => _queryError = error);
        });
  }

  void _clearFilters() {
    _searchDebounce?.cancel();
    _searchController.clear();
    setState(() {
      _searchQuery = '';
      _filter = 'All';
      _projectFilter = null;
      _dateRange = null;
      _queriedEntries = null;
      _queryError = null;
    });
    _refreshQuery();
  }

  Future<void> _selectDateRange() async {
    final selected = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      initialDateRange: _dateRange,
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: Theme.of(
            context,
          ).colorScheme.copyWith(primary: Theme.of(context).appForest),
        ),
        child: child!,
      ),
    );
    if (!mounted || selected == null) return;
    setState(() {
      _dateRange = selected;
      _queriedEntries = null;
      _queryError = null;
    });
    _refreshQuery();
  }

  String _rangeLabel(DateTimeRange range) {
    String dayLabel(DateTime day) => day.year == _now.year
        ? '${shortMonth(day.month)} ${day.day}'
        : '${shortMonth(day.month)} ${day.day}, ${day.year}';
    final isSingleDay = calendarDate(range.start) == calendarDate(range.end);
    if (!isSingleDay) {
      return '${dayLabel(range.start)} – ${dayLabel(range.end)}';
    }
    final relative = shortDayLabel(range.start, now: _now);
    final isNamedDay = relative == 'Today' || relative == 'Yesterday';
    return isNamedDay ? relative : dayLabel(range.start);
  }

  DateTime _dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  String _generateCsv(List<WorkEntry> entries) {
    final rows = [
      'Date,Title,Project,Category,Minutes,Note',
      ...entries.map(
        (entry) => [
          _csvValue(_formatDate(entry.date)),
          _csvValue(entry.title),
          _csvValue(entry.project),
          _csvValue(entry.category),
          '${entry.minutes}',
          _csvValue(entry.note),
        ].join(','),
      ),
    ];
    return rows.join('\n');
  }

  String _csvValue(String value) {
    final escaped = value
        .replaceAll('"', '""')
        .replaceAll('\r\n', ' ')
        .replaceAll('\n', ' ');
    return '"$escaped"';
  }

  String _formatDate(DateTime value) =>
      '${value.year}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';

  Future<void> _showExportOptions(
    BuildContext context,
    List<WorkEntry> entries,
  ) async {
    final csvContent = _generateCsv(entries);
    final count = entries.length;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => GroveSheet(
        scrollHeader: true,
        title: 'Export Timeline CSV',
        subtitle:
            'Exporting $count ${count == 1 ? 'entry' : 'entries'} based on current filters.',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ActionTile(
              icon: Icons.ios_share_outlined,
              title: 'Share CSV file',
              subtitle: 'Send to another app or contact',
              onTap: () async {
                Navigator.pop(sheetContext);
                await SharePlus.instance.share(
                  ShareParams(
                    title: 'Grove Timeline Export',
                    files: [
                      XFile.fromData(
                        Uint8List.fromList(utf8.encode(csvContent)),
                        name: 'grove_timeline.csv',
                        mimeType: 'text/csv',
                      ),
                    ],
                    fileNameOverrides: const ['grove_timeline.csv'],
                  ),
                );
              },
            ),
            ActionTile(
              icon: Icons.save_alt_outlined,
              title: 'Save CSV file to device',
              subtitle: 'Save as a .csv file',
              onTap: () async {
                Navigator.pop(sheetContext);
                final path = await FilePicker.platform.saveFile(
                  fileName: 'grove_timeline.csv',
                  type: FileType.custom,
                  allowedExtensions: ['csv'],
                  bytes: Uint8List.fromList(utf8.encode(csvContent)),
                );
                if (path != null && context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('CSV file saved')),
                  );
                }
              },
            ),
            ActionTile(
              icon: Icons.copy_rounded,
              title: 'Copy CSV to clipboard',
              subtitle: 'Copy raw CSV data as text',
              onTap: () async {
                Navigator.pop(sheetContext);
                await Clipboard.setData(ClipboardData(text: csvContent));
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('CSV copied to clipboard')),
                  );
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _CategorySwatch extends StatelessWidget {
  const _CategorySwatch(this.category);

  final String category;

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      width: 9,
      height: 14,
      decoration: BoxDecoration(
        color: Theme.of(context).grove.category(category).solid,
        borderRadius: BorderRadius.circular(3),
      ),
    ),
  );
}

/// One day of the list, with its time summed once per result set.
class _TimelineDay {
  _TimelineDay(this.date);

  final DateTime date;
  final List<WorkEntry> entries = [];
  final Map<String, Duration> timeByCategory = {};
  int minutes = 0;

  Duration get total =>
      timeByCategory.values.fold(Duration.zero, (sum, time) => sum + time);

  /// Newest day first, keeping the order of the entries within each day.
  static List<_TimelineDay> group(List<WorkEntry> entries) {
    final days = <DateTime, _TimelineDay>{};
    for (final entry in entries) {
      final date = calendarDate(entry.date);
      final day = days.putIfAbsent(date, () => _TimelineDay(date));
      day.entries.add(entry);
      day.minutes += entry.minutes;
      day.timeByCategory.update(
        entry.category,
        (time) => time + entry.duration,
        ifAbsent: () => entry.duration,
      );
    }
    return days.values.toList()..sort((a, b) => b.date.compareTo(a.date));
  }
}

/// Measure date dividers in flow: a day or its total can wrap at large
/// text sizes. Pin compact dividers only when room remains below search.
class _DayHeader extends StatelessWidget {
  const _DayHeader({
    required this.day,
    required this.now,
    required this.totalMinutes,
  });

  final DateTime day;
  final DateTime now;
  final int totalMinutes;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final relative = shortDayLabel(day, now: now);
    final isNamedDay = relative == 'Today' || relative == 'Yesterday';
    final date =
        '${shortWeekday(day.weekday)}, ${shortMonth(day.month)} ${day.day}'
        '${now.year == day.year ? '' : ', ${day.year}'}';
    final title = Semantics(
      header: true,
      child: Text(
        isNamedDay ? relative : date,
        semanticsLabel: isNamedDay ? '$relative, $date' : date,
        style: AppText.ledgerSection.copyWith(
          fontSize: 22,
          color: theme.grove.ink,
        ),
      ),
    );
    final duration = Text(
      formatDuration(Duration(minutes: totalMinutes)),
      textAlign: TextAlign.end,
      style: theme.textTheme.labelLarge?.copyWith(
        color: theme.grove.ink,
        fontWeight: FontWeight.bold,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
    final gutter = Space.gutter(context);
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final stacked = constraints.crossAxisExtent - gutter * 2 < 275 * scale;
        final header = ColoredBox(
          color: theme.grove.canvas,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: gutter),
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              alignment: AlignmentDirectional.centerStart,
              padding: const EdgeInsets.symmetric(vertical: Space.s2),
              child: stacked
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [title, if (totalMinutes > 0) duration],
                    )
                  : Row(
                      children: [
                        Expanded(flex: 2, child: title),
                        if (totalMinutes > 0) ...[
                          const SizedBox(width: Space.s2),
                          Flexible(
                            child: Align(
                              alignment: AlignmentDirectional.centerEnd,
                              child: duration,
                            ),
                          ),
                        ],
                      ],
                    ),
            ),
          ),
        );
        if (stacked || constraints.viewportMainAxisExtent < 240 * scale) {
          return SliverToBoxAdapter(child: header);
        }
        return PinnedHeaderSliver(child: header);
      },
    );
  }
}

class _NoResults extends StatelessWidget {
  const _NoResults({
    required this.hasSearch,
    required this.hasDateRange,
    required this.hasOtherFilter,
  });

  final bool hasSearch;
  final bool hasDateRange;
  final bool hasOtherFilter;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isFiltered = hasSearch || hasDateRange || hasOtherFilter;
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: theme.appSurface,
        borderRadius: BorderRadius.circular(Radii.md),
        border: Border.all(color: theme.appLine),
      ),
      child: Column(
        children: [
          Icon(
            isFiltered ? Icons.search_off_rounded : Icons.view_agenda_outlined,
            color: theme.appForest,
            size: 32,
          ),
          const SizedBox(height: 10),
          Text(
            isFiltered ? 'No matching entries' : 'Nothing logged yet',
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(
            _description,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }

  String get _description {
    if (hasSearch && hasDateRange) {
      return 'Try a different search or widen the date range.';
    }
    if (hasSearch) return 'Try a different search term.';
    if (hasDateRange) return 'Try a wider date range.';
    if (hasOtherFilter) return 'Remove a filter to see more of your work.';
    return 'Log your first entry to start building a work history.';
  }
}

class _QueryError extends StatelessWidget {
  const _QueryError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: theme.appSurface,
        borderRadius: BorderRadius.circular(Radii.md),
        border: Border.all(color: theme.appLine),
      ),
      child: Column(
        children: [
          Icon(Icons.storage_outlined, color: theme.appForest, size: 32),
          const SizedBox(height: 10),
          Text(
            'Entries could not be loaded',
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: onRetry, child: const Text('Try again')),
        ],
      ),
    );
  }
}
