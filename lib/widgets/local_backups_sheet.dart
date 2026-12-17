import 'package:flutter/material.dart';

import '../models/work_entry.dart';
import '../services/local_backup_service.dart';
import 'ui/grove_card.dart';
import 'ui/grove_sheet.dart';
import 'ui/empty_state.dart';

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
    isScrollControlled: true,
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
    return GroveSheet(
      title: 'Local backups',
      scrollHeader: true,
      subtitle:
          'Grove tries to save a daily copy when you open your workspace. '
          'Replacing or clearing it requires a safety copy. '
          'The newest ${LocalBackupService.maxBackups} snapshots are kept.'
          '${backups.isEmpty ? '' : ' Tap one to restore or merge it.'}',
      child: backups.isEmpty
          ? const EmptyState(
              icon: Icons.history_rounded,
              title: 'No local backups yet',
            )
          : Column(
              spacing: 8,
              children: [
                for (final backup in backups)
                  GroveCard(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: ListTile(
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
                          LocalBackupSelection(
                            backup,
                            LocalBackupAction.export,
                          ),
                        ),
                      ),
                      onTap: () => Navigator.pop(
                        context,
                        LocalBackupSelection(backup, LocalBackupAction.restore),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}
