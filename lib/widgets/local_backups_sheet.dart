import 'package:flutter/material.dart';

import '../models/work_entry.dart';
import '../services/local_backup_service.dart';
import '../theme/app_theme.dart';

/// What the sheet should do with the chosen snapshot.
enum LocalBackupAction { restore, export }

/// The snapshot picked in the sheet, plus what to do with it.
class LocalBackupSelection {
  const LocalBackupSelection(this.backup, this.action);

  final LocalBackup backup;
  final LocalBackupAction action;
}

/// Shows the stored local backups and resolves to the chosen snapshot and
/// the action to take on it.
Future<LocalBackupSelection?> showLocalBackupsSheet(
  BuildContext context,
  List<LocalBackup> backups,
) {
  return showModalBottomSheet<LocalBackupSelection>(
    context: context,
    showDragHandle: true,
    useSafeArea: true,
    builder: (context) => _LocalBackupsSheet(backups: backups),
  );
}

class _LocalBackupsSheet extends StatelessWidget {
  const _LocalBackupsSheet({required this.backups});

  final List<LocalBackup> backups;

  String _formatSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  String _formatSavedAt(DateTime value) {
    final hour = value.hour.toString().padLeft(2, '0');
    final minute = value.minute.toString().padLeft(2, '0');
    return '${shortDayLabel(value)} · $hour:$minute';
  }

  String _countLabel(LocalBackup backup) {
    final entries = backup.entryCount == 1
        ? '1 entry'
        : '${backup.entryCount} entries';
    final projects = backup.projectCount == 1
        ? '1 project'
        : '${backup.projectCount} projects';
    return '$entries · $projects · ${_formatSize(backup.byteSize)}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Local backups', style: theme.textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(
            backups.isEmpty
                ? 'One is saved automatically the first time the app opens each day.'
                : "Daily snapshots, plus captures before a restore or reset; the newest "
                      '${LocalBackupService.maxBackups} are kept. Tap one to restore it, '
                      'or save a copy elsewhere.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          if (backups.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Column(
                  children: [
                    Icon(
                      Icons.history_rounded,
                      size: 36,
                      color: theme.appMutedInk,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'No local backups yet',
                      style: theme.textTheme.titleSmall,
                    ),
                  ],
                ),
              ),
            )
          else
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: backups.length,
                separatorBuilder: (context, index) =>
                    Divider(height: 1, color: theme.appLine),
                itemBuilder: (context, index) {
                  final backup = backups[index];
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primaryContainer,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.history_rounded,
                        size: 19,
                        color: theme.colorScheme.onPrimaryContainer,
                      ),
                    ),
                    title: Text(_formatSavedAt(backup.savedAt)),
                    subtitle: Text(_countLabel(backup)),
                    trailing: IconButton(
                      tooltip: 'Save a copy',
                      icon: const Icon(Icons.save_alt_rounded),
                      onPressed: () => Navigator.pop(
                        context,
                        LocalBackupSelection(backup, LocalBackupAction.export),
                      ),
                    ),
                    onTap: () => Navigator.pop(
                      context,
                      LocalBackupSelection(backup, LocalBackupAction.restore),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
