import 'dart:async';
import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../models/work_entry.dart';
import '../theme/app_theme.dart';
import '../widgets/work_entry_editor.dart';
import '../widgets/work_entry_tile.dart';

class TimelineScreen extends StatefulWidget {
  const TimelineScreen({
    required this.entries,
    required this.projects,
    this.queryEntries,
    this.onAddEntry,
    required this.onEditEntry,
    required this.onDeleteEntry,
    super.key,
  });

  final List<WorkEntry> entries;
  final List<String> projects;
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
  late final TextEditingController _searchController;
  Timer? _searchDebounce;
  String _filter = 'All';
  String? _projectFilter;
  String _searchQuery = '';
  DateTimeRange? _dateRange;
  List<WorkEntry>? _queriedEntries;
  Object? _queryError;
  int _queryVersion = 0;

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
    return filtered;
  }

  @override
  Widget build(BuildContext context) {
    final entries = _filteredEntries;
    final activeFilterCount =
        (_filter == 'All' ? 0 : 1) +
        (_dateRange == null ? 0 : 1) +
        (_projectFilter == null ? 0 : 1) +
        (_searchQuery.trim().isEmpty ? 0 : 1);

    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 780),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Timeline',
                          style: Theme.of(context).textTheme.displaySmall,
                        ),
                        const SizedBox(height: 5),
                        Text(
                          'A record of the work you have moved forward.',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                  if (entries.isNotEmpty)
                    IconButton.outlined(
                      tooltip: 'Export CSV',
                      onPressed: () => _showExportOptions(context, entries),
                      icon: const Icon(Icons.download_outlined, size: 20),
                    ),
                ],
              ),
              const SizedBox(height: 22),
              TextField(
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
                          onPressed: () {
                            _searchController.clear();
                            setState(() {
                              _searchQuery = '';
                              _queriedEntries = null;
                              _queryError = null;
                            });
                            _refreshQuery();
                          },
                          icon: const Icon(Icons.close_rounded),
                        ),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (widget.projects.length > 1)
                    DropdownButton<String?>(
                      value: _projectFilter,
                      hint: const Text('All projects'),
                      underline: const SizedBox.shrink(),
                      borderRadius: BorderRadius.circular(14),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('All projects'),
                        ),
                        ...widget.projects.map(
                          (project) => DropdownMenuItem<String?>(
                            value: project,
                            child: Text(project),
                          ),
                        ),
                      ],
                      onChanged: (value) {
                        setState(() {
                          _projectFilter = value;
                          _queriedEntries = null;
                          _queryError = null;
                        });
                        _refreshQuery();
                      },
                    ),
                  OutlinedButton.icon(
                    onPressed: _selectDateRange,
                    icon: const Icon(Icons.date_range_outlined, size: 18),
                    label: Text(_dateRangeLabel),
                  ),
                  if (_dateRange != null) ...[
                    TextButton(
                      onPressed: () {
                        setState(() {
                          _dateRange = null;
                          _queriedEntries = null;
                          _queryError = null;
                        });
                        _refreshQuery();
                      },
                      child: const Text('Clear'),
                    ),
                  ],
                  if (activeFilterCount > 0)
                    TextButton.icon(
                      onPressed: _clearFilters,
                      icon: const Icon(Icons.filter_alt_off_outlined, size: 18),
                      label: Text('Clear filters ($activeFilterCount)'),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children:
                      ['All', ...workCategories]
                          .map(
                            (filter) => Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                label: Text(filter),
                                selected: _filter == filter,
                                onSelected: (_) {
                                  setState(() {
                                    _filter = filter;
                                    _queriedEntries = null;
                                    _queryError = null;
                                  });
                                  _refreshQuery();
                                },
                                selectedColor: Theme.of(context).appForest,
                                backgroundColor: Theme.of(context).appSurface,
                                side: BorderSide(
                                  color: Theme.of(context).appLine,
                                ),
                                labelStyle: TextStyle(
                                  color: _filter == filter
                                      ? Theme.of(context).appOnForest
                                      : Theme.of(context).appInk,
                                  fontWeight: FontWeight.w600,
                                ),
                                showCheckmark: false,
                              ),
                            ),
                          )
                          .toList(),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Text(
                    entries.isEmpty
                        ? 'No entries'
                        : '${entries.length} entries',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: Theme.of(context).appMutedInk,
                    ),
                  ),
                  const Spacer(),
                  if (_queryError == null && activeFilterCount > 0)
                    Text(
                      'Filtered view',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: Theme.of(context).appForest,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              if (_queryError != null)
                _QueryError(onRetry: _refreshQuery)
              else if (entries.isEmpty)
                _NoResults(
                  hasSearch: _searchQuery.trim().isNotEmpty,
                  hasDateRange: _dateRange != null,
                  hasCategoryFilter: _filter != 'All',
                )
              else
                ..._buildGroupedEntries(context, entries),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildGroupedEntries(
    BuildContext context,
    List<WorkEntry> entries,
  ) {
    final widgets = <Widget>[];
    final groups = <DateTime, List<WorkEntry>>{};
    for (final entry in entries) {
      final day = calendarDate(entry.date);
      groups.putIfAbsent(day, () => []).add(entry);
    }
    final days = groups.keys.toList()..sort((a, b) => b.compareTo(a));
    for (final day in days) {
      final dayEntries = groups[day]!;
      final totalMinutes = dayEntries.fold(
        0,
        (sum, entry) => sum + entry.minutes,
      );
      widgets.add(
        Padding(
          padding: const EdgeInsets.only(top: 10, bottom: 8),
          child: _DayHeader(
            day: day,
            totalMinutes: totalMinutes,
            showTotal: true,
          ),
        ),
      );
      for (var i = 0; i < dayEntries.length; i++) {
        final entry = dayEntries[i];
        final isFirst = i == 0;
        final isLast = i == dayEntries.length - 1;
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: WorkEntryTile(
              key: ValueKey('timeline-entry-${entry.id}'),
              entry: entry,
              showTimelineNode: true,
              isFirstInGroup: isFirst,
              isLastInGroup: isLast,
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
          ),
        );
      }
    }
    return widgets;
  }

  Future<void> _editEntry(BuildContext context, WorkEntry entry) async {
    final updated = await showModalBottomSheet<WorkEntry>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).appSurface,
      builder: (_) => WorkEntryEditor(entry: entry, projects: widget.projects),
    );
    if (!context.mounted || updated == null) return;
    widget.onEditEntry(updated);
  }

  Future<void> _duplicateEntry(BuildContext context, WorkEntry entry) async {
    final duplicated = await showModalBottomSheet<WorkEntry>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).appSurface,
      builder: (_) => WorkEntryEditor(
        entry: entry.copyWith(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          date: calendarDate(DateTime.now()),
        ),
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
              backgroundColor: AppColors.danger,
              foregroundColor: Colors.white,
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
    final queryEntries = widget.queryEntries;
    if (queryEntries == null) return;
    final version = ++_queryVersion;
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
    final escaped = value.replaceAll('"', '""').replaceAll('\r\n', ' ').replaceAll('\n', ' ');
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
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Export Timeline CSV',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 4),
              Text(
                'Exporting $count ${count == 1 ? 'entry' : 'entries'} based on current filters.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              ListTile(
                leading: const Icon(Icons.ios_share_outlined),
                title: const Text('Share CSV file'),
                subtitle: const Text('Send to another app or contact'),
                onTap: () async {
                  Navigator.pop(context);
                  await SharePlus.instance.share(
                    ShareParams(
                      title: 'Work Tracker Timeline Export',
                      files: [
                        XFile.fromData(
                          Uint8List.fromList(utf8.encode(csvContent)),
                          name: 'work_tracker_timeline.csv',
                          mimeType: 'text/csv',
                        ),
                      ],
                      fileNameOverrides: const ['work_tracker_timeline.csv'],
                    ),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.save_alt_outlined),
                title: const Text('Save CSV file to device'),
                subtitle: const Text('Save as a .csv file'),
                onTap: () async {
                  Navigator.pop(context);
                  final path = await FilePicker.platform.saveFile(
                    fileName: 'work_tracker_timeline.csv',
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
              ListTile(
                leading: const Icon(Icons.copy_rounded),
                title: const Text('Copy CSV to clipboard'),
                subtitle: const Text('Copy raw CSV data as text'),
                onTap: () async {
                  Navigator.pop(context);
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
      ),
    );
  }
}

class _DayHeader extends StatelessWidget {
  const _DayHeader({
    required this.day,
    required this.totalMinutes,
    required this.showTotal,
  });

  final DateTime day;
  final int? totalMinutes;
  final bool showTotal;

  @override
  Widget build(BuildContext context) {
    final total = totalMinutes ?? 0;
    return Row(
      children: [
        Text(
          shortDayLabel(day),
          style: Theme.of(context).textTheme.labelLarge,
        ),
        const Spacer(),
        if (showTotal && total > 0)
          Text(
            formatDuration(Duration(minutes: total)),
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
      ],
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
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: theme.appLine),
      ),
      child: Column(
        children: [
          Icon(Icons.filter_alt_off_outlined, color: theme.appForest, size: 32),
          const SizedBox(height: 10),
          Text(
            'No matching entries',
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
        borderRadius: BorderRadius.circular(18),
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
