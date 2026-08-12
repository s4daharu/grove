import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/active_work_session.dart';
import '../models/work_entry.dart';
import 'work_tracker_database.dart';

class WorkspaceSnapshot {
  const WorkspaceSnapshot({
    this.entries,
    this.projects,
    this.activeSession,
    this.weeklyGoalHours = 40,
    this.weekStartsMonday = true,
    this.remindersEnabled = false,
    this.includeDemoData = false,
    this.isInitialized = true,
  });

  final List<WorkEntry>? entries;
  final List<String>? projects;
  final ActiveWorkSession? activeSession;
  final int weeklyGoalHours;
  final bool weekStartsMonday;
  final bool remindersEnabled;
  final bool includeDemoData;
  final bool? isInitialized;

  bool get workspaceInitialized =>
      isInitialized ?? (entries != null || projects != null);

  void validate() {
    if (weeklyGoalHours <= 0) {
      throw const FormatException('Invalid weekly goal');
    }

    final entryIds = <String>{};
    for (final entry in entries ?? const <WorkEntry>[]) {
      if (entry.id.trim().isEmpty ||
          entry.title.trim().isEmpty ||
          entry.project.trim().isEmpty ||
          entry.category.trim().isEmpty ||
          entry.duration.inSeconds <= 0 ||
          !entryIds.add(entry.id)) {
        throw const FormatException('Invalid work entry');
      }
    }

    final projectKeys = <String>{};
    for (final project in projects ?? const <String>[]) {
      final trimmed = project.trim();
      if (trimmed.isEmpty || !projectKeys.add(trimmed.toLowerCase())) {
        throw const FormatException('Invalid project');
      }
    }

    final session = activeSession;
    if (session != null &&
        (session.id.trim().isEmpty ||
            session.title.trim().isEmpty ||
            session.project.trim().isEmpty ||
            session.category.trim().isEmpty ||
            session.elapsed.isNegative)) {
      throw const FormatException('Invalid active work session');
    }

    if (projects != null) {
      for (final entry in entries ?? const <WorkEntry>[]) {
        if (!projectKeys.contains(entry.project.trim().toLowerCase())) {
          throw const FormatException(
            'Work entry references an unknown project',
          );
        }
      }
      if (session != null &&
          !projectKeys.contains(session.project.trim().toLowerCase())) {
        throw const FormatException(
          'Active work session references an unknown project',
        );
      }
    }
  }

  WorkspaceSnapshot withCompleteProjectReferences() {
    final completeProjects = <String>[];
    final keys = <String>{};
    void addProject(String project) {
      final trimmed = project.trim();
      if (trimmed.isNotEmpty && keys.add(trimmed.toLowerCase())) {
        completeProjects.add(trimmed);
      }
    }

    for (final project in projects ?? const <String>[]) {
      final trimmed = project.trim();
      if (trimmed.isEmpty || !keys.add(trimmed.toLowerCase())) {
        throw const FormatException('Duplicate project');
      }
      completeProjects.add(trimmed);
    }

    for (final entry in entries ?? const <WorkEntry>[]) {
      addProject(entry.project);
    }
    final session = activeSession;
    if (session != null) addProject(session.project);

    String canonicalProject(String project) {
      final trimmed = project.trim();
      return completeProjects.firstWhere(
        (existing) => existing.toLowerCase() == trimmed.toLowerCase(),
        orElse: () => trimmed,
      );
    }

    final normalizedEntries = entries
        ?.map(
          (entry) => entry.copyWith(project: canonicalProject(entry.project)),
        )
        .toList(growable: false);
    final normalizedSession = session?.copyWith(
      project: canonicalProject(session.project),
    );

    return copyWith(
      entries: normalizedEntries,
      projects: completeProjects,
      activeSession: normalizedSession,
    );
  }

  WorkspaceSnapshot copyWith({
    List<WorkEntry>? entries,
    List<String>? projects,
    ActiveWorkSession? activeSession,
    bool clearActiveSession = false,
    int? weeklyGoalHours,
    bool? weekStartsMonday,
    bool? remindersEnabled,
    bool? includeDemoData,
    bool? isInitialized,
  }) {
    return WorkspaceSnapshot(
      entries: entries ?? this.entries,
      projects: projects ?? this.projects,
      activeSession: clearActiveSession
          ? null
          : activeSession ?? this.activeSession,
      weeklyGoalHours: weeklyGoalHours ?? this.weeklyGoalHours,
      weekStartsMonday: weekStartsMonday ?? this.weekStartsMonday,
      remindersEnabled: remindersEnabled ?? this.remindersEnabled,
      includeDemoData: includeDemoData ?? this.includeDemoData,
      isInitialized: isInitialized ?? this.isInitialized,
    );
  }

  Map<String, dynamic> toJson() {
    final completeSnapshot = withCompleteProjectReferences();
    completeSnapshot.validate();
    return {
      'version': 4,
      'initialized': completeSnapshot.workspaceInitialized,
      'entries':
          completeSnapshot.entries?.map((entry) => entry.toJson()).toList() ??
          [],
      'projects': completeSnapshot.projects ?? [],
      'activeSession': completeSnapshot.activeSession?.toJson(),
      'weeklyGoalHours': completeSnapshot.weeklyGoalHours,
      'weekStartsMonday': completeSnapshot.weekStartsMonday,
      'remindersEnabled': completeSnapshot.remindersEnabled,
      'includeDemoData': completeSnapshot.includeDemoData,
    };
  }

  factory WorkspaceSnapshot.fromJson(Map<String, dynamic> json) {
    final version = json['version'];
    final initializedValue = json['initialized'];
    final includeDemoDataValue = json['includeDemoData'];
    if ((version != 2 && version != 3 && version != 4) ||
        json['entries'] is! List ||
        json['projects'] is! List ||
        json['weeklyGoalHours'] is! num ||
        (json['weeklyGoalHours'] as num) !=
            (json['weeklyGoalHours'] as num).toInt() ||
        json['weekStartsMonday'] is! bool ||
        json['remindersEnabled'] is! bool ||
        version == 4 && initializedValue is! bool ||
        initializedValue != null && initializedValue is! bool ||
        includeDemoDataValue != null && includeDemoDataValue is! bool) {
      throw const FormatException('Invalid workspace snapshot');
    }

    final entries = (json['entries'] as List)
        .map((value) {
          if (value is! Map) {
            throw const FormatException('Invalid work entry');
          }
          final entry = WorkEntry.fromJson(Map<String, dynamic>.from(value));
          return version == 2 || version == 3
              ? entry.copyWith(
                  isDemo: entry.isDemo || entry.id.startsWith('seed-'),
                )
              : entry;
        })
        .toList(growable: false);

    final projects = (json['projects'] as List)
        .map((value) {
          if (value is! String || value.trim().isEmpty) {
            throw const FormatException('Invalid project');
          }
          return value.trim();
        })
        .toList(growable: false);

    final activeSessionValue = json['activeSession'];
    if (version == 2 && activeSessionValue != null) {
      throw const FormatException('Invalid v2 active work session');
    }
    final activeSession = activeSessionValue == null
        ? null
        : activeSessionValue is Map
        ? ActiveWorkSession.fromJson(
            Map<String, dynamic>.from(activeSessionValue),
          )
        : throw const FormatException('Invalid active work session');

    final snapshot = WorkspaceSnapshot(
      entries: entries,
      projects: projects,
      activeSession: activeSession,
      weeklyGoalHours: (json['weeklyGoalHours'] as num).toInt(),
      weekStartsMonday: json['weekStartsMonday'] as bool,
      remindersEnabled: json['remindersEnabled'] as bool,
      includeDemoData: includeDemoDataValue as bool? ?? false,
      isInitialized: initializedValue as bool? ?? true,
    );
    final completeSnapshot = snapshot.withCompleteProjectReferences();
    completeSnapshot.validate();
    return completeSnapshot;
  }
}

abstract interface class WorkTrackerRepository {
  Future<WorkspaceSnapshot> load();

  Future<void> saveWorkspace(WorkspaceSnapshot snapshot);

  Future<void> clear();
}

abstract interface class WorkTrackerQueryRepository {
  Future<List<WorkEntry>> queryEntries({
    DateTime? from,
    DateTime? through,
    String? project,
    String? category,
    String? search,
    bool includeDemo = true,
  });
}

class InMemoryWorkTrackerRepository implements WorkTrackerRepository {
  InMemoryWorkTrackerRepository({WorkspaceSnapshot? snapshot})
    : _snapshot = snapshot ?? const WorkspaceSnapshot();

  WorkspaceSnapshot _snapshot;

  @override
  Future<WorkspaceSnapshot> load() async => _snapshot;

  @override
  Future<void> saveWorkspace(WorkspaceSnapshot snapshot) async {
    final completeSnapshot = snapshot.withCompleteProjectReferences();
    completeSnapshot.validate();
    _snapshot = completeSnapshot;
  }

  @override
  Future<void> clear() async {
    _snapshot = const WorkspaceSnapshot();
  }
}

class _LegacyWorkspaceCandidate {
  const _LegacyWorkspaceCandidate({
    this.snapshot,
    this.entries,
    this.projects,
    this.weeklyGoalHours,
    this.weekStartsMonday,
    this.remindersEnabled,
  });

  const _LegacyWorkspaceCandidate.fromSnapshot(WorkspaceSnapshot snapshot)
    : this(snapshot: snapshot);

  final WorkspaceSnapshot? snapshot;
  final List<WorkEntry>? entries;
  final List<String>? projects;
  final int? weeklyGoalHours;
  final bool? weekStartsMonday;
  final bool? remindersEnabled;

  WorkspaceSnapshot toSnapshot() {
    final completeSnapshot = snapshot;
    if (completeSnapshot != null) return completeSnapshot;
    return WorkspaceSnapshot(
      entries: entries,
      projects: projects,
      weeklyGoalHours: weeklyGoalHours ?? 40,
      weekStartsMonday: weekStartsMonday ?? true,
      remindersEnabled: remindersEnabled ?? false,
      isInitialized: true,
    );
  }
}

class DriftWorkTrackerRepository
    implements WorkTrackerRepository, WorkTrackerQueryRepository {
  DriftWorkTrackerRepository({
    WorkTrackerDatabase? database,
    SharedPreferencesAsync? preferences,
    Future<SharedPreferences>? legacyPreferences,
  }) : _database = database ?? WorkTrackerDatabase.defaults(),
       _preferences =
           preferences ?? (database == null ? SharedPreferencesAsync() : null),
       _legacyPreferences =
           legacyPreferences ??
           (database == null ? SharedPreferences.getInstance() : null);

  static const _workspaceKey = 'work_tracker.workspace.v2';
  static const _entriesKey = 'work_tracker.entries.v1';
  static const _projectsKey = 'work_tracker.projects.v1';
  static const _weeklyGoalKey = 'work_tracker.weekly_goal_hours';
  static const _weekStartsMondayKey = 'work_tracker.week_starts_monday';
  static const _remindersEnabledKey = 'work_tracker.reminders_enabled';
  static const _legacyKeys = {
    _workspaceKey,
    _entriesKey,
    _projectsKey,
    _weeklyGoalKey,
    _weekStartsMondayKey,
    _remindersEnabledKey,
  };

  final WorkTrackerDatabase _database;
  final SharedPreferencesAsync? _preferences;
  final Future<SharedPreferences>? _legacyPreferences;
  Future<void>? _ready;
  bool _legacyMigrationFailed = false;
  bool _legacyCleanupPending = false;

  Future<void> _ensureReady() {
    final ready = _ready;
    if (ready == null) return _ready = _runMigration();
    if (!_legacyCleanupPending) return ready;
    return _ready = ready.then((_) => _clearLegacyWorkspaceBestEffort());
  }

  Future<void> _runMigration() async {
    try {
      await _migrateLegacyWorkspace();
    } catch (error, stackTrace) {
      _legacyMigrationFailed = error is FormatException;
      Error.throwWithStackTrace(error, stackTrace);
    }
  }

  @override
  Future<WorkspaceSnapshot> load() async {
    await _ensureReady();
    final workspace = await _database.readWorkspace();
    return WorkspaceSnapshot(
      entries: workspace.entries,
      projects: workspace.projects,
      activeSession: workspace.activeSession,
      weeklyGoalHours: workspace.weeklyGoalHours,
      weekStartsMonday: workspace.weekStartsMonday,
      remindersEnabled: workspace.remindersEnabled,
      includeDemoData: workspace.includeDemoData,
      isInitialized: workspace.initialized,
    );
  }

  @override
  Future<void> saveWorkspace(WorkspaceSnapshot snapshot) async {
    final completeSnapshot = snapshot.withCompleteProjectReferences();
    completeSnapshot.validate();
    try {
      await _ensureReady();
    } catch (_) {
      if (!_legacyMigrationFailed) rethrow;
      // An explicit restore/reset is allowed to recover from bad legacy data.
      await clear();
    }
    await _database.replaceWorkspace(_toDatabaseWorkspace(completeSnapshot));
  }

  @override
  Future<void> clear() async {
    // Clearing must remain usable even if legacy migration failed.
    await _database.clearWorkspace();
    await _clearLegacyWorkspaceBestEffort();
    _legacyMigrationFailed = false;
    _legacyCleanupPending = false;
    _ready = Future<void>.value();
  }

  @override
  Future<List<WorkEntry>> queryEntries({
    DateTime? from,
    DateTime? through,
    String? project,
    String? category,
    String? search,
    bool includeDemo = true,
  }) async {
    await _ensureReady();
    return _database.queryEntries(
      from: from,
      through: through,
      project: project,
      category: category,
      search: search,
      includeDemo: includeDemo,
    );
  }

  Future<void> _migrateLegacyWorkspace() async {
    final current = await _database.readWorkspace();
    if (current.initialized) {
      await _clearLegacyWorkspaceBestEffort();
      return;
    }

    if (current.entries.isNotEmpty ||
        current.projects.isNotEmpty ||
        current.activeSession != null) {
      await _database.markInitialized(current);
      await _clearLegacyWorkspaceBestEffort();
      return;
    }

    final legacy = await _readLegacyWorkspace();
    if (legacy == null) return;

    await _database.replaceWorkspace(
      _toDatabaseWorkspace(legacy.copyWith(isInitialized: true)),
    );
    // The SQLite transaction is authoritative. Old-key cleanup is retried
    // opportunistically and must not make a successful migration fail.
    await _clearLegacyWorkspaceBestEffort();
  }

  Future<WorkspaceSnapshot?> _readLegacyWorkspace() async {
    final candidates = <_LegacyWorkspaceCandidate>[];
    Object? firstError;
    StackTrace? firstStackTrace;

    Future<void> readCandidate(
      Future<_LegacyWorkspaceCandidate?> candidateFuture,
    ) async {
      try {
        final candidate = await candidateFuture;
        if (candidate != null) candidates.add(candidate);
      } catch (error, stackTrace) {
        firstError ??= error;
        firstStackTrace ??= stackTrace;
      }
    }

    final preferences = _preferences;
    if (preferences != null) {
      final keys = await preferences.getKeys(allowList: _legacyKeys);
      if (keys.isNotEmpty) {
        await readCandidate(_readAsyncLegacyWorkspace(preferences));
      }
    }

    final legacyPreferences = _legacyPreferences == null
        ? null
        : await _legacyPreferences;
    if (legacyPreferences != null &&
        legacyPreferences.getKeys().intersection(_legacyKeys).isNotEmpty) {
      await readCandidate(_readLegacyPreferencesWorkspace(legacyPreferences));
    }

    if (candidates.isNotEmpty) return _mergeLegacyCandidates(candidates);
    if (firstError != null) {
      Error.throwWithStackTrace(
        firstError!,
        firstStackTrace ?? StackTrace.current,
      );
    }
    return null;
  }

  Future<_LegacyWorkspaceCandidate> _readAsyncLegacyWorkspace(
    SharedPreferencesAsync preferences,
  ) async {
    final encodedWorkspace = await _asyncString(preferences, _workspaceKey);
    if (encodedWorkspace != null) {
      final decoded = jsonDecode(encodedWorkspace);
      if (decoded is! Map) {
        throw const FormatException('Invalid workspace snapshot');
      }
      return _LegacyWorkspaceCandidate.fromSnapshot(
        _markLegacyDemoEntries(
          WorkspaceSnapshot.fromJson(Map<String, dynamic>.from(decoded)),
        ),
      );
    }

    return _LegacyWorkspaceCandidate(
      entries: _decodeEntries(await _asyncString(preferences, _entriesKey)),
      projects: await _asyncStringList(preferences, _projectsKey),
      weeklyGoalHours: await _asyncInt(preferences, _weeklyGoalKey),
      weekStartsMonday: await _asyncBool(preferences, _weekStartsMondayKey),
      remindersEnabled: await _asyncBool(preferences, _remindersEnabledKey),
    );
  }

  Future<_LegacyWorkspaceCandidate> _readLegacyPreferencesWorkspace(
    SharedPreferences preferences,
  ) async {
    final encodedWorkspace = _legacyString(preferences, _workspaceKey);
    if (encodedWorkspace != null) {
      final decoded = jsonDecode(encodedWorkspace);
      if (decoded is! Map) {
        throw const FormatException('Invalid workspace snapshot');
      }
      return _LegacyWorkspaceCandidate.fromSnapshot(
        _markLegacyDemoEntries(
          WorkspaceSnapshot.fromJson(Map<String, dynamic>.from(decoded)),
        ),
      );
    }

    return _LegacyWorkspaceCandidate(
      entries: _decodeEntries(_legacyString(preferences, _entriesKey)),
      projects: _legacyStringList(preferences, _projectsKey),
      weeklyGoalHours: _legacyInt(preferences, _weeklyGoalKey),
      weekStartsMonday: _legacyBool(preferences, _weekStartsMondayKey),
      remindersEnabled: _legacyBool(preferences, _remindersEnabledKey),
    );
  }

  WorkspaceSnapshot _mergeLegacyCandidates(
    List<_LegacyWorkspaceCandidate> candidates,
  ) {
    _LegacyWorkspaceCandidate? completeCandidate;
    for (final candidate in candidates) {
      if (candidate.snapshot != null) {
        completeCandidate = candidate;
        break;
      }
    }
    if (completeCandidate != null) {
      return _validateLegacyWorkspace(completeCandidate.toSnapshot());
    }

    List<WorkEntry>? entries;
    List<String>? projects;
    int? weeklyGoalHours;
    bool? weekStartsMonday;
    bool? remindersEnabled;
    for (final candidate in candidates) {
      entries ??= candidate.entries;
      projects ??= candidate.projects;
      weeklyGoalHours ??= candidate.weeklyGoalHours;
      weekStartsMonday ??= candidate.weekStartsMonday;
      remindersEnabled ??= candidate.remindersEnabled;
    }

    return _validateLegacyWorkspace(
      WorkspaceSnapshot(
        entries: entries,
        projects: projects,
        weeklyGoalHours: weeklyGoalHours ?? 40,
        weekStartsMonday: weekStartsMonday ?? true,
        remindersEnabled: remindersEnabled ?? false,
        isInitialized: true,
      ),
    );
  }

  WorkspaceSnapshot _validateLegacyWorkspace(WorkspaceSnapshot snapshot) {
    final normalized = _markLegacyDemoEntries(
      snapshot.withCompleteProjectReferences(),
    );
    normalized.validate();
    return normalized;
  }

  WorkspaceSnapshot _markLegacyDemoEntries(WorkspaceSnapshot snapshot) {
    final entries = snapshot.entries;
    if (entries == null) return snapshot;

    return snapshot.copyWith(
      entries: entries
          .map(
            (entry) => entry.id.startsWith('seed-')
                ? entry.copyWith(isDemo: true)
                : entry,
          )
          .toList(growable: false),
    );
  }

  Future<void> _clearLegacyWorkspace() async {
    Object? firstError;
    StackTrace? firstStackTrace;
    try {
      await _preferences?.clear(allowList: _legacyKeys);
    } catch (error, stackTrace) {
      firstError ??= error;
      firstStackTrace ??= stackTrace;
    }
    final legacyPreferences = _legacyPreferences == null
        ? null
        : await _legacyPreferences;
    if (legacyPreferences != null) {
      for (final key in _legacyKeys) {
        try {
          await legacyPreferences.remove(key);
        } catch (error, stackTrace) {
          firstError ??= error;
          firstStackTrace ??= stackTrace;
        }
      }
    }
    if (firstError != null) {
      Error.throwWithStackTrace(
        firstError,
        firstStackTrace ?? StackTrace.current,
      );
    }
  }

  Future<void> _clearLegacyWorkspaceBestEffort() async {
    try {
      await _clearLegacyWorkspace();
      _legacyCleanupPending = false;
    } catch (_) {
      _legacyCleanupPending = true;
      // SQLite is authoritative after a successful workspace transaction.
    }
  }

  DatabaseWorkspace _toDatabaseWorkspace(WorkspaceSnapshot snapshot) {
    final completeSnapshot = snapshot.withCompleteProjectReferences();
    completeSnapshot.validate();
    return DatabaseWorkspace(
      entries: completeSnapshot.entries ?? const [],
      projects: completeSnapshot.projects ?? const [],
      activeSession: completeSnapshot.activeSession,
      weeklyGoalHours: completeSnapshot.weeklyGoalHours,
      weekStartsMonday: completeSnapshot.weekStartsMonday,
      remindersEnabled: completeSnapshot.remindersEnabled,
      includeDemoData: completeSnapshot.includeDemoData,
      initialized: completeSnapshot.workspaceInitialized,
    );
  }

  Future<String?> _asyncString(
    SharedPreferencesAsync preferences,
    String key,
  ) async {
    try {
      return await preferences.getString(key);
    } on TypeError {
      throw FormatException('Invalid saved preference: $key');
    }
  }

  Future<List<String>?> _asyncStringList(
    SharedPreferencesAsync preferences,
    String key,
  ) async {
    try {
      return await preferences.getStringList(key);
    } on TypeError {
      throw FormatException('Invalid saved preference: $key');
    }
  }

  Future<int?> _asyncInt(SharedPreferencesAsync preferences, String key) async {
    try {
      return await preferences.getInt(key);
    } on TypeError {
      throw FormatException('Invalid saved preference: $key');
    }
  }

  Future<bool?> _asyncBool(
    SharedPreferencesAsync preferences,
    String key,
  ) async {
    try {
      return await preferences.getBool(key);
    } on TypeError {
      throw FormatException('Invalid saved preference: $key');
    }
  }

  String? _legacyString(SharedPreferences preferences, String key) {
    try {
      return preferences.getString(key);
    } on TypeError {
      throw FormatException('Invalid saved preference: $key');
    }
  }

  List<String>? _legacyStringList(SharedPreferences preferences, String key) {
    try {
      return preferences.getStringList(key);
    } on TypeError {
      throw FormatException('Invalid saved preference: $key');
    }
  }

  int? _legacyInt(SharedPreferences preferences, String key) {
    try {
      return preferences.getInt(key);
    } on TypeError {
      throw FormatException('Invalid saved preference: $key');
    }
  }

  bool? _legacyBool(SharedPreferences preferences, String key) {
    try {
      return preferences.getBool(key);
    } on TypeError {
      throw FormatException('Invalid saved preference: $key');
    }
  }

  List<WorkEntry>? _decodeEntries(String? encodedEntries) {
    if (encodedEntries == null) return null;

    try {
      final decoded = jsonDecode(encodedEntries);
      if (decoded is! List) {
        throw const FormatException('Invalid saved entries');
      }

      final entries = decoded
          .map((value) {
            if (value is! Map) {
              throw const FormatException('Invalid work entry');
            }
            return WorkEntry.fromJson(Map<String, dynamic>.from(value));
          })
          .toList(growable: false);
      final ids = <String>{};
      if (entries.any((entry) => !ids.add(entry.id))) {
        throw const FormatException('Duplicate work entry id');
      }
      return entries;
    } catch (error) {
      if (error is FormatException) rethrow;
      throw const FormatException('Invalid saved entries');
    }
  }
}

@Deprecated('Use DriftWorkTrackerRepository for production storage.')
class SharedPreferencesWorkTrackerRepository
    extends DriftWorkTrackerRepository {
  SharedPreferencesWorkTrackerRepository({super.preferences});
}
