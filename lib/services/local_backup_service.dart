import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../data/grove_repository.dart';
import '../data/workspace_backup.dart';

/// A JSON snapshot stored on the device by [LocalBackupService].
class LocalBackup {
  const LocalBackup({
    required this.fileName,
    required this.savedAt,
    required this.entryCount,
    required this.projectCount,
    required this.byteSize,
  });

  final String fileName;
  final DateTime savedAt;
  final int entryCount;
  final int projectCount;
  final int byteSize;
}

/// Keeps rotating JSON snapshots of the workspace in the app documents
/// directory so a bad edit or restore can be undone without a manual backup.
///
/// Daily copies are best-effort. Explicit safety captures report failure so
/// destructive changes can leave the workspace untouched.
class LocalBackupService {
  LocalBackupService._();

  static const maxBackups = 5;
  static int _lastCaptureTick = 0;

  /// Redirects storage to a test directory.
  @visibleForTesting
  static Directory? debugDirectoryOverride;

  /// Completes when every daily copy started so far has finished. Callers do
  /// not wait for a daily copy, so a test must before it removes its files.
  @visibleForTesting
  static Future<void> debugDailyCopies = Future.value();

  /// Saves one snapshot per day, skipping when today's already exists.
  static Future<void> runDaily(WorkspaceSnapshot snapshot) {
    final copy = _runDaily(snapshot);
    assert(() {
      debugDailyCopies = Future.wait([debugDailyCopies, copy]);
      return true;
    }());
    return copy;
  }

  static Future<void> _runDaily(WorkspaceSnapshot snapshot) async {
    try {
      final directory = await _directory();
      await directory.create(recursive: true);
      final file = File(
        '${directory.path}/backup-${_dateStamp(DateTime.now())}.json',
      );
      if (await file.exists()) return;
      await _write(file, snapshot);
    } catch (error) {
      debugPrint('Unable to write automatic backup: $error');
    }
  }

  /// Saves a complete, recoverable snapshot before destructive changes.
  static Future<bool> capture(WorkspaceSnapshot snapshot, {String? tag}) async {
    try {
      final directory = await _directory();
      await directory.create(recursive: true);
      final now = DateTime.now().microsecondsSinceEpoch;
      _lastCaptureTick = now > _lastCaptureTick ? now : _lastCaptureTick + 1;
      final stamp = _timestamp(
        DateTime.fromMicrosecondsSinceEpoch(_lastCaptureTick),
      );
      final suffix = tag == null ? '' : '-$tag';
      final file = File('${directory.path}/backup-$stamp$suffix.json');
      await _write(file, snapshot);
      return await file.exists();
    } catch (error) {
      debugPrint('Unable to write safety backup: $error');
      return false;
    }
  }

  /// Lists stored backups, newest first.
  static Future<List<LocalBackup>> list() async {
    try {
      final directory = await _directory();
      final backups = <LocalBackup>[];
      for (final file in await _filesNewestFirst(directory)) {
        if (backups.length == maxBackups) break;
        try {
          final snapshot = WorkspaceBackup.decode(await file.readAsString());
          backups.add(
            LocalBackup(
              fileName: _name(file),
              savedAt: file.lastModifiedSync(),
              entryCount: snapshot.entries?.length ?? 0,
              projectCount: snapshot.projects?.length ?? 0,
              byteSize: file.lengthSync(),
            ),
          );
        } catch (error) {
          debugPrint('Skipping unreadable local backup: $error');
        }
      }
      return backups;
    } catch (error) {
      debugPrint('Unable to list local backups: $error');
      return const [];
    }
  }

  /// Reads one stored snapshot back.
  static Future<WorkspaceSnapshot?> read(LocalBackup backup) async {
    try {
      final directory = await _directory();
      final file = File('${directory.path}/${backup.fileName}');
      return WorkspaceBackup.decode(await file.readAsString());
    } catch (error) {
      debugPrint('Unable to read local backup: $error');
      return null;
    }
  }

  /// Deletes all but the newest [maxBackups] stored snapshots.
  static Future<void> prune() async {
    try {
      final directory = await _directory();
      final files = await _filesNewestFirst(directory);
      for (final file in files.skip(maxBackups)) {
        try {
          await file.delete();
        } catch (error) {
          debugPrint('Unable to delete old backup: $error');
        }
      }
    } catch (error) {
      debugPrint('Unable to prune local backups: $error');
    }
  }

  static Future<void> _write(File file, WorkspaceSnapshot snapshot) async {
    final bytes = WorkspaceBackup.bytes(snapshot);
    final staging = await file.parent.createTemp('.grove-backup-');
    try {
      final staged = File('${staging.path}/snapshot');
      await staged.writeAsBytes(bytes, flush: true);
      await staged.rename(file.path);
    } finally {
      try {
        await staging.delete(recursive: true);
      } catch (error) {
        debugPrint('Unable to remove temporary backup data: $error');
      }
    }
    await prune();
  }

  static Future<Directory> _directory() async {
    final override = debugDirectoryOverride;
    if (override != null) return override;
    final documents = await getApplicationDocumentsDirectory();
    return Directory('${documents.path}/backups');
  }

  static Future<List<File>> _filesNewestFirst(Directory directory) async {
    if (!await directory.exists()) return const [];
    final files =
        directory
            .listSync()
            .whereType<File>()
            .where((file) => file.path.endsWith('.json'))
            .toList()
          ..sort((first, second) => second.path.compareTo(first.path));
    return files;
  }

  static String _name(File file) {
    return file.path.split(Platform.pathSeparator).last;
  }

  static String _dateStamp(DateTime value) {
    final year = value.year.toString().padLeft(4, '0');
    final month = value.month.toString().padLeft(2, '0');
    final day = value.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  static String _timestamp(DateTime value) {
    final hour = value.hour.toString().padLeft(2, '0');
    final minute = value.minute.toString().padLeft(2, '0');
    final second = value.second.toString().padLeft(2, '0');
    final fraction = (value.millisecond * 1000 + value.microsecond)
        .toString()
        .padLeft(6, '0');
    return '${_dateStamp(value)}-$hour$minute$second.$fraction';
  }
}
