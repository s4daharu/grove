import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../data/grove_repository.dart';
import '../data/workspace_merge.dart';
import '../models/work_entry.dart';
import '../services/live_timer_store.dart';
import '../services/local_backup_service.dart';
import '../services/notification_service.dart';
import '../services/reminder_scheduler.dart';

class WorkspaceSafetyBackupException implements Exception {
  const WorkspaceSafetyBackupException(this.message);

  final String message;
}

enum WorkspaceBackupOutcome { applied, unchanged, failed }

/// Holds all workspace state and coordinates persistence through the
/// repository. Screens observe it through [ListenableBuilder] or via
/// callbacks wired up by [AppShell].
class WorkspaceController extends ChangeNotifier {
  WorkspaceController({required GroveRepository repository})
    : _repository = repository;

  final GroveRepository _repository;
  Future<void> _persistenceQueue = Future<void>.value();

  List<WorkEntry> _entries = const [];
  WorkEntry? _pendingQuickLog;
  WorkEntry? _undoableDeletion;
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

  // Live Focus Timer state. Elapsed time is anchored to wall-clock
  // timestamps instead of a Stopwatch so the session survives the app
  // process being killed; the state is mirrored in [LiveTimerStore].
  Duration _timerAccumulated = Duration.zero;
  DateTime? _timerStartedAt;
  Timer? _timerTicker;
  int _timerTickCount = 0;
  Timer? _timerDetailsTimer;
  Future<void> _timerPersistenceQueue = Future<void>.value();
  Future<void> _timerNotificationQueue = Future<void>.value();
  bool _isReconcilingTimer = false;
  String? _timerSessionId;
  int _timerRevision = 0;
  int _timerMutation = 0;
  bool _isReviewingTimerLog = false;
  bool _disposed = false;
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

  String? get timerSessionId => _timerSessionId;
  int get timerRevision => _timerRevision;
  bool get isReviewingTimerLog => _isReviewingTimerLog;

  bool get isTimerRunning => _timerStartedAt != null;
  Duration get timerElapsed {
    final startedAt = _timerStartedAt;
    final segment = startedAt == null
        ? Duration.zero
        : DateTime.now().difference(startedAt);
    return _timerAccumulated + (segment.isNegative ? Duration.zero : segment);
  }

  bool get hasTimerActive => _timerSessionId != null;
  String get timerTitle => _timerTitle;
  String get timerProject => _timerProject.isEmpty
      ? (_projects.isEmpty ? 'Grove' : _projects.first)
      : _timerProject;
  String get timerCategory => _timerCategory;

  /// Starts or resumes the live session.
  void startTimer() {
    if (isTimerRunning) return;
    _timerSessionId ??= _newTimerSessionId();
    _timerRevision++;
    _timerMutation++;
    _timerStartedAt = DateTime.now();
    _syncTimerTicker();
    unawaited(_persistTimer(refreshNotification: true));
    notifyListeners();
  }

  void pauseTimer() {
    if (!isTimerRunning) return;
    _timerAccumulated = Duration(milliseconds: timerElapsed.inMilliseconds);
    _timerStartedAt = null;
    _timerRevision++;
    _timerMutation++;
    _syncTimerTicker();
    unawaited(_persistTimer(refreshNotification: true));
    notifyListeners();
  }

  void resetTimer() {
    final sessionId = _timerSessionId;
    _timerAccumulated = Duration.zero;
    _timerStartedAt = null;
    _timerSessionId = null;
    _timerRevision = 0;
    _timerMutation++;
    _timerTitle = '';
    _timerDetailsTimer?.cancel();
    _syncTimerTicker();
    unawaited(
      _persistTimer(expectedSessionId: sessionId, refreshNotification: true),
    );
    notifyListeners();
  }

  String _newTimerSessionId() =>
      '${DateTime.now().microsecondsSinceEpoch}-$_timerMutation';

  static String _timerEntryId(String sessionId) => 'focus-timer:$sessionId';

  // A timer can survive a workspace read failure, but its entry must never
  // be written using the fallback or stale in-memory workspace.
  bool get _hasWritableWorkspace =>
      !_disposed && !_needsWorkspaceSetup && _loadError == null;

  bool get _canSaveTimerLog => _hasWritableWorkspace && !_isLoading;

  /// Reviews a snapshot of the active timer without pausing it. All entry
  /// points share the same review and save lock.
  Future<void> logTimer(
    Future<WorkEntry?> Function(WorkEntry entry) review,
  ) async {
    final sessionId = _timerSessionId;
    if (!_canSaveTimerLog || _isReviewingTimerLog || sessionId == null) {
      return;
    }
    _isReviewingTimerLog = true;
    notifyListeners();
    try {
      final entryId = _timerEntryId(sessionId);
      if (_entries.any((entry) => entry.id == entryId)) {
        resetTimer();
        return;
      }
      final minutes = math.max(1, (timerElapsed.inSeconds / 60).round());
      final title = timerTitle.trim();
      final reviewed = await review(
        WorkEntry(
          id: entryId,
          title: title.isEmpty ? 'Focus session' : title,
          project: timerProject,
          duration: Duration(minutes: minutes),
          date: calendarDate(DateTime.now()),
          category: timerCategory,
        ),
      );
      if (reviewed == null ||
          !_canSaveTimerLog ||
          _timerSessionId != sessionId) {
        return;
      }
      final nowSaved = await _commitTimerLog(
        sessionId,
        reviewed.copyWith(id: entryId),
      );
      if (nowSaved && !_disposed && _timerSessionId == sessionId) {
        resetTimer();
      }
    } finally {
      _isReviewingTimerLog = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<bool> _commitTimerLog(String sessionId, WorkEntry entry) {
    if (!_canSaveTimerLog || _timerSessionId != sessionId) {
      return Future.value(false);
    }
    // A backup operation started after acceptance marks the workspace busy
    // while waiting on this queue. It must not invalidate an older save.
    final saved = _persistenceQueue.then((_) async {
      if (!_hasWritableWorkspace || _timerSessionId != sessionId) {
        return false;
      }
      // Persist the stable ID before committing the entry. If the app closes
      // between the DB write and resetting the timer, restore can detect that
      // this exact session was already logged.
      if (!await _persistTimer(requireCurrent: true)) {
        if (!_disposed && _timerSessionId == sessionId) onSaveError?.call();
        return false;
      }
      if (!_hasWritableWorkspace || _timerSessionId != sessionId) {
        return false;
      }
      if (_entries.any((existing) => existing.id == entry.id)) return true;
      final project = canonicalProject(entry.project);
      final normalized = entry.copyWith(project: project);
      try {
        await _repository.saveWorkspace(
          workspaceSnapshot().copyWith(
            entries: [normalized, ..._entries],
            projects: withProject(_projects, project),
          ),
        );
      } catch (error) {
        debugPrint('Unable to save focus session: $error');
        if (!_disposed) onSaveError?.call();
        return false;
      }
      if (!_disposed) {
        _entries = [normalized, ..._entries];
        _projects = withProject(_projects, project);
        notifyListeners();
      }
      return true;
    });
    _persistenceQueue = saved.then<void>((_) {});
    return saved;
  }

  void updateTimerDetails({String? title, String? project, String? category}) {
    if (title != null) _timerTitle = title;
    if (project != null) _timerProject = project;
    if (category != null) _timerCategory = category;
    _timerMutation++;
    _timerDetailsTimer?.cancel();
    _timerDetailsTimer = Timer(
      const Duration(milliseconds: 700),
      _persistTimer,
    );
    notifyListeners();
  }

  /// Re-reads the persisted session and adopts it when it changed behind the
  /// app's back, e.g. after pause/resume from the notification actions.
  Future<void> reconcileTimerFromStorage() async {
    if (_isReconcilingTimer || _isLoading || _disposed) return;
    _isReconcilingTimer = true;
    final mutation = _timerMutation;
    try {
      await _timerPersistenceQueue;
      final stored = await LiveTimerStore.read();
      if (_disposed ||
          mutation != _timerMutation ||
          stored == null ||
          stored.sessionId != _timerSessionId ||
          stored.revision <= _timerRevision) {
        return;
      }
      _timerRevision = stored.revision;
      _timerAccumulated = stored.accumulated;
      _timerStartedAt = stored.startedAt;
      _timerMutation++;
      _syncTimerTicker();
      _queueTimerNotification(_timerSessionId, _timerRevision);
      if (!_disposed) notifyListeners();
    } catch (error) {
      debugPrint('Unable to reconcile live timer: $error');
    } finally {
      _isReconcilingTimer = false;
    }
  }

  void _onTimerTick() {
    notifyListeners();
    _timerTickCount++;
    if (_timerTickCount % 5 == 0) {
      unawaited(reconcileTimerFromStorage());
    }
  }

  void _syncTimerTicker() {
    if (isTimerRunning) {
      _timerTicker ??= Timer.periodic(
        const Duration(seconds: 1),
        (_) => _onTimerTick(),
      );
    } else {
      _timerTicker?.cancel();
      _timerTicker = null;
      _timerTickCount = 0;
    }
  }

  /// Restores a session that was running (or paused) when the app was last
  /// closed.
  Future<void> _restoreTimerState() async {
    try {
      final stored = await LiveTimerStore.read();
      if (stored == null) return;
      final storedSessionId = stored.sessionId;
      if (storedSessionId != null &&
          _entries.any((entry) => entry.id == _timerEntryId(storedSessionId))) {
        // The DB commit succeeded before the previous process could clear
        // the device-local timer. Acknowledge without creating another row.
        if (await LiveTimerStore.write(
          const LiveTimerState(),
          expectedSessionId: storedSessionId,
        )) {
          _queueTimerNotification(null, 0);
        }
        return;
      }
      _timerSessionId = storedSessionId ?? _newTimerSessionId();
      _timerRevision = stored.revision;
      _timerMutation++;
      _timerAccumulated = stored.accumulated;
      _timerStartedAt = stored.startedAt;
      if (stored.title.isNotEmpty) _timerTitle = stored.title;
      if (stored.project.isNotEmpty) _timerProject = stored.project;
      if (stored.category.isNotEmpty) _timerCategory = stored.category;
      _syncTimerTicker();
      if (storedSessionId == null) {
        await _persistTimer(refreshNotification: true);
      } else {
        _queueTimerNotification(_timerSessionId, _timerRevision);
      }
    } catch (error) {
      debugPrint('Unable to restore live timer: $error');
    }
  }

  Future<bool> _persistTimer({
    String? expectedSessionId,
    bool refreshNotification = false,
    bool requireCurrent = false,
  }) {
    final state = LiveTimerState(
      accumulated: _timerAccumulated,
      startedAt: _timerStartedAt,
      title: _timerTitle,
      project: _timerProject,
      category: _timerCategory,
      sessionId: _timerSessionId,
      revision: _timerRevision,
    );
    final saved = _timerPersistenceQueue.then((_) async {
      if (requireCurrent && (_disposed || state.sessionId != _timerSessionId)) {
        return false;
      }
      try {
        final written = await LiveTimerStore.write(
          state,
          expectedSessionId: expectedSessionId,
        );
        if (!_disposed && !written) {
          unawaited(reconcileTimerFromStorage());
        } else if (!_disposed && refreshNotification) {
          _queueTimerNotification(state.sessionId, state.revision);
        }
        return written;
      } catch (error) {
        debugPrint('Unable to persist live timer: $error');
        return false;
      }
    });
    _timerPersistenceQueue = saved.then<void>((_) {});
    return saved;
  }

  void _queueTimerNotification(String? sessionId, int revision) {
    _timerNotificationQueue = _timerNotificationQueue.then((_) async {
      if (!_disposed &&
          sessionId == _timerSessionId &&
          revision == _timerRevision) {
        await _syncLiveTimerNotification();
      }
    });
  }

  Future<void> _syncLiveTimerNotification() async {
    if (!hasTimerActive) {
      await NotificationService.cancelLiveTimer();
      return;
    }
    final project = timerProject.trim();
    final category = _timerCategory.trim();
    final detail = category.isEmpty ? project : '$project · $category';
    await NotificationService.showLiveTimer(
      title: _timerTitle.trim().isEmpty ? 'Focus session' : _timerTitle.trim(),
      detail: detail,
      elapsed: timerElapsed,
      isRunning: isTimerRunning,
      sessionId: _timerSessionId,
      revision: _timerRevision,
    );
  }

  @override
  void dispose() {
    _disposed = true;
    _timerTicker?.cancel();
    _timerDetailsTimer?.cancel();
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
      _undoableDeletion = null;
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
    }
    await _restoreTimerState();
    _isLoading = false;
    // A failed read leaves defaults or stale in-memory data. Neither is safe
    // to rotate into the recovery copies or use to replace an existing alarm.
    if (_loadError == null && !_needsWorkspaceSetup) {
      unawaited(LocalBackupService.runDaily(workspaceSnapshot()));
      // Re-post the reminder on every launch: it keeps the notification on the
      // current channel id after the rename and follows timezone changes.
      unawaited(
        ReminderScheduler.schedule(
          enabled: _remindersEnabled,
          hour: _reminderHour,
          minute: _reminderMinute,
        ),
      );
    }
    notifyListeners();
  }

  Future<bool> replaceWorkspace(
    WorkspaceSnapshot snapshot, {
    bool captureBeforeReplace = false,
  }) async {
    if (_isLoading) return false;
    final completeSnapshot = snapshot.withCompleteProjectReferences();
    return await _applyWorkspaceBackup(
          () => completeSnapshot,
          replacesWorkspace: true,
          captureBeforeReplace: captureBeforeReplace,
        ) ==
        WorkspaceBackupOutcome.applied;
  }

  Future<WorkspaceBackupOutcome> mergeWorkspace(WorkspaceSnapshot incoming) {
    // A merge keeps local data. A failed load has no safe local baseline.
    // Explicit Replace remains available as a separate recovery action.
    if (_loadError != null) return Future.value(WorkspaceBackupOutcome.failed);
    return _applyWorkspaceBackup(() {
      final merged = mergeWorkspaceBackups(workspaceSnapshot(), incoming);
      if (!merged.hasChanges && !_needsWorkspaceSetup) return null;
      return merged.snapshot.withCompleteProjectReferences();
    });
  }

  Future<WorkspaceBackupOutcome> _applyWorkspaceBackup(
    WorkspaceSnapshot? Function() prepare, {
    bool replacesWorkspace = false,
    bool captureBeforeReplace = false,
  }) async {
    if (_isLoading) return WorkspaceBackupOutcome.failed;
    _isLoading = true;
    _loadError = null;
    notifyListeners();

    try {
      await _persistenceQueue;
      // A merge must use the live workspace after all accepted earlier
      // saves. Only a deliberate Replace may ignore that newer snapshot.
      final completeSnapshot = prepare();
      if (completeSnapshot == null) return WorkspaceBackupOutcome.unchanged;
      if (captureBeforeReplace && !_needsWorkspaceSetup) {
        await _requireSafetyBackup('restore');
      }
      await _repository.saveWorkspace(completeSnapshot);
      if (replacesWorkspace) _undoableDeletion = null;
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
      return WorkspaceBackupOutcome.applied;
    } on WorkspaceSafetyBackupException {
      rethrow;
    } catch (error) {
      debugPrint('Unable to replace workspace: $error');
      _loadError = 'Local data could not be reset.';
      return WorkspaceBackupOutcome.failed;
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

  /// Unlike an editor submission, a one-tap log has no review step. Publish
  /// the new row and offer Undo only once the corresponding write succeeds.
  Future<WorkEntry?> addQuickLog(WorkEntry entry, {DateTime? now}) async {
    if (_pendingQuickLog != null ||
        calendarDate(entry.date).isAfter(calendarDate(now ?? DateTime.now()))) {
      return null;
    }
    _pendingQuickLog = entry.copyWith(project: canonicalProject(entry.project));
    try {
      return await _commitQuickLog();
    } finally {
      _pendingQuickLog = null;
    }
  }

  Future<bool> undoQuickLog(WorkEntry entry) async =>
      await _commitQuickLog(undo: entry) != null;

  Future<WorkEntry?> _commitQuickLog({WorkEntry? undo}) {
    if (_isLoading || !_hasWritableWorkspace) return Future.value(null);
    final saved = _persistenceQueue.then((_) async {
      if (!_hasWritableWorkspace) return null;
      // A later edit or restore may reuse this ID. Only undo the original
      // insertion, never a replacement row or a similar-looking entry.
      final target = undo ?? _pendingQuickLog!;
      final existing = _entries
          .where((item) => item.id == target.id)
          .firstOrNull;
      if (undo == null ? existing != null : !identical(existing, undo)) {
        return null;
      }

      List<WorkEntry> nextEntries() => undo == null
          ? [_pendingQuickLog!, ..._entries]
          : ([..._entries]..remove(undo));
      List<String> nextProjects() => undo == null
          ? withProject(_projects, _pendingQuickLog!.project)
          : _projects;
      try {
        await _repository.saveWorkspace(
          workspaceSnapshot().copyWith(
            entries: nextEntries(),
            projects: nextProjects(),
          ),
        );
      } catch (error) {
        debugPrint('Unable to persist Quick log: $error');
        return null;
      }
      if (!_disposed) {
        // Reapply just this change. Optimistic edits made during the write
        // already have their own saves waiting on the same queue.
        _entries = nextEntries();
        _projects = nextProjects();
        notifyListeners();
      }
      return undo ?? _pendingQuickLog;
    });
    _persistenceQueue = saved.then<void>((_) {});
    return saved;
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

    _undoableDeletion = entry;
    _entries = [..._entries]..removeAt(removedIndex);
    notifyListeners();
    _saveWorkspace();
    return removedIndex;
  }

  void restoreEntry(WorkEntry entry, int index) {
    // The snackbar can outlive a workspace change. Only the latest deletion
    // is undoable, and a merge may have already restored that ID.
    if (_isLoading ||
        !_hasWritableWorkspace ||
        !identical(entry, _undoableDeletion)) {
      return;
    }
    _undoableDeletion = null;
    final project = canonicalProject(entry.project);
    if (_entries.any((item) => item.id == entry.id) ||
        !_projects.contains(project)) {
      return;
    }
    final insertAt = index > _entries.length ? _entries.length : index;
    final restored = project == entry.project
        ? entry
        : entry.copyWith(project: project);
    _entries = [..._entries]..insert(insertAt, restored);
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

  Future<void> refreshReminderClock() async {
    if (_isLoading ||
        _loadError != null ||
        _needsWorkspaceSetup ||
        !_remindersEnabled) {
      return;
    }
    await ReminderScheduler.schedule(
      enabled: true,
      hour: _reminderHour,
      minute: _reminderMinute,
      onlyIfChanged: true,
    );
  }

  void changeReminderTime(int hour, int minute) {
    _reminderHour = hour;
    _reminderMinute = minute;
    notifyListeners();
    _saveWorkspace();
    if (_remindersEnabled) {
      ReminderScheduler.schedule(enabled: true, hour: hour, minute: minute);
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

  Future<bool> clearWorkspace() async {
    if (_isLoading) return false;
    _isLoading = true;
    _loadError = null;
    notifyListeners();
    try {
      await _persistenceQueue;
      await _requireSafetyBackup('reset');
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
      _undoableDeletion = null;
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
      return true;
    } on WorkspaceSafetyBackupException {
      rethrow;
    } catch (error) {
      debugPrint('Unable to clear workspace: $error');
      _loadError = 'Local data could not be cleared.';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Object get _workspaceVersion => (
    _entries,
    _projects,
    _weekStartsMonday,
    _remindersEnabled,
    _reminderHour,
    _reminderMinute,
    _themeMode,
    _weeklyGoalHours,
  );

  Future<void> _requireSafetyBackup(String tag) async {
    final before = _workspaceVersion;
    final captured = await LocalBackupService.capture(
      workspaceSnapshot(),
      tag: tag,
    );
    if (!captured) {
      throw const WorkspaceSafetyBackupException(
        'Could not create a safety backup. Your workspace was not changed.',
      );
    }
    if (before != _workspaceVersion) {
      throw const WorkspaceSafetyBackupException(
        'The workspace changed during backup. Review and try again.',
      );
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

    // The Quick log isn't visible yet, but its save can still be in flight.
    final pending = _pendingQuickLog;
    if (pending != null &&
        pending.project.toLowerCase() == oldName.toLowerCase()) {
      _pendingQuickLog = pending.copyWith(project: trimmedName);
    }
    _projects = _projects
        .map(
          (project) => project.toLowerCase() == oldName.toLowerCase()
              ? trimmedName
              : project,
        )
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
    if (_pendingQuickLog?.project.toLowerCase() == project.toLowerCase() ||
        _entries.any(
          (entry) => entry.project.toLowerCase() == project.toLowerCase(),
        )) {
      return false;
    }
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
    if (repository case final GroveQueryRepository queryRepository) {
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
    // A queued optimistic edit must include timer entries committed by older
    // operations while this edit was waiting for its turn.
    _queuePersistence(() => _repository.saveWorkspace(workspaceSnapshot()));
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
