import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:grove/data/grove_repository.dart';
import 'package:grove/models/work_entry.dart';
import 'package:grove/screens/workspace_controller.dart';
import 'package:grove/services/local_backup_service.dart';

WorkspaceSnapshot _snapshot(String title) => WorkspaceSnapshot(
  projects: const ['Grove'],
  entries: [
    WorkEntry(
      id: 'entry',
      title: title,
      project: 'Grove',
      duration: const Duration(minutes: 20),
      date: DateTime(2026, 11, 15),
      category: 'Build',
    ),
  ],
  isInitialized: true,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  late InMemoryGroveRepository repository;
  late WorkspaceController workspace;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('grove-protected');
    // Block directory creation without depending on OS permissions or root.
    final regularFile = await File('${root.path}/blocked').writeAsString('x');
    LocalBackupService.debugDirectoryOverride = Directory(regularFile.path);
    repository = InMemoryGroveRepository(snapshot: _snapshot('Current work'));
    workspace = WorkspaceController(repository: repository);
    await workspace.load();
  });

  tearDown(() async {
    workspace.dispose();
    await LocalBackupService.debugDailyCopies;
    LocalBackupService.debugDirectoryOverride = null;
    await root.delete(recursive: true);
  });

  void Function() deleteCurrentEntry() {
    final entry = workspace.entries.single;
    final index = workspace.removeEntry(entry)!;
    return () => workspace.restoreEntry(entry, index);
  }

  test(
    'reset invalidates delete Undo even if the project is recreated',
    () async {
      final undo = deleteCurrentEntry();
      LocalBackupService.debugDirectoryOverride = Directory(
        '${root.path}/valid',
      );
      expect(await workspace.clearWorkspace(), isTrue);
      workspace.addProject('Grove');
      undo();
      await workspace.flushPersistence();
      expect(workspace.entries, isEmpty);
      expect((await repository.load()).entries, isEmpty);
    },
  );

  test('replace invalidates delete Undo even with the same projects', () async {
    final undo = deleteCurrentEntry();
    expect(
      await workspace.replaceWorkspace(
        const WorkspaceSnapshot(entries: [], projects: ['Grove']),
      ),
      isTrue,
    );
    undo();
    await workspace.flushPersistence();
    expect(workspace.entries, isEmpty);
    expect((await repository.load()).entries, isEmpty);
  });

  test('delete Undo cannot duplicate an ID restored by a merge', () async {
    final undo = deleteCurrentEntry();
    await workspace.mergeWorkspace(_snapshot('Newer work'));
    undo();
    await workspace.flushPersistence();
    expect(workspace.entries.single.title, 'Newer work');
    expect((await repository.load()).entries!.single.title, 'Newer work');
  });

  test('delete Undo cannot restore work from a deleted project', () async {
    final undo = deleteCurrentEntry();
    workspace.addProject('Other');
    expect(workspace.deleteProject('Grove'), isTrue);
    undo();
    await workspace.flushPersistence();
    expect(workspace.entries, isEmpty);
    expect((await repository.load()).entries, isEmpty);
  });

  test('delete Undo still works after a project changes case', () async {
    final undo = deleteCurrentEntry();
    expect(workspace.renameProject('Grove', 'GROVE'), isTrue);
    undo();
    await workspace.flushPersistence();
    expect(workspace.entries.single.project, 'GROVE');
    expect((await repository.load()).entries!.single.project, 'GROVE');
  });

  test('delete Undo still works after an unrelated merge', () async {
    final undo = deleteCurrentEntry();
    await workspace.mergeWorkspace(
      const WorkspaceSnapshot(projects: ['Other']),
    );
    undo();
    await workspace.flushPersistence();
    expect(workspace.entries.single.title, 'Current work');
    expect((await repository.load()).entries!.single.title, 'Current work');
  });

  test('reset cannot erase entries when the safety copy fails', () async {
    await expectLater(
      workspace.clearWorkspace(),
      throwsA(isA<WorkspaceSafetyBackupException>()),
    );
    expect(workspace.entries.single.title, 'Current work');
    expect((await repository.load()).entries!.single.title, 'Current work');
    expect(workspace.isLoading, isFalse);
    expect(workspace.loadError, isNull);
  });

  test('first-run restore works without a workspace to back up', () async {
    final freshRepository = InMemoryGroveRepository(
      snapshot: const WorkspaceSnapshot(isInitialized: false),
    );
    final fresh = WorkspaceController(repository: freshRepository);
    addTearDown(fresh.dispose);
    await fresh.load();
    expect(fresh.needsWorkspaceSetup, isTrue);
    expect(
      await fresh.replaceWorkspace(
        _snapshot('First restore'),
        captureBeforeReplace: true,
      ),
      isTrue,
    );
    expect(
      (await freshRepository.load()).entries!.single.title,
      'First restore',
    );
  });

  test(
    'replacement cannot overwrite entries when the safety copy fails',
    () async {
      await expectLater(
        workspace.replaceWorkspace(
          _snapshot('Incoming copy'),
          captureBeforeReplace: true,
        ),
        throwsA(isA<WorkspaceSafetyBackupException>()),
      );
      expect(workspace.entries.single.title, 'Current work');
      expect((await repository.load()).entries!.single.title, 'Current work');
      expect(workspace.isLoading, isFalse);
      expect(workspace.loadError, isNull);
    },
  );

  test(
    'a successful replace keeps a readable copy of the earlier workspace',
    () async {
      LocalBackupService.debugDirectoryOverride = Directory(
        '${root.path}/valid',
      );
      expect(
        await workspace.replaceWorkspace(
          _snapshot('Incoming copy'),
          captureBeforeReplace: true,
        ),
        isTrue,
      );
      final backup = (await LocalBackupService.list()).singleWhere(
        (backup) => backup.fileName.endsWith('-restore.json'),
      );
      expect(
        (await LocalBackupService.read(backup))?.entries?.single.title,
        'Current work',
      );
      expect((await repository.load()).entries!.single.title, 'Incoming copy');
    },
  );

  test(
    'a successful reset keeps a readable copy and refuses a parallel reset',
    () async {
      LocalBackupService.debugDirectoryOverride = Directory(
        '${root.path}/valid',
      );
      final first = workspace.clearWorkspace();
      expect(await workspace.clearWorkspace(), isFalse);
      expect(await first, isTrue);
      final copies = (await LocalBackupService.list()).where(
        (backup) => backup.fileName.endsWith('-reset.json'),
      );
      expect(
        (await LocalBackupService.read(copies.single))?.entries?.single.title,
        'Current work',
      );
      expect((await repository.load()).entries, isEmpty);
    },
  );
}
