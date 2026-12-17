import 'dart:async';
import 'dart:convert';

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
  Map<DateTime, List<WorkEntry>> _groups = {};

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
    final showLabels =
        MediaQuery.sizeOf(context).width >= 350 &&
        MediaQuery.textScalerOf(context).scale(16) <= 17.6;
    final activeFilterCount =
        (_filter == 'All' ? 0 : 1) +
        (_dateRange == null ? 0 : 1) +
        (_projectFilter == null ? 0 : 1) +
        (_searchQuery.trim().isEmpty ? 0 : 1);
    final totalMinutes = entries.fold(0, (sum, entry) => sum + entry.minutes);

    return SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: CustomScrollView(
            slivers: [
              GroveSliverHeader(
                title: 'Timeline',
                actions: [
                  if (entries.isNotEmpty && showLabels)
                    Tooltip(
                      message: 'Export CSV',
                      child: TextButton.icon(
                        onPressed: () => _showExportOptions(context, entries),
                        icon: const Icon(Icons.download_outlined, size: 20),
                        label: const Text('Export'),
                      ),
                    )
                  else if (entries.isNotEmpty)
                    IconButton.outlined(
                      style: _actionStyle(theme),
                      tooltip: 'Export CSV',
                      onPressed: () => _showExportOptions(context, entries),
                      icon: const Icon(Icons.download_outlined),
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
                    child: _searchBar(activeFilterCount, showLabels),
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
                      const SizedBox(height: 12),
                      _FilterRail(
                        categories: ['All', ...workCategories],
                        selectedCategory: _filter,
                        onCategorySelected: (filter) {
                          setState(() {
                            _filter = filter;
                            _queriedEntries = null;
                            _queryError = null;
                          });
                          _refreshQuery();
                        },
                        projects: widget.projects,
                        selectedProject: _projectFilter,
                        onProjectSelected: (project) {
                          setState(() {
                            _projectFilter = project;
                            _queriedEntries = null;
                            _queryError = null;
                          });
                          _refreshQuery();
                        },
                      ),
                      const SizedBox(height: 14),
                      if (_filter != 'All' ||
                          _dateRange != null ||
                          _projectFilter != null)
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            if (_filter != 'All')
                              InputChip(
                                label: Text(_filter),
                                onDeleted: () => _applyUiFilters(
                                  project: _projectFilter,
                                  from: _dateRange?.start,
                                  through: _dateRange?.end,
                                ),
                              ),
                            if (_dateRange != null)
                              _DateFilterChip(
                                label: _dateRangeLabel,
                                active: true,
                                onPressed: _selectDateRange,
                                onClear: _clearDateRange,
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
                                  from: _dateRange?.start,
                                  through: _dateRange?.end,
                                ),
                              ),
                          ],
                        ),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              entries.isEmpty
                                  ? 'No entries'
                                  : '${entries.length} '
                                        '${entries.length == 1 ? 'entry' : 'entries'}',
                              style: theme.textTheme.labelLarge,
                            ),
                          ),
                          if (entries.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            Flexible(
                              child: Align(
                                alignment: AlignmentDirectional.centerEnd,
                                child: AnimatedCount(
                                  value: totalMinutes,
                                  format: (value) =>
                                      '${formatDuration(Duration(minutes: value.round()))} total',
                                  style: theme.textTheme.labelLarge?.copyWith(
                                    color: theme.grove.brand,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (_queryError == null && activeFilterCount > 0)
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: TextButton.icon(
                            onPressed: () {
                              HapticFeedback.selectionClick();
                              _clearFilters();
                            },
                            icon: const Icon(
                              Icons.filter_alt_off_outlined,
                              size: 16,
                            ),
                            label: const Text('Clear all'),
                          ),
                        ),
                      const SizedBox(height: 12),
                      Divider(height: 1, color: theme.grove.hairline),
                      if (_queryError != null)
                        _QueryError(onRetry: _refreshQuery)
                      else if (entries.isEmpty)
                        _NoResults(
                          hasSearch: _searchQuery.trim().isNotEmpty,
                          hasDateRange: _dateRange != null,
                          hasCategoryFilter: _filter != 'All',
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
    backgroundColor: theme.grove.surface,
    foregroundColor: theme.grove.ink,
    side: BorderSide(color: theme.grove.outline),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(Radii.md),
    ),
  );

  Widget _searchBar(int activeFilterCount, bool showLabels) => Row(
    children: [
      Expanded(
        child: TextField(
          key: const ValueKey('timeline-search'),
          controller: _searchController,
          onChanged: _onSearchChanged,
          decoration: InputDecoration(
            hintText: 'Search entries',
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
      const SizedBox(width: 8),
      Tooltip(
        message: 'Filters',
        child: Badge(
          isLabelVisible: activeFilterCount > 0,
          label: Text('$activeFilterCount'),
          child: showLabels
              ? FilledButton.tonalIcon(
                  onPressed: _showFilters,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    backgroundColor: Theme.of(context).grove.brandSoft,
                    foregroundColor: Theme.of(context).grove.onBrandSoft,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(Radii.sm),
                    ),
                  ),
                  icon: const Icon(Icons.tune_rounded, size: 18),
                  label: const Text('Filters'),
                )
              : IconButton.outlined(
                  style: _actionStyle(Theme.of(context)),
                  onPressed: _showFilters,
                  icon: const Icon(Icons.tune_rounded),
                ),
        ),
      ),
    ],
  );

  List<Widget> _buildGroupedEntries(
    BuildContext context,
    List<WorkEntry> entries,
  ) {
    final widgets = <Widget>[];
    if (!identical(_groupSource, entries)) {
      _groupSource = entries;
      _groups = {};
      for (final entry in entries) {
        final day = calendarDate(entry.date);
        _groups.putIfAbsent(day, () => []).add(entry);
      }
    }
    final groups = _groups;
    final days = groups.keys.toList()..sort((a, b) => b.compareTo(a));
    for (final day in days) {
      final dayEntries = groups[day]!;
      final totalMinutes = dayEntries.fold(
        0,
        (sum, entry) => sum + entry.minutes,
      );
      widgets.add(
        SliverMainAxisGroup(
          slivers: [
            _DayHeader(
              day: day,
              now: widget.dayLabelNow,
              totalMinutes: totalMinutes,
            ),
            SliverPadding(
              padding: EdgeInsets.symmetric(horizontal: Space.gutter(context)),
              sliver: SliverList.builder(
                itemCount: dayEntries.length,
                itemBuilder: (context, i) {
                  final entry = dayEntries[i];
                  return AppearIn(
                    key: ValueKey('timeline-entry-${entry.id}'),
                    child: WorkEntryTile(
                      entry: entry,
                      showDate: false,
                      showTimelineNode: true,
                      isFirstInGroup: i == 0,
                      isLastInGroup: i == dayEntries.length - 1,
                      onTap: () => showEntryDetailSheet(
                        context,
                        entry: entry,
                        onEdit: () => _editEntry(context, entry),
                        onDuplicate: () => _duplicateEntry(context, entry),
                        onDelete: () => _deleteEntry(entry),
                      ),
                      onEdit: () => _editEntry(context, entry),
                      onDuplicate: () => _duplicateEntry(context, entry),
                      onDelete: () => _deleteEntry(entry),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      );
    }
    return widgets;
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
                  for (final label in [
                    'Any date',
                    'Today',
                    'This week',
                    'Last 7 days',
                    'This month',
                  ])
                    ActionChip(
                      label: Text(label),
                      onPressed: () {
                        final today = calendarDate(DateTime.now());
                        update(
                          () => range = switch (label) {
                            'Today' => DateTimeRange(start: today, end: today),
                            'This week' => DateTimeRange(
                              start: weekStartFor(
                                today,
                                monday: widget.weekStartsMonday,
                              ),
                              end: today,
                            ),
                            'Last 7 days' => DateTimeRange(
                              start: DateTime(
                                today.year,
                                today.month,
                                today.day - 6,
                              ),
                              end: today,
                            ),
                            'This month' => DateTimeRange(
                              start: DateTime(today.year, today.month),
                              end: today,
                            ),
                            _ => null,
                          },
                        );
                      },
                    ),
                  ActionChip(
                    label: const Text('Custom…'),
                    onPressed: () async {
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
              if (range != null)
                Text('${_shortDate(range!.start)} – ${_shortDate(range!.end)}'),
            ],
          ),
        ),
      ),
    );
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
    return 'Show $count ${count == 1 ? 'entry' : 'entries'}';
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

  void _clearDateRange() {
    setState(() {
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

  String get _dateRangeLabel {
    final range = _dateRange;
    if (range == null) return 'Any date';
    return '${_shortDate(range.start)} - ${_shortDate(range.end)}';
  }

  DateTime _dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  String _shortDate(DateTime value) =>
      '${value.month}/${value.day}/${value.year}';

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

class _DateFilterChip extends StatelessWidget {
  const _DateFilterChip({
    required this.label,
    required this.active,
    required this.onPressed,
    required this.onClear,
  });

  final String label;
  final bool active;
  final VoidCallback onPressed;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final foreground = theme.grove.brand;
    return InputChip(
      avatar: Icon(Icons.date_range_outlined, size: 17, color: foreground),
      label: Text(label),
      selected: active,
      onPressed: () {
        HapticFeedback.selectionClick();
        onPressed();
      },
      onDeleted: active
          ? () {
              HapticFeedback.selectionClick();
              onClear();
            }
          : null,
      deleteIcon: active
          ? Icon(Icons.close_rounded, size: 16, color: foreground)
          : null,
      showCheckmark: false,
      backgroundColor: theme.appSurface,
      selectedColor: theme.grove.brandSoft,
      side: BorderSide(color: active ? foreground : theme.grove.outline),
      labelStyle: TextStyle(
        color: active ? foreground : theme.grove.ink,
        fontWeight: FontWeight.w600,
        fontSize: 13,
      ),
      visualDensity: VisualDensity.compact,
    );
  }
}

class _FilterRail extends StatelessWidget {
  const _FilterRail({
    required this.categories,
    required this.selectedCategory,
    required this.onCategorySelected,
    required this.projects,
    required this.selectedProject,
    required this.onProjectSelected,
  });

  final List<String> categories;
  final String selectedCategory;
  final ValueChanged<String> onCategorySelected;
  final List<String> projects;
  final String? selectedProject;
  final ValueChanged<String?> onProjectSelected;

  @override
  Widget build(BuildContext context) {
    final g = Theme.of(context).grove;
    final current = selectedCategory == 'All'
        ? 'All categories'
        : selectedCategory;
    return LayoutBuilder(
      builder: (context, constraints) {
        final stacked =
            constraints.maxWidth < MediaQuery.textScalerOf(context).scale(285);
        final width = stacked
            ? constraints.maxWidth
            : (constraints.maxWidth - Space.s2) / 2;
        return Wrap(
          spacing: Space.s2,
          runSpacing: Space.s2,
          children: [
            SizedBox(
              width: width,
              child: PopupMenuButton<String>(
                tooltip: 'Filter by category',
                initialValue: selectedCategory,
                onSelected: (value) {
                  HapticFeedback.selectionClick();
                  onCategorySelected(value);
                },
                itemBuilder: (context) => [
                  for (final category in categories)
                    PopupMenuItem(
                      value: category,
                      child: Text(
                        category == 'All' ? 'All categories' : category,
                      ),
                    ),
                ],
                child: Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: g.brandSoft,
                    borderRadius: BorderRadius.circular(Radii.sm),
                    border: Border.all(color: g.selectionOutline),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          current,
                          style: AppText.label.copyWith(
                            color: g.onBrandSoft,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.expand_more_rounded,
                        size: 18,
                        color: g.onBrandSoft,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (projects.isNotEmpty)
              SizedBox(
                width: width.clamp(0.0, 248.0),
                child: _ProjectFilterChip(
                  projects: projects,
                  selected: selectedProject,
                  onSelected: onProjectSelected,
                ),
              ),
          ],
        );
      },
    );
  }
}

class _ProjectFilterChip extends StatelessWidget {
  const _ProjectFilterChip({
    required this.projects,
    required this.selected,
    required this.onSelected,
  });

  final List<String> projects;
  final String? selected;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final active = selected != null && projects.contains(selected);
    final foreground = active ? theme.grove.brand : theme.grove.ink;
    final selectedStyle = TextStyle(
      color: foreground,
      fontWeight: FontWeight.w600,
      fontSize: 13,
    );
    final itemStyle = TextStyle(
      color: theme.appInk,
      fontWeight: FontWeight.w600,
      fontSize: 13,
    );
    Text label(String name, TextStyle style) =>
        Text(name, style: style, maxLines: 1, overflow: TextOverflow.ellipsis);
    Widget selectedLabel(String name) => Align(
      alignment: AlignmentDirectional.centerStart,
      child: label(name, selectedStyle),
    );
    return Container(
      constraints: const BoxConstraints(maxWidth: 226, minHeight: 48),
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: active ? theme.grove.brandSoft : theme.grove.surface,
        borderRadius: BorderRadius.circular(Radii.md),
        border: Border.all(color: active ? foreground : theme.grove.outline),
      ),
      child: DropdownButton<String?>(
        value: active ? selected : null,
        isExpanded: true,
        hint: selectedLabel('All projects'),
        items: [
          DropdownMenuItem<String?>(
            value: null,
            child: label('All projects', itemStyle),
          ),
          ...projects.map(
            (project) => DropdownMenuItem<String?>(
              value: project,
              child: label(project, itemStyle),
            ),
          ),
        ],
        selectedItemBuilder: (context) => [
          selectedLabel('All projects'),
          ...projects.map(selectedLabel),
        ],
        onChanged: (value) {
          HapticFeedback.selectionClick();
          onSelected(value);
        },
        underline: const SizedBox.shrink(),
        borderRadius: BorderRadius.circular(Radii.sm),
        dropdownColor: theme.appSurface,
        icon: Icon(Icons.arrow_drop_down, size: 18, color: foreground),
      ),
    );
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
  final DateTime? now;
  final int totalMinutes;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final today = now ?? DateTime.now();
    final relative = shortDayLabel(day, now: today);
    final label =
        '${shortWeekday(day.weekday)}, ${shortMonth(day.month)} ${day.day}'
        '${today.year == day.year ? '' : ', ${day.year}'}';
    final title = Semantics(
      header: true,
      child: Text(
        label,
        semanticsLabel: relative == 'Today' || relative == 'Yesterday'
            ? '$relative, $label'
            : label,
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
              padding: const EdgeInsets.symmetric(vertical: Space.s2),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: theme.grove.hairline)),
              ),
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
    required this.hasCategoryFilter,
  });

  final bool hasSearch;
  final bool hasDateRange;
  final bool hasCategoryFilter;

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
          Icon(Icons.filter_alt_off_outlined, color: theme.appForest, size: 32),
          const SizedBox(height: 10),
          Text('No matching entries', style: theme.textTheme.titleMedium),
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
    if (hasCategoryFilter) {
      return 'Try another category to see more of your work.';
    }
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
