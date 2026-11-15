import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/work_entry.dart';
import 'grove_database.dart';

class WorkspaceSnapshot {
  const WorkspaceSnapshot({
    this.entries,
    this.projects,
    this.weekStartsMonday = true,
    this.remindersEnabled = false,
    this.reminderHour = 18,
    this.reminderMinute = 30,
    this.themeMode = 'system',
    this.weeklyGoalHours = 0,
    this.isInitialized = true,
  });

  final List<WorkEntry>? entries;
  final List<String>? projects;
  final bool weekStartsMonday;
  final bool remindersEnabled;
  final int reminderHour;
  final int reminderMinute;
  final String themeMode;
  final int weeklyGoalHours;
  final bool? isInitialized;

  bool get workspaceInitialized =>
      isInitialized ?? (entries != null || projects != null);

  void validate() {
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

    if (projects != null) {
      for (final entry in entries ?? const <WorkEntry>[]) {
        if (!projectKeys.contains(entry.project.trim().toLowerCase())) {
          throw const FormatException(
            'Work entry references an unknown project',
          );
        }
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

    return copyWith(
      entries: normalizedEntries,
      projects: completeProjects,
    );
  }

  WorkspaceSnapshot copyWith({
    List<WorkEntry>? entries,
    List<String>? projects,
    bool? weekStartsMonday,
    bool? remindersEnabled,
    int? reminderHour,
    int? reminderMinute,
    String? themeMode,
    int? weeklyGoalHours,
    bool? isInitialized,
  }) {
    return WorkspaceSnapshot(
      entries: entries ?? this.entries,
      projects: projects ?? this.projects,
      weekStartsMonday: weekStartsMonday ?? this.weekStartsMonday,
      remindersEnabled: remindersEnabled ?? this.remindersEnabled,
      reminderHour: reminderHour ?? this.reminderHour,
      reminderMinute: reminderMinute ?? this.reminderMinute,
      themeMode: themeMode ?? this.themeMode,
      weeklyGoalHours: weeklyGoalHours ?? this.weeklyGoalHours,
      isInitialized: isInitialized ?? this.isInitialized,
    );
  }

  Map<String, dynamic> toJson() {
    final completeSnapshot = withCompleteProjectReferences();
    completeSnapshot.validate();
    return {
      'version': 7,
      'initialized': completeSnapshot.workspaceInitialized,
      'entries':
          completeSnapshot.entries?.map((entry) => entry.toJson()).toList() ??
          [],
      'projects': completeSnapshot.projects ?? [],
      'weekStartsMonday': completeSnapshot.weekStartsMonday,
      'remindersEnabled': completeSnapshot.remindersEnabled,
      'reminderHour': completeSnapshot.reminderHour,
      'reminderMinute': completeSnapshot.reminderMinute,
      'themeMode': completeSnapshot.themeMode,
      'weeklyGoalHours': completeSnapshot.weeklyGoalHours,
    };
  }

  factory WorkspaceSnapshot.fromJson(Map<String, dynamic> json) {
    final version = json['version'];
    final initializedValue = json['initialized'];
    final reminderHour = json['reminderHour'];
    final reminderMinute = json['reminderMinute'];
    final themeModeValue = json['themeMode'];
    final weeklyGoalHoursValue = json['weeklyGoalHours'];
    if ((version != 2 &&
            version != 3 &&
            version != 4 &&
            version != 5 &&
            version != 6 &&
            version != 7) ||
        json['entries'] is! List ||
        json['projects'] is! List ||
        json['weekStartsMonday'] is! bool ||
        json['remindersEnabled'] is! bool ||
        version >= 4 && initializedValue is! bool ||
        initializedValue != null && initializedValue is! bool ||
        reminderHour != null &&
            (reminderHour is! num ||
                reminderHour != reminderHour.toInt() ||
                reminderHour < 0 ||
                reminderHour > 23) ||
        reminderMinute != null &&
            (reminderMinute is! num ||
                reminderMinute != reminderMinute.toInt() ||
                reminderMinute < 0 ||
                reminderMinute > 59) ||
        themeModeValue != null && themeModeValue is! String ||
        weeklyGoalHoursValue != null &&
            (weeklyGoalHoursValue is! num ||
                weeklyGoalHoursValue != weeklyGoalHoursValue.toInt() ||
                weeklyGoalHoursValue < 0 ||
                weeklyGoalHoursValue > 168)) {
      throw const FormatException('Invalid workspace snapshot');
    }

    final entries = (json['entries'] as List)
        .map((value) {
          if (value is! Map) {
            throw const FormatException('Invalid work entry');
          }
          return WorkEntry.fromJson(Map<String, dynamic>.from(value));
        })
        .where((entry) => !entry.id.startsWith('seed-'))
        .toList(growable: false);

    final projects = (json['projects'] as List)
        .map((value) {
          if (value is! String || value.trim().isEmpty) {
            throw const FormatException('Invalid project');
          }
          return value.trim();
        })
        .toList(growable: false);

    final snapshot = WorkspaceSnapshot(
      entries: entries,
      projects: projects,
      weekStartsMonday: json['weekStartsMonday'] as bool,
      remindersEnabled: json['remindersEnabled'] as bool,
      reminderHour: (reminderHour as num?)?.toInt() ?? 18,
      reminderMinute: (reminderMinute as num?)?.toInt() ?? 30,
      themeMode: themeModeValue as String? ?? 'system',
      weeklyGoalHours: (weeklyGoalHoursValue is num)
          ? weeklyGoalHoursValue.toInt()
          : 0,
      isInitialized: initializedValue as bool? ?? true,
    );
    final completeSnapshot = snapshot.withCompleteProjectReferences();
    completeSnapshot.validate();
    return completeSnapshot;
  }
}

abstract interface class GroveRepository {
  Future<WorkspaceSnapshot> load();

  Future<void> saveWorkspace(WorkspaceSnapshot snapshot);

  Future<void> clear();
}

abstract interface class GroveQueryRepository {
  Future<List<WorkEntry>> queryEntries({
    DateTime? from,
    DateTime? through,
    String? project,
    String? category,
    String? search,
  });
}

class InMemoryGroveRepository implements GroveRepository {
  InMemoryGroveRepository({WorkspaceSnapshot? snapshot})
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
    this.entries,
    this.projects,
    this.weekStartsMonday,
    this.remindersEnabled,
  }) : snapshot = null;

  const _LegacyWorkspaceCandidate.fromSnapshot(this.snapshot)
    : entries = null,
      projects = null,
      weekStartsMonday = null,
      remindersEnabled = null;

  final WorkspaceSnapshot? snapshot;
  final List<WorkEntry>? entries;
  final List<String>? projects;
  final bool? weekStartsMonday;
  final bool? remindersEnabled;

  WorkspaceSnapshot toSnapshot() {
    final completeSnapshot = snapshot;
    if (completeSnapshot != null) return completeSnapshot;
    return WorkspaceSnapshot(
      entries: entries,
      projects: projects,
      weekStartsMonday: weekStartsMonday ?? true,
      remindersEnabled: remindersEnabled ?? false,
      isInitialized: true,
    );
  }
}

class DriftGroveRepository
    implements GroveRepository, GroveQueryRepository {
  DriftGroveRepository({
    GroveDatabase? database,
    SharedPreferencesAsync? preferences,
    Future<SharedPreferences>? legacyPreferences,
  }) : _database = database ?? GroveDatabase.defaults(),
       _preferences =
           preferences ?? (database == null ? SharedPreferencesAsync() : null),
       _legacyPreferences =
           legacyPreferences ??
           (database == null ? SharedPreferences.getInstance() : null);

  static const _workspaceKey = 'grove.workspace.v2';
  static const _entriesKey = 'grove.entries.v1';
  static const _projectsKey = 'grove.projects.v1';
  static const _weeklyGoalKey = 'grove.weekly_goal_hours';
  static const _weekStartsMondayKey = 'grove.week_starts_monday';
  static const _remindersEnabledKey = 'grove.reminders_enabled';

  /// Workspace keys as they were stored before the app was renamed to Grove,
  /// mapped to their current names. They are still read and cleared so an
  /// upgrade keeps the pending snapshot.
  static const _preRenameKeys = {
    'work_tracker.workspace.v2': _workspaceKey,
    'work_tracker.entries.v1': _entriesKey,
    'work_tracker.projects.v1': _projectsKey,
    'work_tracker.weekly_goal_hours': _weeklyGoalKey,
    'work_tracker.week_starts_monday': _weekStartsMondayKey,
    'work_tracker.reminders_enabled': _remindersEnabledKey,
  };

  static const _legacyKeys = {
    _workspaceKey,
    _entriesKey,
    _projectsKey,
    _weeklyGoalKey,
    _weekStartsMondayKey,
    _remindersEnabledKey,
  };

  static final _preRenameKeyFor = {
    for (final entry in _preRenameKeys.entries) entry.value: entry.key,
  };

  static final _allLegacyKeys = {
    ..._legacyKeys,
    ..._preRenameKeys.keys,
  };

  final GroveDatabase _database;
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
      weekStartsMonday: workspace.weekStartsMonday,
      remindersEnabled: workspace.remindersEnabled,
      reminderHour: workspace.reminderHour,
      reminderMinute: workspace.reminderMinute,
      themeMode: workspace.themeMode,
      weeklyGoalHours: workspace.weeklyGoalHours,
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
  }) async {
    await _ensureReady();
    return _database.queryEntries(
      from: from,
      through: through,
      project: project,
      category: category,
      search: search,
    );
  }

  Future<void> _migrateLegacyWorkspace() async {
    final current = await _database.readWorkspace();
    if (current.initialized) {
      await _clearLegacyWorkspaceBestEffort();
      return;
    }

    if (current.entries.isNotEmpty || current.projects.isNotEmpty) {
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
      final keys = await preferences.getKeys(allowList: _allLegacyKeys);
      if (keys.isNotEmpty) {
        await readCandidate(_readAsyncLegacyWorkspace(preferences));
      }
    }

    final legacyPreferences = _legacyPreferences == null
        ? null
        : await _legacyPreferences;
    if (legacyPreferences != null &&
        legacyPreferences.getKeys().intersection(_allLegacyKeys).isNotEmpty) {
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
    final encodedWorkspace = await _asyncStringFor(preferences, _workspaceKey);
    if (encodedWorkspace != null) {
      final decoded = jsonDecode(encodedWorkspace);
      if (decoded is! Map) {
        throw const FormatException('Invalid workspace snapshot');
      }
      return _LegacyWorkspaceCandidate.fromSnapshot(
        WorkspaceSnapshot.fromJson(Map<String, dynamic>.from(decoded)),
      );
    }

    return _LegacyWorkspaceCandidate(
      entries: _decodeEntries(await _asyncStringFor(preferences, _entriesKey)),
      projects: await _asyncStringListFor(preferences, _projectsKey),
      weekStartsMonday: await _asyncBoolFor(preferences, _weekStartsMondayKey),
      remindersEnabled: await _asyncBoolFor(preferences, _remindersEnabledKey),
    );
  }

  Future<_LegacyWorkspaceCandidate> _readLegacyPreferencesWorkspace(
    SharedPreferences preferences,
  ) async {
    final encodedWorkspace = _legacyStringFor(preferences, _workspaceKey);
    if (encodedWorkspace != null) {
      final decoded = jsonDecode(encodedWorkspace);
      if (decoded is! Map) {
        throw const FormatException('Invalid workspace snapshot');
      }
      return _LegacyWorkspaceCandidate.fromSnapshot(
        WorkspaceSnapshot.fromJson(Map<String, dynamic>.from(decoded)),
      );
    }

    return _LegacyWorkspaceCandidate(
      entries: _decodeEntries(_legacyStringFor(preferences, _entriesKey)),
      projects: _legacyStringListFor(preferences, _projectsKey),
      weekStartsMonday: _legacyBoolFor(preferences, _weekStartsMondayKey),
      remindersEnabled: _legacyBoolFor(preferences, _remindersEnabledKey),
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
    bool? weekStartsMonday;
    bool? remindersEnabled;
    for (final candidate in candidates) {
      entries ??= candidate.entries;
      projects ??= candidate.projects;
      weekStartsMonday ??= candidate.weekStartsMonday;
      remindersEnabled ??= candidate.remindersEnabled;
    }

    return _validateLegacyWorkspace(
      WorkspaceSnapshot(
        entries: entries,
        projects: projects,
        weekStartsMonday: weekStartsMonday ?? true,
        remindersEnabled: remindersEnabled ?? false,
        isInitialized: true,
      ),
    );
  }

  WorkspaceSnapshot _validateLegacyWorkspace(WorkspaceSnapshot snapshot) {
    final normalized = snapshot.withCompleteProjectReferences();
    normalized.validate();
    return normalized;
  }

  Future<void> _clearLegacyWorkspace() async {
    Object? firstError;
    StackTrace? firstStackTrace;
    try {
      await _preferences?.clear(allowList: _allLegacyKeys);
    } catch (error, stackTrace) {
      firstError ??= error;
      firstStackTrace ??= stackTrace;
    }
    final legacyPreferences = _legacyPreferences == null
        ? null
        : await _legacyPreferences;
    if (legacyPreferences != null) {
      for (final key in _allLegacyKeys) {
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
      projects: completeSnapshot.projects ?? [],
      weekStartsMonday: completeSnapshot.weekStartsMonday,
      remindersEnabled: completeSnapshot.remindersEnabled,
      reminderHour: completeSnapshot.reminderHour,
      reminderMinute: completeSnapshot.reminderMinute,
      themeMode: completeSnapshot.themeMode,
      weeklyGoalHours: completeSnapshot.weeklyGoalHours,
      initialized: completeSnapshot.workspaceInitialized,
    );
  }

  /// Reads [key], falling back to the name it had before the Grove rename.
  Future<String?> _asyncStringFor(
    SharedPreferencesAsync preferences,
    String key,
  ) async {
    return await _asyncString(preferences, key) ??
        await _asyncString(preferences, _preRenameKeyFor[key] ?? key);
  }

  Future<List<String>?> _asyncStringListFor(
    SharedPreferencesAsync preferences,
    String key,
  ) async {
    return await _asyncStringList(preferences, key) ??
        await _asyncStringList(preferences, _preRenameKeyFor[key] ?? key);
  }

  Future<bool?> _asyncBoolFor(
    SharedPreferencesAsync preferences,
    String key,
  ) async {
    return await _asyncBool(preferences, key) ??
        await _asyncBool(preferences, _preRenameKeyFor[key] ?? key);
  }

  String? _legacyStringFor(SharedPreferences preferences, String key) {
    return _legacyString(preferences, key) ??
        _legacyString(preferences, _preRenameKeyFor[key] ?? key);
  }

  List<String>? _legacyStringListFor(
    SharedPreferences preferences,
    String key,
  ) {
    return _legacyStringList(preferences, key) ??
        _legacyStringList(preferences, _preRenameKeyFor[key] ?? key);
  }

  bool? _legacyBoolFor(SharedPreferences preferences, String key) {
    return _legacyBool(preferences, key) ??
        _legacyBool(preferences, _preRenameKeyFor[key] ?? key);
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
          .where((entry) => !entry.id.startsWith('seed-'))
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

@Deprecated('Use DriftGroveRepository for production storage.')
class SharedPreferencesGroveRepository
    extends DriftGroveRepository {
  SharedPreferencesGroveRepository({super.preferences});
}
