import 'dart:async';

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
  bool _weekStartsMonday = true;
  bool _remindersEnabled = false;
  int _reminderHour = 18;
  int _reminderMinute = 30;
  String _themeMode = 'system';
  int _weeklyGoalHours = 0;

  // Live Focus Timer state
  final Stopwatch _stopwatch = Stopwatch();
  Timer? _timerTicker;
  String _timerTitle = '';
  String _timerProject = '';
  String _timerCategory = 'Build';

  /// Invoked when a background save fails so the shell can surface a snackbar.
  void Function()? onSaveError;

  List<WorkEntry> get entries => _entries;
  List<String> get projects => _projects;
  bool get isLoading => _isLoading;
  String? get loadError => _loadError;
  bool get needsWorkspaceSetup => _needsWorkspaceSetup;
  bool get weekStartsMonday => _weekStartsMonday;
  bool get remindersEnabled => _remindersEnabled;
  int get reminderHour => _reminderHour;
  int get reminderMinute => _reminderMinute;
  String get themeMode => _themeMode;
  int get weeklyGoalHours => _weeklyGoalHours;

  bool get isTimerRunning => _stopwatch.isRunning;
  Duration get timerElapsed => _stopwatch.elapsed;
  bool get hasTimerActive => _stopwatch.elapsedMilliseconds > 0;
  String get timerTitle => _timerTitle;
  String get timerProject => _timerProject.isEmpty
      ? (_projects.isEmpty ? 'Work Tracker' : _projects.first)
      : _timerProject;
  String get timerCategory => _timerCategory;

  void startTimer() {
    _stopwatch.start();
    _timerTicker?.cancel();
    _timerTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      notifyListeners();
    });
    notifyListeners();
  }

  void pauseTimer() {
    _stopwatch.stop();
    _timerTicker?.cancel();
    notifyListeners();
  }

  void resetTimer() {
    _stopwatch.reset();
    _stopwatch.stop();
    _timerTicker?.cancel();
    _timerTitle = '';
    notifyListeners();
  }

  void updateTimerDetails({String? title, String? project, String? category}) {
    if (title != null) _timerTitle = title;
    if (project != null) _timerProject = project;
    if (category != null) _timerCategory = category;
    notifyListeners();
  }

  @override
  void dispose() {
    _timerTicker?.cancel();
    super.dispose();
  }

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
      _weekStartsMonday = snapshot.weekStartsMonday;
      _remindersEnabled = snapshot.remindersEnabled;
      _reminderHour = snapshot.reminderHour;
      _reminderMinute = snapshot.reminderMinute;
      _themeMode = snapshot.themeMode;
      _weeklyGoalHours = snapshot.weeklyGoalHours;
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
      _projects = completeSnapshot.projects ?? [];
      _weekStartsMonday = completeSnapshot.weekStartsMonday;
      _remindersEnabled = completeSnapshot.remindersEnabled;
      _reminderHour = completeSnapshot.reminderHour;
      _reminderMinute = completeSnapshot.reminderMinute;
      _themeMode = completeSnapshot.themeMode;
      _weeklyGoalHours = completeSnapshot.weeklyGoalHours;
      _needsWorkspaceSetup = false;
      await ReminderScheduler.schedule(
        enabled: _remindersEnabled,
        hour: _reminderHour,
        minute: _reminderMinute,
      );
      return true;
    } catch (error) {
      debugPrint('Unable to replace workspace: $error');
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

  void changeWeekStart(bool startsMonday) {
    _weekStartsMonday = startsMonday;
    notifyListeners();
    _saveWorkspace();
  }

  void changeReminders(bool enabled) {
    _remindersEnabled = enabled;
    notifyListeners();
    _saveWorkspace();
    ReminderScheduler.schedule(
      enabled: enabled,
      hour: _reminderHour,
      minute: _reminderMinute,
    );
  }

  void changeReminderTime(int hour, int minute) {
    _reminderHour = hour;
    _reminderMinute = minute;
    notifyListeners();
    _saveWorkspace();
    if (_remindersEnabled) {
      ReminderScheduler.schedule(
        enabled: true,
        hour: hour,
        minute: minute,
      );
    }
  }

  void changeThemeMode(String mode) {
    _themeMode = mode;
    notifyListeners();
    _saveWorkspace();
  }

  void changeWeeklyGoalHours(int hours) {
    _weeklyGoalHours = hours.clamp(0, 168);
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
      await _repository.saveWorkspace(
        const WorkspaceSnapshot(
          entries: [],
          projects: [],
          weekStartsMonday: true,
          remindersEnabled: false,
          reminderHour: 18,
          reminderMinute: 30,
          themeMode: 'system',
          weeklyGoalHours: 0,
          isInitialized: true,
        ),
      );
      _entries = const [];
      _projects = const [];
      _weekStartsMonday = true;
      _remindersEnabled = false;
      _reminderHour = 18;
      _reminderMinute = 30;
      _themeMode = 'system';
      _weeklyGoalHours = 0;
      _needsWorkspaceSetup = false;
      await ReminderScheduler.schedule(enabled: false, hour: 18, minute: 30);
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
              project.toLowerCase() != oldName.toLowerCase(),
        )) {
      return false;
    }

    _projects = _projects
        .map((project) => project.toLowerCase() == oldName.toLowerCase() ? trimmedName : project)
        .toList(growable: false);
    _entries = _entries
        .map(
          (entry) => entry.project.toLowerCase() == oldName.toLowerCase()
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
    if (_entries.any((entry) => entry.project.toLowerCase() == project.toLowerCase())) return false;
    _projects = _projects
        .where((item) => item.toLowerCase() != project.toLowerCase())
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
      weekStartsMonday: _weekStartsMonday,
      remindersEnabled: _remindersEnabled,
      reminderHour: _reminderHour,
      reminderMinute: _reminderMinute,
      themeMode: _themeMode,
      weeklyGoalHours: _weeklyGoalHours,
      isInitialized: true,
    );
  }

  Future<List<WorkEntry>> queryEntries({
    DateTime? from,
    DateTime? through,
    String? project,
    String? category,
    String? search,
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
          final matchesSearch =
              normalizedSearch.isEmpty ||
              entry.title.toLowerCase().contains(normalizedSearch) ||
              entry.project.toLowerCase().contains(normalizedSearch) ||
              entry.category.toLowerCase().contains(normalizedSearch) ||
              entry.note.toLowerCase().contains(normalizedSearch);
          return matchesDate &&
              matchesProject &&
              matchesCategory &&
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
