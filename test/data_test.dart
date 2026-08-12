import 'dart:ffi';
import 'dart:io';
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/open.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'package:work_tracker/data/work_tracker_database.dart';
import 'package:work_tracker/data/work_tracker_repository.dart';
import 'package:work_tracker/data/workspace_backup.dart';
import 'package:work_tracker/main.dart';
import 'package:work_tracker/models/active_work_session.dart';
import 'package:work_tracker/models/work_entry.dart';

class _SetupRepository implements WorkTrackerRepository {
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

WorkEntry _entry({bool isDemo = false, String id = 'entry-1'}) {
  return WorkEntry(
    id: id,
    title: isDemo ? 'Sample work' : 'Real work',
    project: isDemo ? 'Sample project' : 'Real project',
    duration: const Duration(minutes: 25),
    date: DateTime(2026, 8, 12),
    category: 'Build',
    isDemo: isDemo,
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
    final session = ActiveWorkSession(
      id: 'timer-1',
      title: 'Continue migration',
      project: 'Real project',
      category: 'Build',
      startedAt: DateTime(2026, 8, 12, 9),
      elapsed: const Duration(minutes: 12),
      resumedAt: DateTime(2026, 8, 12, 9, 10),
    );
    final snapshot = WorkspaceSnapshot(
      entries: [
        _entry(),
        _entry(isDemo: true, id: 'sample-1'),
      ],
      projects: ['Real project', 'Sample project'],
      activeSession: session,
      weeklyGoalHours: 30,
      weekStartsMonday: false,
      remindersEnabled: true,
      includeDemoData: true,
      isInitialized: true,
    );

    final restored = WorkspaceBackup.decode(WorkspaceBackup.encode(snapshot));

    expect(restored.entries, hasLength(2));
    expect(restored.entries!.last.isDemo, isTrue);
    expect(restored.projects, ['Real project', 'Sample project']);
    expect(restored.activeSession?.elapsed, const Duration(minutes: 12));
    expect(restored.weeklyGoalHours, 30);
    expect(restored.weekStartsMonday, isFalse);
    expect(restored.remindersEnabled, isTrue);
    expect(restored.includeDemoData, isTrue);
    expect(restored.activeSession?.toJson()['startedAt'], endsWith('Z'));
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
        'version': 4,
        'initialized': true,
        'entries': [],
        'projects': [],
        'weeklyGoalHours': 0,
        'weekStartsMonday': true,
        'remindersEnabled': false,
        'includeDemoData': false,
      }),
      throwsFormatException,
    );
  });

  test(
    'stores a workspace in normalized SQLite tables and filters indexed data',
    () async {
      final database = WorkTrackerDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = DriftWorkTrackerRepository(database: database);
      final snapshot = WorkspaceSnapshot(
        entries: [
          _entry(),
          _entry(isDemo: true, id: 'sample-1'),
        ],
        projects: ['Real project', 'Sample project'],
        weeklyGoalHours: 35,
        isInitialized: true,
      );

      await repository.saveWorkspace(snapshot);
      final restored = await repository.load();
      final visible = await database.queryEntries(includeDemo: false);
      final categorySearch = await database.queryEntries(search: 'Build');
      final wildcardSearch = await database.queryEntries(search: '%');

      expect(restored.entries, hasLength(2));
      expect(restored.projects, ['Real project', 'Sample project']);
      expect(restored.weeklyGoalHours, 35);
      expect(visible, hasLength(1));
      expect(visible.single.isDemo, isFalse);
      expect(categorySearch, hasLength(2));
      expect(wildcardSearch, isEmpty);
    },
  );

  test(
    'prefers a complete legacy store over partial data in another store',
    () async {
      final legacyKey = 'work_tracker.workspace.v2';
      final legacy =
          WorkspaceSnapshot(
              entries: [_entry(id: 'legacy-complete')],
              projects: ['Real project'],
              weeklyGoalHours: 20,
              isInitialized: true,
            ).toJson()
            ..['version'] = 3
            ..remove('initialized')
            ..remove('includeDemoData');
      final backend = InMemorySharedPreferencesAsync.withData({
        'work_tracker.weekly_goal_hours': 10,
      });
      SharedPreferencesAsyncPlatform.instance = backend;
      SharedPreferences.setMockInitialValues({legacyKey: jsonEncode(legacy)});
      final legacyPreferences = await SharedPreferences.getInstance();
      addTearDown(() {
        SharedPreferencesAsyncPlatform.instance = null;
      });

      final database = WorkTrackerDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = DriftWorkTrackerRepository(
        database: database,
        preferences: SharedPreferencesAsync(),
        legacyPreferences: Future.value(legacyPreferences),
      );

      final restored = await repository.load();

      expect(restored.entries?.single.id, 'legacy-complete');
      expect(restored.weeklyGoalHours, 20);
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
              weeklyGoalHours: 25,
              isInitialized: true,
            ).toJson()
            ..['version'] = 3
            ..remove('initialized')
            ..remove('includeDemoData');
      final backend = InMemorySharedPreferencesAsync.withData({
        legacyKey: jsonEncode(legacy),
      });
      SharedPreferencesAsyncPlatform.instance = backend;
      addTearDown(() => SharedPreferencesAsyncPlatform.instance = null);

      final database = WorkTrackerDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = DriftWorkTrackerRepository(
        database: database,
        preferences: SharedPreferencesAsync(),
      );

      final restored = await repository.load();

      expect(restored.entries, hasLength(1));
      expect(restored.entries!.single.isDemo, isTrue);
      expect(restored.weeklyGoalHours, 25);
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
              weeklyGoalHours: 20,
              isInitialized: true,
            ).toJson()
            ..['version'] = 3
            ..remove('initialized')
            ..remove('includeDemoData');
      SharedPreferences.setMockInitialValues({legacyKey: jsonEncode(legacy)});
      final legacyPreferences = await SharedPreferences.getInstance();

      final database = WorkTrackerDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = DriftWorkTrackerRepository(
        database: database,
        legacyPreferences: Future.value(legacyPreferences),
      );

      final restored = await repository.load();

      expect(restored.entries, hasLength(1));
      expect(restored.weeklyGoalHours, 20);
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

      final database = WorkTrackerDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = DriftWorkTrackerRepository(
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

    await tester.pumpWidget(WorkTrackerApp(repository: repository));
    await tester.pumpAndSettle();

    expect(find.text('Set up your workspace.'), findsOneWidget);
    expect(find.text('Start with an empty workspace'), findsOneWidget);
    await tester.tap(find.text('Start with an empty workspace'));
    await tester.pumpAndSettle();

    expect(find.text('Make your work visible.'), findsOneWidget);
    expect(repository.snapshot.isInitialized, isTrue);
    expect(repository.snapshot.entries, isEmpty);
  });
}
