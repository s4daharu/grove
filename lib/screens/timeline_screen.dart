import 'package:flutter/material.dart';

import '../models/work_entry.dart';
import '../theme/app_theme.dart';
import '../widgets/work_entry_tile.dart';

class TimelineScreen extends StatefulWidget {
  const TimelineScreen({
    required this.entries,
    required this.projects,
    this.queryEntries,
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
    bool includeDemo,
  })?
  queryEntries;
  final ValueChanged<WorkEntry> onEditEntry;
  final ValueChanged<WorkEntry> onDeleteEntry;

  @override
  State<TimelineScreen> createState() => _TimelineScreenState();
}

class _TimelineScreenState extends State<TimelineScreen> {
  late final TextEditingController _searchController;
  String _filter = 'All';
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
        oldWidget.queryEntries != widget.queryEntries) {
      _queriedEntries = null;
      _queryError = null;
      _refreshQuery();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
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
      return matchesCategory && matchesSearch && matchesDate;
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
        (_searchQuery.trim().isEmpty ? 0 : 1);

    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 780),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
            children: [
              Text('Timeline', style: Theme.of(context).textTheme.displaySmall),
              const SizedBox(height: 5),
              Text(
                'A record of the work you have moved forward.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 22),
              TextField(
                key: const ValueKey('timeline-search'),
                controller: _searchController,
                onChanged: (value) {
                  setState(() {
                    _searchQuery = value;
                    _queriedEntries = null;
                    _queryError = null;
                  });
                  _refreshQuery();
                },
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
                      [
                            'All',
                            'Build',
                            'Meetings',
                            'Planning',
                            'Learning',
                            'Other',
                          ]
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
                                selectedColor: AppColors.forest,
                                backgroundColor: AppColors.white,
                                side: const BorderSide(color: AppColors.line),
                                labelStyle: TextStyle(
                                  color: _filter == filter
                                      ? AppColors.white
                                      : AppColors.ink,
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
                    style: Theme.of(
                      context,
                    ).textTheme.labelLarge?.copyWith(color: AppColors.mutedInk),
                  ),
                  const Spacer(),
                  if (_queryError == null && activeFilterCount > 0)
                    Text(
                      'Filtered view',
                      style: Theme.of(
                        context,
                      ).textTheme.labelSmall?.copyWith(color: AppColors.forest),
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
                ...entries.map(
                  (entry) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: WorkEntryTile(
                      key: ValueKey('timeline-entry-${entry.id}'),
                      entry: entry,
                      onEdit: () => _editEntry(context, entry),
                      onDelete: () => widget.onDeleteEntry(entry),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _editEntry(BuildContext context, WorkEntry entry) async {
    final updated = await showModalBottomSheet<WorkEntry>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.white,
      builder: (_) =>
          _TimelineEntryEditor(entry: entry, projects: widget.projects),
    );
    if (!context.mounted || updated == null) return;
    widget.onEditEntry(updated);
  }

  void _refreshQuery() {
    final queryEntries = widget.queryEntries;
    if (queryEntries == null) return;
    final version = ++_queryVersion;
    queryEntries(
          from: _dateRange?.start,
          through: _dateRange?.end,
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
    _searchController.clear();
    setState(() {
      _searchQuery = '';
      _filter = 'All';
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
          ).colorScheme.copyWith(primary: AppColors.forest),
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
}

class _TimelineEntryEditor extends StatefulWidget {
  const _TimelineEntryEditor({required this.entry, required this.projects});

  final WorkEntry entry;
  final List<String> projects;

  @override
  State<_TimelineEntryEditor> createState() => _TimelineEntryEditorState();
}

class _TimelineEntryEditorState extends State<_TimelineEntryEditor> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController = TextEditingController(
    text: widget.entry.title,
  );
  late final TextEditingController _projectController = TextEditingController(
    text: widget.entry.project,
  );
  late final TextEditingController _hoursController = TextEditingController(
    text: '${widget.entry.duration.inHours}',
  );
  late final TextEditingController _minutesController = TextEditingController(
    text: '${widget.entry.duration.inMinutes.remainder(60)}'.padLeft(2, '0'),
  );
  late final TextEditingController _noteController = TextEditingController(
    text: widget.entry.note,
  );
  late DateTime _date;
  late String _category;

  @override
  void initState() {
    super.initState();
    _date = calendarDate(widget.entry.date);
    _category = workCategories.contains(widget.entry.category)
        ? widget.entry.category
        : workCategories.first;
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

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 12,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Edit work',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _titleController,
                decoration: const InputDecoration(labelText: 'Description'),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Add a short description'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _projectController,
                decoration: InputDecoration(
                  labelText: 'Project',
                  suffixIcon: PopupMenuButton<String>(
                    tooltip: 'Choose project',
                    icon: const Icon(Icons.expand_more_rounded),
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
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _hoursController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Hours'),
                      validator: (value) {
                        final hours = int.tryParse(value ?? '');
                        if (hours == null || hours < 0) return 'Whole number';
                        if (hours == 0 &&
                            (int.tryParse(_minutesController.text) ?? 0) == 0) {
                          return 'Add time';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _minutesController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Minutes'),
                      validator: (value) {
                        final minutes = int.tryParse(value ?? '');
                        if (minutes == null || minutes < 0 || minutes > 59) {
                          return '0-59 only';
                        }
                        if ((int.tryParse(_hoursController.text) ?? 0) == 0 &&
                            minutes == 0) {
                          return 'Add time';
                        }
                        return null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _category,
                decoration: const InputDecoration(labelText: 'Category'),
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
              ),
              const SizedBox(height: 12),
              InkWell(
                onTap: _selectDate,
                borderRadius: BorderRadius.circular(14),
                child: InputDecorator(
                  decoration: const InputDecoration(labelText: 'Date'),
                  child: Row(
                    children: [
                      Text(_formatDate(_date)),
                      const Spacer(),
                      const Icon(Icons.calendar_today_outlined, size: 18),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _noteController,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Note'),
              ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: _save,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  backgroundColor: AppColors.forest,
                ),
                child: const Text('Save changes'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _selectDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: _date.isBefore(DateTime(2020)) ? _date : DateTime(2020),
      lastDate: _date.isAfter(DateTime.now()) ? _date : DateTime.now(),
    );
    if (!mounted || selected == null) return;
    setState(() => _date = selected);
  }

  String _formatDate(DateTime value) =>
      '${value.day}/${value.month}/${value.year}';

  void _save() {
    if (!_formKey.currentState!.validate()) return;

    final hours = int.tryParse(_hoursController.text) ?? 0;
    final minutes = int.tryParse(_minutesController.text) ?? 0;
    Navigator.of(context).pop(
      widget.entry.copyWith(
        title: _titleController.text.trim(),
        project: _projectController.text.trim(),
        duration: Duration(hours: hours, minutes: minutes),
        category: _category,
        note: _noteController.text.trim(),
        date: _date,
      ),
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
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.filter_alt_off_outlined,
            color: AppColors.forest,
            size: 32,
          ),
          const SizedBox(height: 10),
          Text(
            'No matching entries',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(
            _description,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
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
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        children: [
          const Icon(Icons.storage_outlined, color: AppColors.forest, size: 32),
          const SizedBox(height: 10),
          Text(
            'Entries could not be loaded',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: onRetry, child: const Text('Try again')),
        ],
      ),
    );
  }
}
