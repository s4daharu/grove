import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:grove/data/grove_repository.dart';
import 'package:grove/data/workspace_backup.dart';
import 'package:grove/models/work_entry.dart';
import 'package:grove/services/local_backup_service.dart';

void main() {
  late Directory directory;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('grove_backups');
    LocalBackupService.debugDirectoryOverride = directory;
  });

  tearDown(() async {
    LocalBackupService.debugDirectoryOverride = null;
    if (directory.existsSync()) directory.deleteSync(recursive: true);
  });

  WorkspaceSnapshot snapshotWith(int entryCount) {
    return WorkspaceSnapshot(
      entries: [
        for (var index = 0; index < entryCount; index++)
          WorkEntry(
            id: 'entry-$index',
            title: 'Entry $index',
            project: 'Grove',
            duration: const Duration(hours: 1),
            date: DateTime(2026, 10, 17),
            category: 'Build',
          ),
      ],
      projects: const ['Grove'],
      isInitialized: true,
    );
  }

  test('runDaily saves one snapshot per day and skips repeats', () async {
    await LocalBackupService.runDaily(snapshotWith(1));
    await LocalBackupService.runDaily(snapshotWith(3));

    final backups = await LocalBackupService.list();
    expect(backups, hasLength(1));
    expect(backups.first.entryCount, 1);
    expect(backups.first.projectCount, 1);
  });

  test('prune keeps only the newest backups', () async {
    for (var day = 1; day <= 7; day++) {
      final stamp = day.toString().padLeft(2, '0');
      File(
        '${directory.path}/backup-2026-10-$stamp.json',
      ).writeAsStringSync(WorkspaceBackup.encode(snapshotWith(1)));
    }

    await LocalBackupService.prune();

    final names =
        directory
            .listSync()
            .whereType<File>()
            .map((file) => file.path.split(Platform.pathSeparator).last)
            .toList()
          ..sort();
    expect(names, hasLength(LocalBackupService.maxBackups));
    expect(names.first, 'backup-2026-10-03.json');
    expect(names.last, 'backup-2026-10-07.json');
  });

  test('capture stores an extra snapshot that can be read back', () async {
    await LocalBackupService.capture(snapshotWith(2), tag: 'older');
    await LocalBackupService.capture(snapshotWith(4), tag: 'newer');

    final backups = await LocalBackupService.list();
    expect(backups, hasLength(2));
    expect(
      backups.map((backup) => backup.entryCount),
      containsAll(const [2, 4]),
    );

    final twoEntryBackup = backups.firstWhere(
      (backup) => backup.entryCount == 2,
    );
    final restored = await LocalBackupService.read(twoEntryBackup);
    expect(restored?.entries, hasLength(2));
  });
  test(
    'simultaneous captures with the same tag stay distinct and readable',
    () async {
      final written = await Future.wait([
        for (var count = 1; count <= 3; count++)
          LocalBackupService.capture(snapshotWith(count), tag: 'restore'),
      ]);
      expect(written, everyElement(isTrue));
      final backups = await LocalBackupService.list();
      expect(backups.map((backup) => backup.fileName).toSet(), hasLength(3));
      expect(
        backups.map((backup) => backup.entryCount),
        unorderedEquals([1, 2, 3]),
      );
      expect(directory.listSync().whereType<Directory>(), isEmpty);
    },
  );

  test('an unreadable snapshot does not hide other recovery copies', () async {
    expect(
      await LocalBackupService.capture(snapshotWith(2), tag: 'reset'),
      isTrue,
    );
    await File('${directory.path}/backup-9999-01-01.json').writeAsString('{');
    final backups = await LocalBackupService.list();
    expect(backups.single.entryCount, 2);
  });
}
