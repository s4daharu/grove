import 'package:flutter/material.dart';

import '../services/google_drive_backup_service.dart';
import '../theme/app_theme.dart';
import 'ui/inline_banner.dart';
import 'ui/grove_card.dart';
import 'ui/empty_state.dart';

/// Returns the chosen backup; the parent closes the sheet before displaying
/// the existing replace/merge confirmation dialog.
Future<DriveBackup?> showGoogleDriveBackupsSheet(
  BuildContext context, {
  required DriveBackupStore store,
  required Future<void> Function() onUpload,
}) {
  // Settings keeps this action unavailable in builds without a client ID.
  // A direct caller must not trigger sign-in or a broken Connect prompt either.
  if (store is GoogleDriveBackupService &&
      !GoogleDriveBackupService.isConfigured) {
    return Future.value(null);
  }
  return showModalBottomSheet<DriveBackup>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => FractionallySizedBox(
      heightFactor: 0.82,
      child: _DriveBackupsSheet(store: store, onUpload: onUpload),
    ),
  );
}

class _DriveBackupsSheet extends StatefulWidget {
  const _DriveBackupsSheet({required this.store, required this.onUpload});
  final DriveBackupStore store;
  final Future<void> Function() onUpload;

  @override
  State<_DriveBackupsSheet> createState() => _DriveBackupsSheetState();
}

class _DriveBackupsSheetState extends State<_DriveBackupsSheet> {
  bool _busy = false;
  List<DriveBackup> _backups = const [];
  String? _error;
  String? _notice;

  @override
  void initState() {
    super.initState();
    _run(() async {
      final email = await widget.store.restoreSession();
      if (email != null) await _refresh();
    });
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      await action();
    } on DriveBackupException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Google Drive could not complete that request. Check your '
              'connection and Google OAuth configuration.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _refresh() async {
    final backups = await widget.store.list();
    if (mounted) setState(() => _backups = backups);
  }

  Future<void> _connect() => _run(() async {
    await widget.store.connect();
    await _refresh();
  });

  Future<void> _upload() => _run(() async {
    await widget.onUpload();
    if (mounted) setState(() => _notice = 'Backup uploaded to Google Drive');
    await _refresh();
  });

  Future<void> _disconnect() => _run(() async {
    await widget.store.disconnect();
    if (mounted) setState(() => _backups = const []);
  });

  Future<void> _delete(DriveBackup backup) async {
    final approved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
        title: const Text('Delete cloud backup?'),
        content: const Text(
          'This removes the selected backup from Google Drive. '
          'Your current workspace will not change.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete backup'),
          ),
        ],
      ),
    );
    if (!mounted || approved != true) return;
    await _run(() async {
      await widget.store.delete(backup);
      await _refresh();
      if (mounted) setState(() => _notice = 'Cloud backup deleted');
    });
  }

  String _savedAt(BuildContext context, DriveBackup backup) {
    final date = MaterialLocalizations.of(
      context,
    ).formatMediumDate(backup.savedAt);
    final time = MaterialLocalizations.of(
      context,
    ).formatTimeOfDay(TimeOfDay.fromDateTime(backup.savedAt));
    return '$date · $time';
  }

  String _size(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final email = widget.store.email;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: ListView(
        children: [
          Text('Google Drive backups', style: theme.textTheme.titleLarge),
          const SizedBox(height: 6),
          Text(
            'Private Grove snapshots, stored in Google Drive app data. '
            'They are not visible in My Drive. Backups are manual, '
            'not live syncing.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          if (_busy)
            const Padding(
              padding: EdgeInsets.only(bottom: 14),
              child: LinearProgressIndicator(),
            ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: InlineBanner(message: _error!, error: true),
            ),
          if (_notice != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: InlineBanner(message: _notice!),
            ),
          if (email == null) ...[
            EmptyState(
              icon: Icons.cloud_outlined,
              title: 'Keep a private copy',
              body: 'Grant access only to Grove backup data',
              action: FilledButton(
                onPressed: _busy ? null : _connect,
                child: const Text('Connect Google account'),
              ),
            ),
          ] else ...[
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.cloud_done_outlined),
              title: const Text('Google Drive connected'),
              subtitle: Text(email),
            ),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: _busy ? null : _upload,
                  icon: const Icon(Icons.cloud_upload_outlined),
                  label: const Text('Back up now'),
                ),
                OutlinedButton.icon(
                  onPressed: _busy ? null : () => _run(_refresh),
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Refresh'),
                ),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _connect,
                  icon: const Icon(Icons.lock_reset_outlined),
                  label: const Text('Reconnect access'),
                ),
                TextButton(
                  onPressed: _busy ? null : _disconnect,
                  child: const Text('Disconnect'),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Divider(color: theme.appLine),
          const SizedBox(height: 8),
          Text('Saved snapshots', style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          email == null
              ? Center(
                  child: Text(
                    'Connect an account to see cloud backups.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium,
                  ),
                )
              : _backups.isEmpty
              ? Center(
                  child: Text(
                    _busy
                        ? 'Loading backups…'
                        : 'No cloud backups yet. Use Back up now to save one.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium,
                  ),
                )
              : ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _backups.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final backup = _backups[index];
                    return GroveCard(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          Icons.description_outlined,
                          color: theme.appForest,
                        ),
                        title: Text(_savedAt(context, backup)),
                        subtitle: Text(
                          '${_size(backup.size)} · Tap to restore or merge',
                        ),
                        trailing: IconButton(
                          tooltip: 'Delete backup',
                          onPressed: _busy ? null : () => _delete(backup),
                          icon: const Icon(Icons.delete_outline_rounded),
                        ),
                        enabled: !_busy,
                        onTap: () => Navigator.pop(context, backup),
                      ),
                    );
                  },
                ),
        ],
      ),
    );
  }
}
