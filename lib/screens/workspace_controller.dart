import 'package:flutter/foundation.dart';

import '../data/work_tracker_repository.dart';
import '../models/work_entry.dart';
import '../services/reminder_scheduler.dart';

/// Holds all workspace state and coordinates persistence through the
/// repository. Screens observe it through [ListenableBuilder] or via
/// callbacks wired up by [AppShell].
class WorkspaceController extends ChangeNotifier {
  WorkspaceController({required WorkTrackerRepository repository})
    : _repository = repository;

  final WorkTrackerRepository _repository;
  Future<void> _persistenceQueue = Future<void>.value();

  List<WorkEntry> _entries = const [];
  List<String> _projects = const [];
  bool _isLoading = true;
  String? _loadError;
  bool _needsWorkspaceSetup = false;
  int _weeklyGoalHours = 40;
  bool _weekStartsMonday = true;
  bool _remindersEnabled = false;
  bool _includeDemoData = false;

  /// Invoked when a background save fails so the shell can surface a snackbar.
  void Function()? onSaveError;

  List<WorkEntry> get entries => _entries;
  List<String> get projects => _projects;
  bool get isLoading => _isLoading;
  String? get loadError => _loadError;
  bool get needsWorkspaceSetup => _needsWorkspaceSetup;
  int get weeklyGoalHours => _weeklyGoalHours;
  bool get weekStartsMonday => _weekStartsMonday;
  bool get remindersEnabled => _remindersEnabled;
  bool get includeDemoData => _includeDemoData;

  Future<void> load() async {
    try {
      final snapshot = await _repository.load();
      final isUninitialized =
          snapshot.isInitialized == false ||
          snapshot.isInitialized == null &&
              snapshot.entries == null &&
              snapshot.projects == null;
      final loadedEntries = isUninitialized
          ? <WorkEntry>[]
          : snapshot.entries ?? _entries;
      final savedProjects = snapshot.projects == null
          ? <String>[]
          : normalizeProjects(snapshot.projects!);
      _entries = loadedEntries;
      _projects = isUninitialized
          ? savedProjects
          : savedProjects.isEmpty
          ? projectsFromEntries(_entries)
          : savedProjects;
      _weeklyGoalHours = _validWeeklyGoal(snapshot.weeklyGoalHours);
      _weekStartsMonday = snapshot.weekStartsMonday;
      _remindersEnabled = snapshot.remindersEnabled;
      _includeDemoData = snapshot.includeDemoData;
      _needsWorkspaceSetup = isUninitialized;
      _loadError = null;
    } catch (error) {
      debugPrint('Unable to load saved workspace: $error');
      _loadError = 'Saved workspace could not be loaded.';
    } finally {
      _isLoading = false;
    }
    notifyListeners();
  }

  Future<bool> replaceWorkspace(WorkspaceSnapshot snapshot) async {
    final completeSnapshot = snapshot.withCompleteProjectReferences();
    _isLoading = true;
    _loadError = null;
    notifyListeners();

    try {
      await _persistenceQueue;
      await _repository.saveWorkspace(completeSnapshot);
      _entries = completeSnapshot.entries ?? const [];
      _projects = completeSnapshot.projects ?? const [];
      _weeklyGoalHours = completeSnapshot.weeklyGoalHours;
      _weekStartsMonday = completeSnapshot.weekStartsMonday;
      _remindersEnabled = completeSnapshot.remindersEnabled;
      _includeDemoData = completeSnapshot.includeDemoData;
      _needsWorkspaceSetup = false;
      await ReminderScheduler.setEnabled(_remindersEnabled);
      return true;
    } catch (error) {
      debugPrint('Unable to restore sample workspace: $error');
      _loadError = 'Local data could not be reset.';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void retryLoad() {
    _isLoading = true;
    _loadError = null;
    notifyListeners();
    load();
  }

  void addEntry(WorkEntry entry) {
    final project = canonicalProject(entry.project);
    final normalizedEntry = entry.copyWith(project: project);
    _entries = [normalizedEntry, ..._entries];
    _projects = withProject(_projects, project);
    notifyListeners();
    _saveWorkspace();
  }

  void updateEntry(WorkEntry updatedEntry) {
    final index = _entries.indexWhere((entry) => entry.id == updatedEntry.id);
    if (index == -1) return;

    final project = canonicalProject(updatedEntry.project);
    final normalizedEntry = updatedEntry.copyWith(project: project);
    _entries = [..._entries]..[index] = normalizedEntry;
    _projects = withProject(_projects, project);
    notifyListeners();
    _saveWorkspace();
  }

  /// Removes an entry and returns the index it occupied, for undo.
  int? removeEntry(WorkEntry entry) {
    final removedIndex = _entries.indexWhere((item) => item.id == entry.id);
    if (removedIndex == -1) return null;

    _entries = [..._entries]..removeAt(removedIndex);
    notifyListeners();
    _saveWorkspace();
    return removedIndex;
  }

  void restoreEntry(WorkEntry entry, int index) {
    final insertAt = index > _entries.length ? _entries.length : index;
    _entries = [..._entries]..insert(insertAt, entry);
    notifyListeners();
    _saveWorkspace();
  }

  void changeWeeklyGoal(int hours) {
    _weeklyGoalHours = hours;
    notifyListeners();
    _saveWorkspace();
  }

  void changeWeekStart(bool startsMonday) {
    _weekStartsMonday = startsMonday;
    notifyListeners();
    _saveWorkspace();
  }

  void changeReminders(bool enabled) {
    _remindersEnabled = enabled;
    notifyListeners();
    _saveWorkspace();
    ReminderScheduler.setEnabled(enabled);
  }

  void changeIncludeDemoData(bool enabled) {
    _includeDemoData = enabled;
    notifyListeners();
    _saveWorkspace();
  }

  Future<void> clearWorkspace() async {
    _isLoading = true;
    _loadError = null;
    notifyListeners();
    try {
      await _persistenceQueue;
      await _repository.clear();
      await _repository.saveWorkspace(WorkspaceSnapshot(
        entries: const [],
        projects: const [],
        weeklyGoalHours: 40,
        weekStartsMonday: true,
        remindersEnabled: false,
        includeDemoData: false,
        isInitialized: true,
      ));
      _entries = const [];
      _projects = const [];
      _weeklyGoalHours = 40;
      _weekStartsMonday = true;
      _remindersEnabled = false;
      _includeDemoData = false;
      _needsWorkspaceSetup = false;
      await ReminderScheduler.setEnabled(false);
    } catch (error) {
      debugPrint('Unable to clear workspace: $error');
      _loadError = 'Local data could not be cleared.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  bool addProject(String project) {
    final projects = withProject(_projects, project);
    if (projects.length == _projects.length) return false;
    _projects = projects;
    notifyListeners();
    _saveWorkspace();
    return true;
  }

  bool renameProject(String oldName, String newName) {
    final trimmedName = newName.trim();
    if (trimmedName.isEmpty ||
        _projects.any(
          (project) =>
              project.toLowerCase() == trimmedName.toLowerCase() &&
              project != oldName,
        )) {
      return false;
    }

    _projects = _projects
        .map((project) => project == oldName ? trimmedName : project)
        .toList(growable: false);
    _entries = _entries
        .map(
          (entry) => entry.project == oldName
              ? entry.copyWith(project: trimmedName)
              : entry,
        )
        .toList(growable: false);
    notifyListeners();
    _saveWorkspace();
    return true;
  }

  bool deleteProject(String project) {
    if (_projects.length <= 1) return false;
    if (_entries.any((entry) => entry.project == project)) return false;
    _projects = _projects
        .where((item) => item != project)
        .toList(growable: false);
    notifyListeners();
    _saveWorkspace();
    return true;
  }

  Future<void> flushPersistence() => _persistenceQueue;

  WorkspaceSnapshot workspaceSnapshot() {
    return WorkspaceSnapshot(
      entries: List<WorkEntry>.unmodifiable(_entries),
      projects: List<String>.unmodifiable(_projects),
      weeklyGoalHours: _weeklyGoalHours,
      weekStartsMonday: _weekStartsMonday,
      remindersEnabled: _remindersEnabled,
      includeDemoData: _includeDemoData,
      isInitialized: true,
    );
  }

  Future<List<WorkEntry>> queryEntries({
    DateTime? from,
    DateTime? through,
    String? project,
    String? category,
    String? search,
    bool includeDemo = true,
  }) async {
    await _persistenceQueue;
    final repository = _repository;
    if (repository case final WorkTrackerQueryRepository queryRepository) {
      return queryRepository.queryEntries(
        from: from,
        through: through,
        project: project,
        category: category,
        search: search,
        includeDemo: includeDemo,
      );
    }

    final normalizedSearch = search?.trim().toLowerCase() ?? '';
    final start = from == null ? null : calendarDate(from);
    final end = through == null ? null : calendarDate(through);
    final filtered = _entries
        .where((entry) {
          final day = calendarDate(entry.date);
          final matchesDate =
              (start == null || !day.isBefore(start)) &&
              (end == null || !day.isAfter(end));
          final matchesProject = project == null || entry.project == project;
          final matchesCategory =
              category == null || entry.category == category;
          final matchesDemo = includeDemo || !entry.isDemo;
          final matchesSearch =
              normalizedSearch.isEmpty ||
              entry.title.toLowerCase().contains(normalizedSearch) ||
              entry.project.toLowerCase().contains(normalizedSearch) ||
              entry.category.toLowerCase().contains(normalizedSearch) ||
              entry.note.toLowerCase().contains(normalizedSearch);
          return matchesDate &&
              matchesProject &&
              matchesCategory &&
              matchesDemo &&
              matchesSearch;
        })
        .toList(growable: false);
    filtered.sort((a, b) => b.date.compareTo(a.date));
    return filtered;
  }

  String canonicalProject(String project) {
    final trimmed = project.trim();
    return _projects.firstWhere(
      (existing) => existing.toLowerCase() == trimmed.toLowerCase(),
      orElse: () => trimmed,
    );
  }

  void _saveWorkspace() {
    final snapshot = workspaceSnapshot();
    _queuePersistence(() => _repository.saveWorkspace(snapshot));
  }

  void _queuePersistence(Future<void> Function() operation) {
    _persistenceQueue = _persistenceQueue.then((_) async {
      try {
        await operation();
      } catch (error) {
        debugPrint('Unable to save workspace: $error');
        onSaveError?.call();
      }
    });
  }

  int _validWeeklyGoal(int value) => value > 0 ? value : 40;

  static List<WorkEntry> seedEntries() {
    final now = DateTime.now();
    DateTime at(int daysAgo, int hour, int minute) =>
        DateTime(now.year, now.month, now.day - daysAgo, hour, minute);

    return [
      WorkEntry(
        id: 'seed-1',
        title: 'Polished onboarding flow',
        project: 'Work Tracker',
        duration: const Duration(hours: 2, minutes: 15),
        date: at(0, 10, 30),
        category: 'Build',
        note: 'Simplified the first-run experience and tightened the copy.',
        isDemo: true,
      ),
      WorkEntry(
        id: 'seed-2',
        title: 'Sprint planning',
        project: 'Product team',
        duration: const Duration(hours: 1),
        date: at(0, 9, 0),
        category: 'Planning',
        isDemo: true,
      ),
      WorkEntry(
        id: 'seed-3',
        title: 'Mapped the data model',
        project: 'Work Tracker',
        duration: const Duration(hours: 3, minutes: 30),
        date: at(1, 14, 0),
        category: 'Build',
        note: 'Outlined entries, projects, and weekly summaries.',
        isDemo: true,
      ),
      WorkEntry(
        id: 'seed-4',
        title: 'Design critique',
        project: 'Product team',
        duration: const Duration(minutes: 45),
        date: at(2, 11, 15),
        category: 'Meetings',
        isDemo: true,
      ),
      WorkEntry(
        id: 'seed-5',
        title: 'Read about offline-first sync',
        project: 'Personal development',
        duration: const Duration(hours: 1, minutes: 20),
        date: at(3, 16, 30),
        category: 'Learning',
        isDemo: true,
      ),
      WorkEntry(
        id: 'seed-6',
        title: 'Set up project foundations',
        project: 'Work Tracker',
        duration: const Duration(hours: 2, minutes: 40),
        date: at(5, 13, 0),
        category: 'Build',
        isDemo: true,
      ),
    ];
  }

  static List<String> seedProjects() => const [
    'Work Tracker',
    'Product team',
    'Personal development',
  ];

  static List<String> projectsFromEntries(List<WorkEntry> entries) {
    return normalizeProjects(entries.map((entry) => entry.project).toList());
  }

  static List<String> normalizeProjects(Iterable<String> projects) {
    final normalized = <String>[];
    final seen = <String>{};
    for (final project in projects) {
      final trimmed = project.trim();
      final key = trimmed.toLowerCase();
      if (trimmed.isEmpty || !seen.add(key)) continue;
      normalized.add(trimmed);
    }
    return normalized;
  }

  static List<String> withProject(List<String> projects, String project) {
    return normalizeProjects([...projects, project]);
  }
}
