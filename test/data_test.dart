import 'dart:ffi';
import 'dart:io';
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/open.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'package:grove/data/grove_database.dart';
import 'package:grove/data/grove_repository.dart';
import 'package:grove/data/workspace_backup.dart';
import 'package:grove/main.dart';
import 'package:grove/models/work_entry.dart';
import 'package:grove/widgets/ui/grove_sliver_header.dart';

class _SetupRepository implements GroveRepository {
  _SetupRepository(this.snapshot);

  WorkspaceSnapshot snapshot;

  @override
  Future<WorkspaceSnapshot> load() async => snapshot;

  @override
  Future<void> saveWorkspace(WorkspaceSnapshot nextSnapshot) async {
    snapshot = nextSnapshot;
  }

  @override
  Future<void> clear() async {
    snapshot = const WorkspaceSnapshot(isInitialized: true);
  }
}

WorkEntry _entry({String id = 'entry-1'}) {
  return WorkEntry(
    id: id,
    title: 'Real work',
    project: 'Real project',
    duration: const Duration(minutes: 25),
    date: DateTime(2026, 8, 12),
    category: 'Build',
  );
}

void main() {
  if (Platform.isLinux) {
    open.overrideFor(
      OperatingSystem.linux,
      () => DynamicLibrary.open('libsqlite3.so.0'),
    );
  }

  test('round trips a complete JSON backup', () {
    final snapshot = WorkspaceSnapshot(
      entries: [
        _entry(),
        _entry(id: 'sample-1'),
      ],
      projects: ['Real project'],
      weekStartsMonday: false,
      remindersEnabled: true,
      reminderHour: 7,
      reminderMinute: 15,
      themeMode: 'dark',
      weeklyGoalHours: 35,
      isInitialized: true,
    );

    final restored = WorkspaceBackup.decode(WorkspaceBackup.encode(snapshot));

    expect(restored.entries, hasLength(2));
    expect(restored.projects, ['Real project']);
    expect(restored.weekStartsMonday, isFalse);
    expect(restored.remindersEnabled, isTrue);
    expect(restored.reminderHour, 7);
    expect(restored.reminderMinute, 15);
    expect(restored.themeMode, 'dark');
    expect(restored.weeklyGoalHours, 35);
  });

  test('rejects invalid and duplicate-project backups', () {
    expect(
      () => WorkspaceBackup.decode('{"version": 4}'),
      throwsFormatException,
    );
    expect(
      () => WorkspaceSnapshot.fromJson({
        'version': 4,
        'initialized': true,
        'entries': [],
        'projects': ['Real project', ' real project '],
        'weeklyGoalHours': 40,
        'weekStartsMonday': true,
        'remindersEnabled': false,
        'includeDemoData': false,
      }),
      throwsFormatException,
    );
    expect(
      () => WorkEntry.fromJson({
        ..._entry().toJson(),
        'durationSeconds': 1,
        'durationMinutes': 60,
      }),
      throwsFormatException,
    );
    expect(
      () => WorkEntry.fromJson({..._entry().toJson(), 'note': 42}),
      throwsFormatException,
    );
    expect(
      () => WorkspaceSnapshot.fromJson({
        'version': 6,
        'initialized': true,
        'entries': [],
        'projects': [],
        'weekStartsMonday': true,
        'remindersEnabled': 'not-a-bool',
      }),
      throwsFormatException,
    );
  });

  test(
    'stores a workspace in normalized SQLite tables and filters indexed data',
    () async {
      final database = GroveDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = DriftGroveRepository(database: database);
      final snapshot = WorkspaceSnapshot(
        entries: [
          _entry(),
          _entry(id: 'sample-1'),
        ],
        projects: ['Real project'],
        weeklyGoalHours: 40,
        isInitialized: true,
      );

      await repository.saveWorkspace(snapshot);
      final restored = await repository.load();
      final categorySearch = await database.queryEntries(search: 'Build');
      final wildcardSearch = await database.queryEntries(search: '%');

      expect(restored.entries, hasLength(2));
      expect(restored.projects, ['Real project']);
      expect(restored.weeklyGoalHours, 40);
      expect(categorySearch, hasLength(2));
      expect(wildcardSearch, isEmpty);
    },
  );

  test('migrates a schema v2 database by dropping removed columns', () async {
    final database = GroveDatabase(
      NativeDatabase.memory(
        setup: (raw) async {
          raw.execute(
            'CREATE TABLE work_entries ('
            'id TEXT NOT NULL PRIMARY KEY, '
            'title TEXT NOT NULL, '
            'project TEXT NOT NULL, '
            'duration_seconds INTEGER NOT NULL, '
            'date INTEGER NOT NULL, '
            'category TEXT NOT NULL, '
            'note TEXT NOT NULL, '
            'is_demo INTEGER NOT NULL DEFAULT 0)',
          );
          raw.execute(
            'CREATE TABLE projects ('
            'name TEXT NOT NULL PRIMARY KEY, '
            'sort_order INTEGER NOT NULL)',
          );
          raw.execute(
            'CREATE TABLE workspace_settings ('
            '`key` INTEGER NOT NULL PRIMARY KEY DEFAULT 1, '
            'weekly_goal_hours INTEGER NOT NULL, '
            'week_starts_monday INTEGER NOT NULL, '
            'reminders_enabled INTEGER NOT NULL, '
            'include_demo_data INTEGER NOT NULL, '
            'initialized INTEGER NOT NULL)',
          );
          raw.execute(
            'CREATE TABLE active_sessions ('
            '`key` INTEGER NOT NULL PRIMARY KEY DEFAULT 1, '
            'session_id TEXT NOT NULL, '
            'title TEXT NOT NULL, '
            'project TEXT NOT NULL, '
            'category TEXT NOT NULL, '
            'started_at INTEGER NOT NULL, '
            'elapsed_seconds INTEGER NOT NULL, '
            'resumed_at INTEGER)',
          );
          raw.execute(
            "INSERT INTO work_entries VALUES ('legacy-row', 'Legacy title', "
            "'Real project', 1500, "
            "strftime('%s','2026-08-12 00:00:00'), 'Build', 'note', 1)",
          );
          raw.execute(
            'INSERT INTO workspace_settings VALUES (1, 40, 1, 0, 1, 1)',
          );
          raw.execute("INSERT INTO projects VALUES ('Real project', 0)");
          raw.execute(
            "INSERT INTO active_sessions VALUES (1, 's1', 't', 'Real project', "
            "'Build', strftime('%s','2026-08-12 00:00:00'), 60, NULL)",
          );
          raw.execute('PRAGMA user_version = 2');
        },
      ),
    );
    addTearDown(database.close);

    final repository = DriftGroveRepository(database: database);
    final restored = await repository.load();

    expect(restored.entries, hasLength(1));
    expect(restored.entries!.single.title, 'Legacy title');
    expect(restored.projects, ['Real project']);
    final columns = await database
        .customSelect('PRAGMA table_info(work_entries)')
        .get();
    expect(columns, isNot(contains('is_demo')));
  });

  test(
    'prefers a complete legacy store over partial data in another store',
    () async {
      final legacyKey = 'work_tracker.workspace.v2';
      final legacy =
          WorkspaceSnapshot(
              entries: [_entry(id: 'legacy-complete')],
              projects: ['Real project'],
              weekStartsMonday: true,
              remindersEnabled: false,
              isInitialized: true,
            ).toJson()
            ..['version'] = 3
            ..remove('initialized')
            ..remove('includeDemoData')
            ..remove('weeklyGoalHours');
      final backend = InMemorySharedPreferencesAsync.withData({
        'work_tracker.weekly_goal_hours': 10,
      });
      SharedPreferencesAsyncPlatform.instance = backend;
      SharedPreferences.setMockInitialValues({legacyKey: jsonEncode(legacy)});
      final legacyPreferences = await SharedPreferences.getInstance();
      addTearDown(() {
        SharedPreferencesAsyncPlatform.instance = null;
      });

      final database = GroveDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = DriftGroveRepository(
        database: database,
        preferences: SharedPreferencesAsync(),
        legacyPreferences: Future.value(legacyPreferences),
      );

      final restored = await repository.load();

      expect(restored.entries?.single.id, 'legacy-complete');
    },
  );

  test(
    'migrates the legacy v3 snapshot into SQLite and clears old keys',
    () async {
      final legacyKey = 'work_tracker.workspace.v2';
      final legacy =
          WorkspaceSnapshot(
              entries: [_entry(id: 'seed-legacy')],
              projects: ['Real project'],
              weekStartsMonday: true,
              remindersEnabled: false,
              isInitialized: true,
            ).toJson()
            ..['version'] = 3
            ..remove('initialized')
            ..remove('includeDemoData')
            ..remove('weeklyGoalHours');
      final backend = InMemorySharedPreferencesAsync.withData({
        legacyKey: jsonEncode(legacy),
      });
      SharedPreferencesAsyncPlatform.instance = backend;
      addTearDown(() => SharedPreferencesAsyncPlatform.instance = null);

      final database = GroveDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = DriftGroveRepository(
        database: database,
        preferences: SharedPreferencesAsync(),
      );

      final restored = await repository.load();

      expect(restored.entries, isEmpty);
      expect(
        await SharedPreferencesAsync().getKeys(allowList: {legacyKey}),
        isEmpty,
      );
    },
  );

  test(
    'reads and removes the original SharedPreferences legacy store',
    () async {
      final legacyKey = 'work_tracker.workspace.v2';
      final legacy =
          WorkspaceSnapshot(
              entries: [_entry(id: 'legacy-entry')],
              projects: ['Real project'],
              weekStartsMonday: true,
              remindersEnabled: false,
              isInitialized: true,
            ).toJson()
            ..['version'] = 3
            ..remove('initialized')
            ..remove('includeDemoData')
            ..remove('weeklyGoalHours');
      SharedPreferences.setMockInitialValues({legacyKey: jsonEncode(legacy)});
      final legacyPreferences = await SharedPreferences.getInstance();

      final database = GroveDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = DriftGroveRepository(
        database: database,
        legacyPreferences: Future.value(legacyPreferences),
      );

      final restored = await repository.load();

      expect(restored.entries, hasLength(1));
      expect(legacyPreferences.containsKey(legacyKey), isFalse);
    },
  );

  test(
    'can recover from malformed legacy data by clearing the repository',
    () async {
      final backend = InMemorySharedPreferencesAsync.withData({
        'work_tracker.workspace.v2': '{not-json',
      });
      SharedPreferencesAsyncPlatform.instance = backend;
      addTearDown(() => SharedPreferencesAsyncPlatform.instance = null);

      final database = GroveDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = DriftGroveRepository(
        database: database,
        preferences: SharedPreferencesAsync(),
      );

      await expectLater(repository.load(), throwsFormatException);
      await repository.clear();
      await repository.saveWorkspace(
        const WorkspaceSnapshot(entries: [], projects: [], isInitialized: true),
      );
      expect((await repository.load()).entries, isEmpty);
    },
  );

  testWidgets('offers an explicit first-run workspace choice', (tester) async {
    final repository = _SetupRepository(
      const WorkspaceSnapshot(entries: [], projects: [], isInitialized: false),
    );

    await tester.pumpWidget(GroveApp(repository: repository));
    await tester.pumpAndSettle();

    expect(find.text('Start your workspace'), findsOneWidget);
    await tester.tap(find.text('Start your workspace'));
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byType(LedgerWordmark),
        matching: find.text('Grove'),
      ),
      findsOneWidget,
    );
    expect(repository.snapshot.isInitialized, isTrue);
    expect(repository.snapshot.entries, isEmpty);
  });

  group('legacy database file', () {
    late Directory directory;

    setUp(() async {
      directory = await Directory.systemTemp.createTemp('grove_database');
    });

    tearDown(() async {
      if (await directory.exists()) await directory.delete(recursive: true);
    });

    test('adopts the pre-rename database and its WAL sidecars', () async {
      final source = '${directory.path}/work_tracker.sqlite';
      await File(source).writeAsString('main');
      await File('$source-wal').writeAsString('wal');
      await File('$source-shm').writeAsString('shm');

      final target = '${directory.path}/grove.sqlite';
      await GroveDatabase.adoptLegacyDatabase(directory, target);

      expect(await File(target).readAsString(), 'main');
      expect(await File('$target-wal').readAsString(), 'wal');
      expect(await File('$target-shm').readAsString(), 'shm');
      expect(await File(source).exists(), isFalse);
      expect(await File('$source-wal').exists(), isFalse);
    });

    test('never overwrites an existing grove database', () async {
      await File('${directory.path}/work_tracker.sqlite').writeAsString('old');
      final target = '${directory.path}/grove.sqlite';
      await File(target).writeAsString('current');

      await GroveDatabase.adoptLegacyDatabase(directory, target);

      expect(await File(target).readAsString(), 'current');
    });

    test('does nothing without a legacy database', () async {
      final target = '${directory.path}/grove.sqlite';

      await GroveDatabase.adoptLegacyDatabase(directory, target);

      expect(await File(target).exists(), isFalse);
    });

    test('resumes from a partial copy', () async {
      final source = '${directory.path}/work_tracker.sqlite';
      await File(source).writeAsString('main');
      await File('$source-wal').writeAsString('wal');
      final target = '${directory.path}/grove.sqlite';
      await File('$target.migrating').writeAsString('truncated');

      await GroveDatabase.adoptLegacyDatabase(directory, target);

      expect(await File(target).readAsString(), 'main');
      expect(await File('$target-wal').readAsString(), 'wal');
    });
  });
}
