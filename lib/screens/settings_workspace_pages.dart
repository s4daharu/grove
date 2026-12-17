import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../models/work_entry.dart';
import '../services/google_drive_backup_service.dart';
import '../services/local_backup_service.dart';
import '../theme/app_theme.dart';
import '../widgets/ui/action_tile.dart';
import '../widgets/ui/grove_sheet.dart';
import '../widgets/ui/settings_group.dart';
import '../widgets/work_entry_tile.dart';

class _WorkspacePage extends StatelessWidget {
  const _WorkspacePage({required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 6, 16, 6),
                  child: Row(
                    children: [
                      const BackButton(),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: Text(
                            title,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(child: child),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ProjectsPage extends StatefulWidget {
  const ProjectsPage({
    required this.entries,
    required this.projects,
    required this.onAddProject,
    required this.onRenameProject,
    required this.onDeleteProject,
    super.key,
  });

  final List<WorkEntry> entries;
  final List<String> projects;
  final ValueChanged<String> onAddProject;
  final void Function(String oldName, String newName) onRenameProject;
  final ValueChanged<String> onDeleteProject;

  @override
  State<ProjectsPage> createState() => _ProjectsPageState();
}

class _ProjectsPageState extends State<ProjectsPage> {
  late var _totals = _aggregate();

  // WorkspaceController replaces the list on edits. Project-only changes
  // and timer updates should not rescan the whole history.
  @override
  void didUpdateWidget(ProjectsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.entries, oldWidget.entries)) {
      _totals = _aggregate();
    }
  }

  Map<String, ({int count, int minutes})> _aggregate() {
    final totals = <String, ({int count, int minutes})>{};
    for (final entry in widget.entries) {
      final key = entry.project.trim().toLowerCase();
      final current = totals[key] ?? (count: 0, minutes: 0);
      totals[key] = (
        count: current.count + 1,
        minutes: current.minutes + entry.minutes,
      );
    }
    return totals;
  }

  String _projectSubtitle(String project) {
    final total = _totals[project.toLowerCase()] ?? (count: 0, minutes: 0);
    final duration = formatDuration(Duration(minutes: total.minutes));
    return '${total.count} ${total.count == 1 ? 'entry' : 'entries'}  ·  $duration';
  }

  @override
  Widget build(BuildContext context) {
    final projects = widget.projects;
    final gutter = Space.gutter(context);
    return _WorkspacePage(
      title: 'Projects',
      child: ListView.builder(
        padding: EdgeInsets.fromLTRB(gutter, 8, gutter, 28),
        itemCount: projects.isEmpty ? 2 : projects.length + 1,
        itemBuilder: (_, index) {
          if (index == 0) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Material(
                color: Theme.of(context).grove.surface,
                clipBehavior: Clip.antiAlias,
                borderRadius: BorderRadius.circular(Radii.md),
                child: SettingsTile(
                  icon: Icons.create_new_folder_outlined,
                  title: 'Add project',
                  subtitle: 'Create a project for new work',
                  onTap: () => _showAddProject(context),
                  isLast: true,
                ),
              ),
            );
          }
          if (projects.isEmpty) return const _SettingsEmptyRow();
          final project = projects[index - 1];
          void open() => _showProjectActions(context, project);
          return SettingsTile(
            icon: Icons.folder_outlined,
            title: project,
            subtitle: _projectSubtitle(project),
            onTap: open,
            isLast: index == projects.length,
            trailing: IconButton(
              tooltip: 'Project actions',
              onPressed: open,
              icon: const Icon(Icons.more_horiz_rounded),
            ),
          );
        },
      ),
    );
  }

  Future<void> _showAddProject(BuildContext context) async {
    final project = await showDialog<String>(
      context: context,
      builder: (_) => const _ProjectNameDialog(
        title: 'New project',
        submitLabel: 'Add project',
      ),
    );
    if (!context.mounted || project == null || project.isEmpty) return;
    widget.onAddProject(project);
  }

  Future<void> _showProjectActions(BuildContext context, String project) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => GroveSheet(
        scrollHeader: true,
        title: 'Project actions',
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Rename project'),
              onTap: () => Navigator.pop(context, 'rename'),
            ),
            if (widget.projects.length > 1)
              ListTile(
                leading: const Icon(Icons.delete_outline_rounded),
                title: const Text('Delete project'),
                onTap: () => Navigator.pop(context, 'delete'),
              ),
          ],
        ),
      ),
    );
    if (!context.mounted) return;
    if (action == 'delete') {
      widget.onDeleteProject(project);
    } else if (action == 'rename') {
      _showRenameProject(context, project);
    }
  }

  Future<void> _showRenameProject(BuildContext context, String project) async {
    final renamed = await showDialog<String>(
      context: context,
      builder: (_) => _ProjectNameDialog(
        title: 'Rename project',
        submitLabel: 'Save',
        initialValue: project,
      ),
    );
    if (!context.mounted || renamed == null || renamed.isEmpty) return;
    widget.onRenameProject(project, renamed);
  }
}

class _ProjectNameDialog extends StatefulWidget {
  const _ProjectNameDialog({
    required this.title,
    required this.submitLabel,
    this.initialValue = '',
  });

  final String title;
  final String submitLabel;
  final String initialValue;

  @override
  State<_ProjectNameDialog> createState() => _ProjectNameDialogState();
}

class _ProjectNameDialogState extends State<_ProjectNameDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialValue,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        autofocus: true,
        textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(hintText: 'Project name'),
        onSubmitted: (value) => Navigator.of(context).pop(value.trim()),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _controller.text.trim()),
          child: Text(widget.submitLabel),
        ),
      ],
    );
  }
}

class _SettingsEmptyRow extends StatelessWidget {
  const _SettingsEmptyRow();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Row(
        children: [
          Icon(
            Icons.folder_open_outlined,
            color: Theme.of(context).appMutedInk,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'No projects yet. Add one to organize future entries.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}

class DataBackupPage extends StatelessWidget {
  const DataBackupPage({
    required this.entries,
    required this.onBackupWorkspace,
    required this.onShareBackup,
    required this.onRestoreBackup,
    required this.onOpenLocalBackups,
    required this.onOpenGoogleDriveBackups,
    required this.onClearWorkspace,
    super.key,
  });

  final List<WorkEntry> entries;
  final VoidCallback onBackupWorkspace;
  final VoidCallback onShareBackup;
  final VoidCallback onRestoreBackup;
  final VoidCallback onOpenLocalBackups;
  final VoidCallback onOpenGoogleDriveBackups;
  final VoidCallback onClearWorkspace;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final gutter = Space.gutter(context);
    final driveAvailable = GoogleDriveBackupService.isConfigured;
    return _WorkspacePage(
      title: 'Data & backup',
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(gutter, 8, gutter, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Grove saves your work on this device. Backups include entries, projects and settings, but not the live timer.',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 20),
            SettingsGroup(
              title: 'Backups',
              children: [
                SettingsTile(
                  icon: Icons.history_rounded,
                  title: 'Local backups',
                  subtitle:
                      'Up to ${LocalBackupService.maxBackups} daily and safety snapshots',
                  onTap: onOpenLocalBackups,
                ),
                SettingsTile(
                  icon: Icons.save_alt_outlined,
                  title: 'Back up workspace',
                  subtitle: 'Save a JSON file',
                  onTap: onBackupWorkspace,
                ),
                SettingsTile(
                  icon: Icons.ios_share_outlined,
                  title: 'Share workspace backup',
                  subtitle: 'Send a JSON file to another app',
                  onTap: onShareBackup,
                ),
                SettingsTile(
                  icon: Icons.upload_file_outlined,
                  title: 'Restore workspace',
                  subtitle:
                      'Merge entries or replace your workspace from a JSON file',
                  onTap: onRestoreBackup,
                ),
                SettingsTile(
                  icon: driveAvailable
                      ? Icons.cloud_outlined
                      : Icons.cloud_off_outlined,
                  title: 'Google Drive backups',
                  subtitle: driveAvailable
                      ? 'Optional manual snapshots, not live sync'
                      : 'Unavailable in this build. You can still save a JSON backup.',
                  onTap: driveAvailable ? onOpenGoogleDriveBackups : null,
                  isLast: true,
                ),
              ],
            ),
            const SizedBox(height: 24),
            SettingsGroup(
              title: 'Export',
              children: [
                SettingsTile(
                  icon: Icons.download_outlined,
                  title: 'Export entries (CSV)',
                  subtitle: 'Save, share or copy all entries',
                  onTap: () => _exportEntries(context),
                  isLast: true,
                ),
              ],
            ),
            const SizedBox(height: 24),
            SettingsGroup(
              title: 'Reset',
              children: [
                SettingsTile(
                  icon: Icons.delete_sweep_outlined,
                  title: 'Clear all workspace data',
                  subtitle:
                      'Remove entries and projects and reset settings. A local safety backup is required.',
                  onTap: onClearWorkspace,
                  accentColor: theme.grove.danger,
                  isLast: true,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _generateCsv() {
    final rows = [
      'Date,Title,Project,Category,Minutes,Note',
      ...entries.map(
        (entry) => [
          _csvValue(_formatDate(entry.date)),
          _csvValue(entry.title),
          _csvValue(entry.project),
          _csvValue(entry.category),
          '${entry.minutes}',
          _csvValue(entry.note),
        ].join(','),
      ),
    ];
    return rows.join('\n');
  }

  Future<void> _exportEntries(BuildContext context) async {
    final csvContent = _generateCsv();
    final count = entries.length;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => GroveSheet(
        scrollHeader: true,
        title: 'Export entries as CSV',
        subtitle:
            'Exporting all $count ${count == 1 ? 'entry' : 'entries'} in your workspace.',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ActionTile(
              icon: Icons.ios_share_outlined,
              title: 'Share CSV file',
              subtitle: 'Send to another app or contact',
              onTap: () async {
                Navigator.pop(sheetContext);
                await SharePlus.instance.share(
                  ShareParams(
                    title: 'Grove Export',
                    files: [
                      XFile.fromData(
                        Uint8List.fromList(utf8.encode(csvContent)),
                        name: 'grove_entries.csv',
                        mimeType: 'text/csv',
                      ),
                    ],
                    fileNameOverrides: const ['grove_entries.csv'],
                  ),
                );
              },
            ),
            ActionTile(
              icon: Icons.save_alt_outlined,
              title: 'Save CSV file to device',
              subtitle: 'Save as a .csv file',
              onTap: () async {
                Navigator.pop(sheetContext);
                final path = await FilePicker.platform.saveFile(
                  fileName: 'grove_entries.csv',
                  type: FileType.custom,
                  allowedExtensions: ['csv'],
                  bytes: Uint8List.fromList(utf8.encode(csvContent)),
                );
                if (path != null && context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('CSV file saved')),
                  );
                }
              },
            ),
            ActionTile(
              icon: Icons.copy_rounded,
              title: 'Copy CSV to clipboard',
              subtitle: 'Copy raw CSV data as text',
              onTap: () async {
                Navigator.pop(sheetContext);
                await Clipboard.setData(ClipboardData(text: csvContent));
                if (context.mounted) {
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(
                      const SnackBar(
                        content: Text('CSV summary copied to clipboard'),
                      ),
                    );
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  String _csvValue(String value) {
    final escaped = value
        .replaceAll('"', '""')
        .replaceAll('\r\n', ' ')
        .replaceAll('\n', ' ');
    return '"$escaped"';
  }

  String _formatDate(DateTime value) =>
      '${value.year}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';
}
