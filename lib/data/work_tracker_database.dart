import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../models/active_work_session.dart';
import '../models/work_entry.dart';

part 'work_tracker_database.g.dart';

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
  BoolColumn get isDemo => boolean().withDefault(const Constant(false))();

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
  IntColumn get weeklyGoalHours => integer()();
  BoolColumn get weekStartsMonday => boolean()();
  BoolColumn get remindersEnabled => boolean()();
  BoolColumn get includeDemoData => boolean()();
  BoolColumn get initialized => boolean()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

class ActiveSessions extends Table {
  IntColumn get key => integer().withDefault(const Constant(1))();
  TextColumn get sessionId => text()();
  TextColumn get title => text()();
  TextColumn get project => text()();
  TextColumn get category => text()();
  DateTimeColumn get startedAt => dateTime()();
  IntColumn get elapsedSeconds => integer()();
  DateTimeColumn get resumedAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

class DatabaseWorkspace {
  const DatabaseWorkspace({
    required this.entries,
    required this.projects,
    required this.activeSession,
    required this.weeklyGoalHours,
    required this.weekStartsMonday,
    required this.remindersEnabled,
    required this.includeDemoData,
    required this.initialized,
  });

  final List<WorkEntry> entries;
  final List<String> projects;
  final ActiveWorkSession? activeSession;
  final int weeklyGoalHours;
  final bool weekStartsMonday;
  final bool remindersEnabled;
  final bool includeDemoData;
  final bool initialized;
}

@DriftDatabase(
  tables: [WorkEntries, Projects, WorkspaceSettings, ActiveSessions],
)
class WorkTrackerDatabase extends _$WorkTrackerDatabase {
  WorkTrackerDatabase(super.e);

  WorkTrackerDatabase.defaults() : super(driftDatabase(name: 'work_tracker'));

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
    },
    onUpgrade: (m, from, to) async {
      if (from < 1 && to >= 1) {
        await m.createAll();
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
    final sessionRows = await select(activeSessions).get();
    final session = sessionRows.isEmpty ? null : sessionRows.first;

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
              isDemo: entry.isDemo,
            ),
          )
          .toList(growable: false),
      projects: projectRows
          .map((project) => project.name)
          .toList(growable: false),
      activeSession: session == null
          ? null
          : ActiveWorkSession(
              id: session.sessionId,
              title: session.title,
              project: session.project,
              category: session.category,
              startedAt: session.startedAt,
              elapsed: Duration(seconds: session.elapsedSeconds),
              resumedAt: session.resumedAt,
            ),
      weeklyGoalHours: settings?.weeklyGoalHours ?? 40,
      weekStartsMonday: settings?.weekStartsMonday ?? true,
      remindersEnabled: settings?.remindersEnabled ?? false,
      includeDemoData: settings?.includeDemoData ?? false,
      initialized: settings?.initialized ?? false,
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
      if (!includeDemo) {
        final demoCondition = entry.isDemo.equals(false);
        condition = condition == null
            ? demoCondition
            : condition & demoCondition;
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
            isDemo: entry.isDemo,
          ),
        )
        .toList(growable: false);
  }

  Future<void> replaceWorkspace(DatabaseWorkspace workspace) async {
    await transaction(() async {
      await delete(workEntries).go();
      await delete(projects).go();
      await delete(activeSessions).go();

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
                  isDemo: Value(entry.isDemo),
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
          weeklyGoalHours: workspace.weeklyGoalHours,
          weekStartsMonday: workspace.weekStartsMonday,
          remindersEnabled: workspace.remindersEnabled,
          includeDemoData: workspace.includeDemoData,
          initialized: workspace.initialized,
        ),
      );

      final session = workspace.activeSession;
      if (session != null) {
        await into(activeSessions).insert(
          ActiveSessionsCompanion.insert(
            key: const Value(1),
            sessionId: session.id,
            title: session.title,
            project: session.project,
            category: session.category,
            startedAt: session.startedAt,
            elapsedSeconds: session.elapsed.inSeconds,
            resumedAt: Value(session.resumedAt),
          ),
        );
      }
    });
  }

  Future<void> clearWorkspace() async {
    await transaction(() async {
      await delete(workEntries).go();
      await delete(projects).go();
      await delete(activeSessions).go();
      await delete(workspaceSettings).go();
    });
  }

  Future<void> markInitialized(DatabaseWorkspace workspace) async {
    await into(workspaceSettings).insertOnConflictUpdate(
      WorkspaceSettingsCompanion.insert(
        key: const Value(1),
        weeklyGoalHours: workspace.weeklyGoalHours,
        weekStartsMonday: workspace.weekStartsMonday,
        remindersEnabled: workspace.remindersEnabled,
        includeDemoData: workspace.includeDemoData,
        initialized: true,
      ),
    );
  }
}
