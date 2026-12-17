import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grove/data/grove_repository.dart';
import 'package:grove/data/workspace_backup.dart';
import 'package:grove/data/workspace_merge.dart';
import 'package:grove/main.dart';
import 'package:grove/models/work_entry.dart';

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

  @override
  Future<void> saveWorkspace(WorkspaceSnapshot snapshot) async {
    saves++;
    await super.saveWorkspace(snapshot);
  }
}

void main() {
  test(
    'merging the same conflict twice keeps one copy and current settings',
    () {
      final current = _snapshot([_entry('1', 'Local version')]);
      final backup = WorkspaceSnapshot(
        projects: const ['grove'],
        entries: [
          _entry('1', 'Backup version', project: 'grove'),
          _entry('2', 'Second entry', project: 'grove'),
        ],
        themeMode: 'light',
      );

      final first = mergeWorkspaceBackups(current, backup);
      expect(first.addedEntries, 2);
      expect(first.addedProjects, 0);
      expect(_titles(first.snapshot), {
        '1': 'Local version',
        '1-imported': 'Backup version',
        '2': 'Second entry',
      });
      expect(
        first.snapshot.entries!.map((entry) => entry.project),
        everyElement('Grove'),
      );
      expect(first.snapshot.weekStartsMonday, isFalse);
      expect(first.snapshot.remindersEnabled, isTrue);
      expect(first.snapshot.reminderHour, 7);
      expect(first.snapshot.reminderMinute, 45);
      expect(first.snapshot.themeMode, 'dark');
      expect(first.snapshot.weeklyGoalHours, 36);

      final reloaded = WorkspaceBackup.decode(
        WorkspaceBackup.encode(first.snapshot),
      );
      final repeated = mergeWorkspaceBackups(reloaded, backup);
      expect(repeated.hasChanges, isFalse);
      expect(_titles(repeated.snapshot), _titles(first.snapshot));
    },
  );

  test('an incoming original ID cannot be stolen for an imported copy', () {
    final current = _snapshot([_entry('1', 'Local title')]);
    final backup = _snapshot([
      _entry('1', 'Archived title'),
      _entry('1-imported', 'Separate record with its own ID'),
      _entry('1-imported-2', 'Another independent record'),
    ]);
    final merged = mergeWorkspaceBackups(current, backup);
    expect(_titles(merged.snapshot), {
      '1': 'Local title',
      '1-imported-3': 'Archived title',
      '1-imported': 'Separate record with its own ID',
      '1-imported-2': 'Another independent record',
    });
    expect(mergeWorkspaceBackups(merged.snapshot, backup).hasChanges, isFalse);
  });

  test(
    'a matching older copy is reused even if an earlier suffix is missing',
    () {
      final current = _snapshot([
        _entry('1', 'Local title'),
        _entry('1-imported-9', 'Archived title'),
      ]);
      final merged = mergeWorkspaceBackups(
        current,
        _snapshot([_entry('1', 'Archived title')]),
      );
      expect(merged.hasChanges, isFalse);
      expect(_titles(merged.snapshot), _titles(current));
    },
  );

  test('an edited imported copy is not overwritten by the archived record', () {
    final current = _snapshot([
      _entry('1', 'Local title'),
      _entry('1-imported', 'User edited this imported copy'),
    ]);
    final backup = _snapshot([_entry('1', 'Original archived title')]);
    final merged = mergeWorkspaceBackups(current, backup);
    expect(_titles(merged.snapshot), {
      '1': 'Local title',
      '1-imported': 'User edited this imported copy',
      '1-imported-2': 'Original archived title',
    });
    expect(mergeWorkspaceBackups(merged.snapshot, backup).hasChanges, isFalse);
  });

  test('equal content with unrelated IDs stays distinct', () {
    final current = _snapshot([_entry('old', 'Same work')]);
    final backup = _snapshot([_entry('new', 'Same work')]);
    final merged = mergeWorkspaceBackups(current, backup);
    expect(merged.addedEntries, 1);
    expect(_titles(merged.snapshot), {'old': 'Same work', 'new': 'Same work'});
  });

  test('project-only additions are not mistaken for a no-op', () {
    final current = _snapshot([_entry('1', 'Current work')]);
    final merged = mergeWorkspaceBackups(
      current,
      const WorkspaceSnapshot(projects: ['Grove', 'Planning']),
    );
    expect(merged.hasChanges, isTrue);
    expect(merged.addedEntries, 0);
    expect(merged.addedProjects, 1);
    expect(merged.snapshot.projects, ['Grove', 'Planning']);
  });

  testWidgets('file restore UI does not persist a duplicate on repeat merge', (
    tester,
  ) async {
    final repository = _CountingRepository(
      snapshot: _snapshot([
        _entry('1', 'Current version'),
      ]).copyWith(themeMode: 'light'),
    );
    final bytes = WorkspaceBackup.bytes(
      _snapshot([_entry('1', 'Archived version')]),
    );
    FilePicker.platform = _BackupPicker(bytes);
    tester.view.physicalSize = const Size(390, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(GroveApp(repository: repository));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Data & backup'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Data & backup').hitTestable());
    await tester.pumpAndSettle();

    Future<void> mergeFile() async {
      final restore = find.text('Restore workspace');
      await tester.ensureVisible(restore);
      await tester.pumpAndSettle();
      await tester.tap(restore.hitTestable());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Merge entries'));
      await tester.pumpAndSettle();
    }

    await mergeFile();
    expect(_titles(await repository.load()), {
      '1': 'Current version',
      '1-imported': 'Archived version',
    });
    expect(repository.saves, 1);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    await mergeFile();
    expect((await repository.load()).entries, hasLength(2));
    expect(repository.saves, 1);
    expect(find.text('Nothing new to merge'), findsOneWidget);
  });

  testWidgets('large-text users can review and cancel a file restoration', (
    tester,
  ) async {
    final repository = _CountingRepository(
      snapshot: _snapshot([_entry('1', 'Current version')]),
    );
    FilePicker.platform = _BackupPicker(
      WorkspaceBackup.bytes(_snapshot([_entry('2', 'Incoming version')])),
    );
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(GroveApp(repository: repository));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
    for (final label in ['Data & backup', 'Restore workspace', 'Cancel']) {
      final target = find.text(label);
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target.hitTestable());
      await tester.pumpAndSettle();
    }
    expect(repository.saves, 0);
    expect(_titles(await repository.load()), {'1': 'Current version'});
    expect(tester.takeException(), isNull);
  });
}
