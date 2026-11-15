import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../models/work_entry.dart';

part 'grove_database.g.dart';

@DataClassName('WorkEntryRow')
@TableIndex(name: 'work_entries_date', columns: {#date})
@TableIndex(name: 'work_entries_project', columns: {#project})
@TableIndex(name: 'work_entries_category', columns: {#category})
@TableIndex(name: 'work_entries_title', columns: {#title})
class WorkEntries extends Table {
  TextColumn get id => text()();
  TextColumn get title => text()();
  TextColumn get project => text()();
  IntColumn get durationSeconds => integer()();
  DateTimeColumn get date => dateTime()();
  TextColumn get category => text()();
  TextColumn get note => text()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class Projects extends Table {
  TextColumn get name => text()();
  IntColumn get sortOrder => integer()();

  @override
  Set<Column<Object>> get primaryKey => {name};
}

class WorkspaceSettings extends Table {
  IntColumn get key => integer().withDefault(const Constant(1))();
  BoolColumn get weekStartsMonday => boolean()();
  BoolColumn get remindersEnabled => boolean()();
  IntColumn get reminderHour => integer().withDefault(const Constant(18))();
  IntColumn get reminderMinute => integer().withDefault(const Constant(30))();
  TextColumn get themeMode => text().withDefault(const Constant('system'))();
  IntColumn get weeklyGoalHours => integer().withDefault(const Constant(0))();
  BoolColumn get initialized => boolean()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

class DatabaseWorkspace {
  const DatabaseWorkspace({
    required this.entries,
    required this.projects,
    required this.weekStartsMonday,
    required this.remindersEnabled,
    required this.reminderHour,
    required this.reminderMinute,
    required this.themeMode,
    this.weeklyGoalHours = 0,
    required this.initialized,
  });

  final List<WorkEntry> entries;
  final List<String> projects;
  final bool weekStartsMonday;
  final bool remindersEnabled;
  final int reminderHour;
  final int reminderMinute;
  final String themeMode;
  final int weeklyGoalHours;
  final bool initialized;
}

@DriftDatabase(
  tables: [WorkEntries, Projects, WorkspaceSettings],
)
class GroveDatabase extends _$GroveDatabase {
  GroveDatabase(super.e);

  GroveDatabase.defaults()
    : super(
        driftDatabase(
          name: databaseName,
          native: DriftNativeOptions(databasePath: _resolveDatabasePath),
        ),
      );

  /// Base name of the SQLite file this release opens.
  static const databaseName = 'grove';

  /// Base name used before the app was renamed to Grove. The old file is
  /// adopted once so work logged before the rename stays available.
  static const legacyDatabaseName = 'work_tracker';

  static Future<String> _resolveDatabasePath() async {
    final directory = await getApplicationDocumentsDirectory();
    final target = '${directory.path}/$databaseName.sqlite';
    try {
      await adoptLegacyDatabase(directory, target);
    } catch (error) {
      debugPrint('Unable to adopt the legacy database file: $error');
    }
    return target;
  }

  /// Copies `<legacy>.sqlite` and its WAL sidecars to [target] when [target]
  /// does not exist yet.
  ///
  /// The main file is published last, so an interrupted copy is retried on the
  /// next launch instead of opening a half-written database. The pre-rename
  /// files are removed once the copy is complete so the workspace is not kept
  /// on disk twice (and resetting the workspace really clears it).
  @visibleForTesting
  static Future<void> adoptLegacyDatabase(
    Directory directory,
    String target,
  ) async {
    if (await File(target).exists()) return;
    final source = '${directory.path}/$legacyDatabaseName.sqlite';
    if (!await File(source).exists()) return;

    const suffixes = ['-shm', '-wal', ''];
    for (final suffix in suffixes) {
      final part = File('$source$suffix');
      if (!await part.exists()) continue;
      final staged = File('$target.migrating$suffix');
      if (await staged.exists()) await staged.delete();
      await part.copy(staged.path);
    }
    for (final suffix in suffixes) {
      final staged = File('$target.migrating$suffix');
      if (!await staged.exists()) continue;
      final published = File('$target$suffix');
      if (await published.exists()) await published.delete();
      await staged.rename(published.path);
    }
    for (final suffix in suffixes) {
      final original = File('$source$suffix');
      if (!await original.exists()) continue;
      try {
        await original.delete();
      } catch (error) {
        debugPrint('Unable to remove the legacy database file: $error');
      }
    }
  }

  @override
  int get schemaVersion => 5;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
    },
    onUpgrade: (m, from, to) async {
      if (from < 1 && to >= 1) {
        await m.createAll();
      }
      if (from < 2) {
        await m.deleteTable('active_sessions');
      }
      if (from < 3) {
        await customStatement(
          'ALTER TABLE work_entries DROP COLUMN is_demo',
        );
        await customStatement(
          'ALTER TABLE workspace_settings DROP COLUMN weekly_goal_hours',
        );
        await customStatement(
          'ALTER TABLE workspace_settings DROP COLUMN include_demo_data',
        );
      }
      if (from < 4) {
        await customStatement(
          'ALTER TABLE workspace_settings ADD COLUMN reminder_hour INTEGER NOT NULL DEFAULT 18',
        );
        await customStatement(
          'ALTER TABLE workspace_settings ADD COLUMN reminder_minute INTEGER NOT NULL DEFAULT 30',
        );
        await customStatement(
          "ALTER TABLE workspace_settings ADD COLUMN theme_mode TEXT NOT NULL DEFAULT 'system'",
        );
      }
      if (from < 5) {
        await customStatement(
          'ALTER TABLE workspace_settings ADD COLUMN weekly_goal_hours INTEGER NOT NULL DEFAULT 0',
        );
      }
    },
  );

  Future<DatabaseWorkspace> readWorkspace() async {
    final entryRows = await select(workEntries).get();
    final projectRows = await (select(
      projects,
    )..orderBy([(project) => OrderingTerm.asc(project.sortOrder)])).get();
    final settingsRows = await select(workspaceSettings).get();
    final settings = settingsRows.isEmpty ? null : settingsRows.first;

    return DatabaseWorkspace(
      entries: entryRows
          .map(
            (entry) => WorkEntry(
              id: entry.id,
              title: entry.title,
              project: entry.project,
              duration: Duration(seconds: entry.durationSeconds),
              date: calendarDate(entry.date),
              category: entry.category,
              note: entry.note,
            ),
          )
          .toList(growable: false),
      projects: projectRows
          .map((project) => project.name)
          .toList(growable: false),
      weekStartsMonday: settings?.weekStartsMonday ?? true,
      remindersEnabled: settings?.remindersEnabled ?? false,
      reminderHour: settings?.reminderHour ?? 18,
      reminderMinute: settings?.reminderMinute ?? 30,
      themeMode: settings?.themeMode ?? 'system',
      weeklyGoalHours: settings?.weeklyGoalHours ?? 0,
      initialized: settings?.initialized ?? false,
    );
  }

  Future<List<WorkEntry>> queryEntries({
    DateTime? from,
    DateTime? through,
    String? project,
    String? category,
    String? search,
  }) async {
    final query = select(workEntries);
    query.where((entry) {
      Expression<bool>? condition;
      if (from != null) {
        condition = entry.date.isBiggerOrEqualValue(calendarDate(from));
      }
      if (through != null) {
        final throughDate = calendarDate(through);
        final end = DateTime(
          throughDate.year,
          throughDate.month,
          throughDate.day + 1,
        );
        final throughCondition = entry.date.isSmallerThanValue(end);
        condition = condition == null
            ? throughCondition
            : condition & throughCondition;
      }
      if (project != null && project.trim().isNotEmpty) {
        final projectCondition = entry.project.equals(project.trim());
        condition = condition == null
            ? projectCondition
            : condition & projectCondition;
      }
      if (category != null && category.trim().isNotEmpty) {
        final categoryCondition = entry.category.equals(category.trim());
        condition = condition == null
            ? categoryCondition
            : condition & categoryCondition;
      }
      if (search != null && search.trim().isNotEmpty) {
        const escape = '\\';
        final escapedSearch = search
            .trim()
            .replaceAll(escape, '$escape$escape')
            .replaceAll('%', '$escape%')
            .replaceAll('_', '${escape}_');
        final pattern = '%$escapedSearch%';
        final searchCondition =
            entry.title.like(pattern, escapeChar: escape) |
            entry.project.like(pattern, escapeChar: escape) |
            entry.category.like(pattern, escapeChar: escape) |
            entry.note.like(pattern, escapeChar: escape);
        condition = condition == null
            ? searchCondition
            : condition & searchCondition;
      }
      return condition ?? const Constant(true);
    });
    query.orderBy([(entry) => OrderingTerm.desc(entry.date)]);
    final rows = await query.get();
    return rows
        .map(
          (entry) => WorkEntry(
            id: entry.id,
            title: entry.title,
            project: entry.project,
            duration: Duration(seconds: entry.durationSeconds),
            date: calendarDate(entry.date),
            category: entry.category,
            note: entry.note,
          ),
        )
        .toList(growable: false);
  }

  Future<void> replaceWorkspace(DatabaseWorkspace workspace) async {
    await transaction(() async {
      await delete(workEntries).go();
      await delete(projects).go();

      await batch((batch) {
        batch.insertAll(
          workEntries,
          workspace.entries
              .map(
                (entry) => WorkEntriesCompanion.insert(
                  id: entry.id,
                  title: entry.title,
                  project: entry.project,
                  durationSeconds: entry.duration.inSeconds,
                  date: calendarDate(entry.date),
                  category: entry.category,
                  note: entry.note,
                ),
              )
              .toList(growable: false),
        );
        batch.insertAll(
          projects,
          workspace.projects
              .asMap()
              .entries
              .map(
                (project) => ProjectsCompanion.insert(
                  name: project.value,
                  sortOrder: project.key,
                ),
              )
              .toList(growable: false),
        );
      });

      await into(workspaceSettings).insertOnConflictUpdate(
        WorkspaceSettingsCompanion.insert(
          key: const Value(1),
          weekStartsMonday: workspace.weekStartsMonday,
          remindersEnabled: workspace.remindersEnabled,
          reminderHour: Value(workspace.reminderHour),
          reminderMinute: Value(workspace.reminderMinute),
          themeMode: Value(workspace.themeMode),
          weeklyGoalHours: Value(workspace.weeklyGoalHours),
          initialized: workspace.initialized,
        ),
      );
    });
  }

  Future<void> clearWorkspace() async {
    await transaction(() async {
      await delete(workEntries).go();
      await delete(projects).go();
      await delete(workspaceSettings).go();
    });
  }

  Future<void> markInitialized(DatabaseWorkspace workspace) async {
    await into(workspaceSettings).insertOnConflictUpdate(
      WorkspaceSettingsCompanion.insert(
        key: const Value(1),
        weekStartsMonday: workspace.weekStartsMonday,
        remindersEnabled: workspace.remindersEnabled,
        reminderHour: Value(workspace.reminderHour),
        reminderMinute: Value(workspace.reminderMinute),
        themeMode: Value(workspace.themeMode),
        weeklyGoalHours: Value(workspace.weeklyGoalHours),
        initialized: true,
      ),
    );
  }
}
