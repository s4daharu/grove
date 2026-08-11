import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/active_work_session.dart';
import '../models/work_entry.dart';

class WorkspaceSnapshot {
  const WorkspaceSnapshot({
    this.entries,
    this.projects,
    this.activeSession,
    this.weeklyGoalHours = 40,
    this.weekStartsMonday = true,
    this.remindersEnabled = false,
  });

  final List<WorkEntry>? entries;
  final List<String>? projects;
  final ActiveWorkSession? activeSession;
  final int weeklyGoalHours;
  final bool weekStartsMonday;
  final bool remindersEnabled;

  Map<String, dynamic> toJson() => {
    'version': 3,
    'entries': entries?.map((entry) => entry.toJson()).toList() ?? [],
    'projects': projects ?? [],
    'activeSession': activeSession?.toJson(),
    'weeklyGoalHours': weeklyGoalHours,
    'weekStartsMonday': weekStartsMonday,
    'remindersEnabled': remindersEnabled,
  };

  factory WorkspaceSnapshot.fromJson(Map<String, dynamic> json) {
    if ((json['version'] != 2 && json['version'] != 3) ||
        json['entries'] is! List ||
        json['projects'] is! List ||
        json['weeklyGoalHours'] is! num ||
        (json['weeklyGoalHours'] as num) !=
            (json['weeklyGoalHours'] as num).toInt() ||
        json['weekStartsMonday'] is! bool ||
        json['remindersEnabled'] is! bool) {
      throw const FormatException('Invalid workspace snapshot');
    }

    final entries = (json['entries'] as List)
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

    final projects = (json['projects'] as List)
        .map((value) {
          if (value is! String || value.trim().isEmpty) {
            throw const FormatException('Invalid project');
          }
          return value.trim();
        })
        .toList(growable: false);
    final activeSessionValue = json['activeSession'];
    if (json['version'] == 2 && activeSessionValue != null) {
      throw const FormatException('Invalid v2 active work session');
    }
    final activeSession = activeSessionValue == null
        ? null
        : activeSessionValue is Map
        ? ActiveWorkSession.fromJson(
            Map<String, dynamic>.from(activeSessionValue),
          )
        : throw const FormatException('Invalid active work session');

    return WorkspaceSnapshot(
      entries: entries,
      projects: projects,
      activeSession: activeSession,
      weeklyGoalHours: (json['weeklyGoalHours'] as num).toInt(),
      weekStartsMonday: json['weekStartsMonday'] as bool,
      remindersEnabled: json['remindersEnabled'] as bool,
    );
  }
}

abstract interface class WorkTrackerRepository {
  Future<WorkspaceSnapshot> load();

  Future<void> saveWorkspace(WorkspaceSnapshot snapshot);

  Future<void> clear();
}

class InMemoryWorkTrackerRepository implements WorkTrackerRepository {
  InMemoryWorkTrackerRepository({WorkspaceSnapshot? snapshot})
    : _snapshot = snapshot ?? const WorkspaceSnapshot();

  WorkspaceSnapshot _snapshot;

  @override
  Future<WorkspaceSnapshot> load() async => _snapshot;

  @override
  Future<void> saveWorkspace(WorkspaceSnapshot snapshot) async {
    _snapshot = snapshot;
  }

  @override
  Future<void> clear() async {
    _snapshot = const WorkspaceSnapshot();
  }
}

class SharedPreferencesWorkTrackerRepository implements WorkTrackerRepository {
  SharedPreferencesWorkTrackerRepository({SharedPreferencesAsync? preferences})
    : _preferences = preferences ?? SharedPreferencesAsync();

  static const _workspaceKey = 'work_tracker.workspace.v2';
  static const _entriesKey = 'work_tracker.entries.v1';
  static const _projectsKey = 'work_tracker.projects.v1';
  static const _weeklyGoalKey = 'work_tracker.weekly_goal_hours';
  static const _weekStartsMondayKey = 'work_tracker.week_starts_monday';
  static const _remindersEnabledKey = 'work_tracker.reminders_enabled';

  final SharedPreferencesAsync _preferences;

  @override
  Future<WorkspaceSnapshot> load() async {
    final encodedWorkspace = await _getString(_workspaceKey);
    if (encodedWorkspace != null) {
      final decoded = jsonDecode(encodedWorkspace);
      if (decoded is! Map) {
        throw const FormatException('Invalid workspace snapshot');
      }
      return WorkspaceSnapshot.fromJson(Map<String, dynamic>.from(decoded));
    }

    final encodedEntries = await _getString(_entriesKey);
    final projects = await _getStringList(_projectsKey);
    final weeklyGoalHours = await _getInt(_weeklyGoalKey);
    final weekStartsMonday = await _getBool(_weekStartsMondayKey);
    final remindersEnabled = await _getBool(_remindersEnabledKey);

    return WorkspaceSnapshot(
      entries: _decodeEntries(encodedEntries),
      projects: projects,
      weeklyGoalHours: weeklyGoalHours ?? 40,
      weekStartsMonday: weekStartsMonday ?? true,
      remindersEnabled: remindersEnabled ?? false,
    );
  }

  @override
  Future<void> saveWorkspace(WorkspaceSnapshot snapshot) {
    return _preferences.setString(_workspaceKey, jsonEncode(snapshot.toJson()));
  }

  @override
  Future<void> clear() async {
    await _preferences.clear(
      allowList: {
        _workspaceKey,
        _entriesKey,
        _projectsKey,
        _weeklyGoalKey,
        _weekStartsMondayKey,
        _remindersEnabledKey,
      },
    );
  }

  Future<String?> _getString(String key) async {
    try {
      return await _preferences.getString(key);
    } on TypeError {
      try {
        await _preferences.remove(key);
      } catch (_) {
        // The storage may be unavailable while handling the malformed value.
      }
      return null;
    }
  }

  Future<List<String>?> _getStringList(String key) async {
    try {
      return await _preferences.getStringList(key);
    } on TypeError {
      return null;
    }
  }

  Future<int?> _getInt(String key) async {
    try {
      return await _preferences.getInt(key);
    } on TypeError {
      return null;
    }
  }

  Future<bool?> _getBool(String key) async {
    try {
      return await _preferences.getBool(key);
    } on TypeError {
      return null;
    }
  }

  List<WorkEntry>? _decodeEntries(String? encodedEntries) {
    if (encodedEntries == null) return null;

    try {
      final decoded = jsonDecode(encodedEntries);
      if (decoded is! List) return null;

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
    } catch (_) {
      throw const FormatException('Invalid saved entries');
    }
  }
}
