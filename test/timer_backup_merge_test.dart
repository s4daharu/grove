import 'dart:async';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grove/data/grove_repository.dart';
import 'package:grove/data/workspace_backup.dart';
import 'package:grove/main.dart';
import 'package:grove/models/work_entry.dart';
import 'package:grove/screens/app_shell.dart';
import 'package:grove/screens/workspace_controller.dart';
import 'package:grove/services/live_timer_store.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

WorkEntry _entry(String id, String title, {String project = 'Grove'}) =>
    WorkEntry(
      id: id,
      title: title,
      project: project,
      duration: const Duration(minutes: 30),
      date: DateTime(2026, 11, 15),
      category: 'Build',
    );

WorkspaceSnapshot _snapshot(List<WorkEntry> entries) => WorkspaceSnapshot(
  entries: entries,
  projects: const ['Grove'],
  weekStartsMonday: false,
  remindersEnabled: true,
  reminderHour: 7,
  reminderMinute: 45,
  themeMode: 'dark',
  weeklyGoalHours: 36,
);

Map<String, String> _titles(WorkspaceSnapshot snapshot) => {
  for (final entry in snapshot.entries!) entry.id: entry.title,
};

class _BackupPicker extends FilePicker {
  _BackupPicker(this.bytes);
  final Uint8List bytes;

  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    bool allowCompression = false,
    int compressionQuality = 0,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
    bool readSequential = false,
  }) async => FilePickerResult([
    PlatformFile(
      name: 'test-grove-backup.json',
      size: bytes.length,
      bytes: bytes,
    ),
  ]);
}

class _CountingRepository extends InMemoryGroveRepository {
  _CountingRepository({super.snapshot});
  int saves = 0;
  Completer<void>? holdNextSave;

  @override
  Future<void> saveWorkspace(WorkspaceSnapshot snapshot) async {
    saves++;
    final gate = holdNextSave;
    holdNextSave = null;
    if (gate != null) await gate.future;
    await super.saveWorkspace(snapshot);
  }
}

class _UnreadableRepository extends _CountingRepository {
  @override
  Future<WorkspaceSnapshot> load() async {
    throw StateError('Workspace read failed');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a merge cannot overwrite a workspace that failed to load', () async {
    final repository = _UnreadableRepository();
    final workspace = WorkspaceController(repository: repository);
    addTearDown(workspace.dispose);
    await workspace.load();
    final error = workspace.loadError;
    expect(error, isNotNull);

    final result = await workspace.mergeWorkspace(
      _snapshot([_entry('backup', 'Archived work')]),
    );

    expect(result, WorkspaceBackupOutcome.failed);
    expect(workspace.loadError, error);
    expect(repository.saves, 0);
  });

  test('a recovered timer cannot bypass workspace setup', () async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    addTearDown(() => SharedPreferencesAsyncPlatform.instance = null);
    await LiveTimerStore.write(
      const LiveTimerState(
        sessionId: 'restored-before-setup',
        accumulated: Duration(minutes: 5),
      ),
    );
    final repository = _CountingRepository(
      snapshot: const WorkspaceSnapshot(isInitialized: false),
    );
    final workspace = WorkspaceController(repository: repository);
    addTearDown(workspace.dispose);
    await workspace.load();
    expect(workspace.needsWorkspaceSetup, isTrue);
    expect(workspace.hasTimerActive, isTrue);

    var openedReview = false;
    await workspace.logTimer((entry) async {
      openedReview = true;
      return entry;
    });

    expect(openedReview, isFalse);
    expect(repository.saves, 0);
    expect(workspace.hasTimerActive, isTrue);
  });

  testWidgets('backup merge preserves a focus log already committing', (
    tester,
  ) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    addTearDown(() => SharedPreferencesAsyncPlatform.instance = null);
    final repository = _CountingRepository(
      snapshot: _snapshot([]).copyWith(themeMode: 'light'),
    );
    FilePicker.platform = _BackupPicker(
      WorkspaceBackup.bytes(_snapshot([_entry('b1', 'Archived work')])),
    );
    tester.view.physicalSize = const Size(390, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(GroveApp(repository: repository));
    await tester.pumpAndSettle();

    final workspace = tester.widget<AppShell>(find.byType(AppShell)).workspace;
    workspace.startTimer();
    final gate = repository.holdNextSave = Completer<void>();
    Future<void> advance() async {
      // The hidden Timeline's query waits for the same held write. Pump
      // finitely so its indeterminate progress doesn't block the fixture.
      for (var frame = 0; frame < 6; frame++) {
        await tester.pump(const Duration(milliseconds: 150));
      }
    }

    final log = workspace.logTimer((entry) async => entry);
    await advance();
    expect(repository.saves, 1);

    await tester.tap(find.byIcon(Icons.settings_outlined));
    await advance();
    await tester.ensureVisible(find.text('Data & backup'));
    await advance();
    await tester.tap(find.text('Data & backup').hitTestable());
    await advance();
    final restore = find.text('Restore workspace');
    await tester.ensureVisible(restore);
    await advance();
    await tester.tap(restore.hitTestable());
    await advance();
    await tester.tap(find.text('Merge entries'));
    // Do not settle a deliberately held workspace operation; its loading
    // indicator runs until the save gate is released.
    await tester.pump(const Duration(milliseconds: 300));

    gate.complete();
    await tester.pumpAndSettle();
    await log;
    expect(repository.saves, 2);
    expect(
      _titles(await repository.load()).values,
      unorderedEquals(['Focus session', 'Archived work']),
    );
    expect(workspace.themeMode, 'light');
    expect(workspace.hasTimerActive, isFalse);
  });
}
