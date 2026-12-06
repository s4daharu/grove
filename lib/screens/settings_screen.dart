import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../models/work_entry.dart';
import '../services/local_backup_service.dart';
import '../services/google_drive_backup_service.dart';
import '../theme/app_theme.dart';
import '../widgets/work_entry_tile.dart';
import '../app_info.dart';
import '../widgets/ui/segmented_pill.dart';
import '../widgets/ui/chip_row.dart';
import '../widgets/ui/grove_card.dart';
import '../widgets/ui/grove_sliver_header.dart';
import '../widgets/ui/grove_sheet.dart';
import '../widgets/ui/action_tile.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    required this.entries,
    required this.projects,
    required this.weekStartsMonday,
    required this.remindersEnabled,
    required this.reminderHour,
    required this.reminderMinute,
    required this.themeMode,
    this.weeklyGoalHours = 0,
    this.displayVersion = kAppVersion,
    required this.onWeekStartChanged,
    required this.onRemindersChanged,
    required this.onReminderTimeChanged,
    required this.onThemeModeChanged,
    this.onWeeklyGoalHoursChanged,
    required this.onBackupWorkspace,
    required this.onShareBackup,
    required this.onRestoreBackup,
    required this.onOpenLocalBackups,
    required this.onOpenGoogleDriveBackups,
    required this.onClearWorkspace,
    required this.onAddProject,
    required this.onRenameProject,
    required this.onDeleteProject,
    super.key,
  });

  final List<WorkEntry> entries;
  final List<String> projects;
  final bool weekStartsMonday;
  final bool remindersEnabled;
  final int reminderHour;
  final int reminderMinute;
  final String themeMode;
  final int weeklyGoalHours;
  // Keep visual fixtures stable across version-only releases.
  final String displayVersion;
  final ValueChanged<bool> onWeekStartChanged;
  final ValueChanged<bool> onRemindersChanged;
  final void Function(int hour, int minute) onReminderTimeChanged;
  final ValueChanged<String> onThemeModeChanged;
  final ValueChanged<int>? onWeeklyGoalHoursChanged;
  final VoidCallback onBackupWorkspace;
  final VoidCallback onShareBackup;
  final VoidCallback onRestoreBackup;
  final VoidCallback onOpenLocalBackups;
  final VoidCallback onOpenGoogleDriveBackups;
  final VoidCallback onClearWorkspace;
  final ValueChanged<String> onAddProject;
  final void Function(String oldName, String newName) onRenameProject;
  final ValueChanged<String> onDeleteProject;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: CustomScrollView(
            slivers: [
              const GroveSliverHeader(title: 'Settings'),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  Space.gutter(context),
                  0,
                  Space.gutter(context),
                  28 + MediaQuery.paddingOf(context).bottom,
                ),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 5),
                      Text(
                        'Shape Grove around the way you work.',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 22),
                      GroveCard(
                        tone: GroveCardTone.tinted,
                        child: Row(
                          children: [
                            Icon(
                              Icons.spa_rounded,
                              color: Theme.of(context).grove.brand,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Grove $displayVersion',
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleMedium,
                                  ),
                                  Text(
                                    'Your data stays on this device',
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodyMedium,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      _SettingsGroup(
                        title: 'Appearance',
                        children: [
                          Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Theme',
                                  style: Theme.of(
                                    context,
                                  ).textTheme.titleMedium,
                                ),
                                const SizedBox(height: 8),
                                SegmentedPill<String>(
                                  options: const {
                                    'system': 'System',
                                    'light': 'Light',
                                    'dark': 'Dark',
                                  },
                                  value: themeMode,
                                  onChanged: onThemeModeChanged,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      _SettingsGroup(
                        title: 'Work week',
                        children: [
                          Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Week starts on',
                                  style: Theme.of(
                                    context,
                                  ).textTheme.titleMedium,
                                ),
                                const SizedBox(height: 8),
                                SegmentedPill<bool>(
                                  options: const {true: 'Mon', false: 'Sun'},
                                  value: weekStartsMonday,
                                  onChanged: onWeekStartChanged,
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  'Weekly goal',
                                  style: Theme.of(
                                    context,
                                  ).textTheme.titleMedium,
                                ),
                                ChipRow(
                                  selectedIndex: const [
                                    0,
                                    20,
                                    30,
                                    35,
                                    40,
                                    45,
                                    50,
                                  ].indexOf(weeklyGoalHours),
                                  children: [
                                    for (final hours in [
                                      0,
                                      20,
                                      30,
                                      35,
                                      40,
                                      45,
                                      50,
                                    ])
                                      ChoiceChip(
                                        label: Text(
                                          hours == 0 ? 'Off' : '${hours}h',
                                        ),
                                        selected: hours == weeklyGoalHours,
                                        onSelected: (_) =>
                                            onWeeklyGoalHoursChanged?.call(
                                              hours,
                                            ),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      _SettingsGroup(
                        title: 'Reminders',
                        children: [
                          _SettingsTile(
                            icon: Icons.notifications_none_rounded,
                            title: 'Daily reminder',
                            subtitle: remindersEnabled
                                ? 'Daily around ${_formatReminderTime()}'
                                : 'Off',
                            trailing: Switch.adaptive(
                              value: remindersEnabled,
                              onChanged: onRemindersChanged,
                            ),
                            onTap: () => onRemindersChanged(!remindersEnabled),
                          ),
                          AnimatedSize(
                            duration: Motion.duration(context),
                            child: remindersEnabled
                                ? _SettingsTile(
                                    icon: Icons.schedule_rounded,
                                    title: 'Reminder time',
                                    subtitle: _formatReminderTime(),
                                    onTap: () =>
                                        _showReminderTimePicker(context),
                                    isLast: true,
                                  )
                                : const SizedBox.shrink(),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      _SettingsGroup(
                        title: 'Projects',
                        children: [
                          if (projects.isEmpty) const _SettingsEmptyRow(),
                          _SettingsTile(
                            icon: Icons.add_business_outlined,
                            title: 'Add project',
                            subtitle: 'Create a project for new work',
                            onTap: () => _showAddProject(context),
                            isLast: projects.isEmpty,
                          ),
                          ...projects.asMap().entries.map(
                            (item) => _SettingsTile(
                              icon: Icons.folder_outlined,
                              title: item.value,
                              subtitle: _projectSubtitle(item.value),
                              onTap: () =>
                                  _showProjectActions(context, item.value),
                              isLast: item.key == projects.length - 1,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      _SettingsGroup(
                        title: 'Backup & data',
                        children: [
                          _SettingsTile(
                            icon: Icons.download_outlined,
                            title: 'Export entries (CSV)',
                            subtitle: 'Save, share, or copy CSV summary',
                            onTap: () => _exportEntries(context),
                          ),
                          _SettingsTile(
                            icon: Icons.save_alt_outlined,
                            title: 'Back up workspace',
                            subtitle: 'Save all local data as JSON',
                            onTap: onBackupWorkspace,
                          ),
                          _SettingsTile(
                            icon: Icons.ios_share_outlined,
                            title: 'Share workspace backup',
                            subtitle: 'Send a JSON backup to another app',
                            onTap: onShareBackup,
                          ),
                          _SettingsTile(
                            icon: Icons.upload_file_outlined,
                            title: 'Restore workspace',
                            subtitle: 'Replace local data from a JSON backup',
                            onTap: onRestoreBackup,
                          ),
                          _SettingsTile(
                            icon: Icons.history_rounded,
                            title: 'Local backups',
                            subtitle:
                                'Automatic daily snapshots, newest '
                                '${LocalBackupService.maxBackups} kept',
                            onTap: onOpenLocalBackups,
                          ),
                          _SettingsTile(
                            icon: Icons.cloud_outlined,
                            title: 'Google Drive backups',
                            subtitle: GoogleDriveBackupService.isConfigured
                                ? 'Back up and restore private cloud snapshots'
                                : 'Requires Google Cloud OAuth setup',
                            onTap: onOpenGoogleDriveBackups,
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      _SettingsGroup(
                        title: 'Danger zone',
                        children: [
                          _SettingsTile(
                            icon: Icons.delete_sweep_outlined,
                            title: 'Clear all workspace data',
                            subtitle: 'Remove entries and projects',
                            onTap: onClearWorkspace,
                            accentColor: Theme.of(context).grove.danger,
                            isLast: true,
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      _SettingsGroup(
                        title: 'About',
                        children: [
                          _SettingsTile(
                            icon: Icons.info_outline_rounded,
                            title: 'About Grove',
                            subtitle: 'Version $displayVersion',
                            onTap: () {
                              showModalBottomSheet<void>(
                                context: context,
                                useSafeArea: true,
                                builder: (context) => GroveSheet(
                                  title: 'About Grove',
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Icon(
                                        Icons.spa_rounded,
                                        color: Theme.of(context).grove.brand,
                                        size: 48,
                                      ),
                                      const SizedBox(height: 16),
                                      Text(
                                        'Grove',
                                        style: Theme.of(
                                          context,
                                        ).textTheme.displaySmall,
                                      ),
                                      Text('Version $displayVersion'),
                                      const SizedBox(height: 16),
                                      const Text(
                                        'A quiet space for recording the work you complete and learning where your time goes.',
                                      ),
                                      TextButton(
                                        onPressed: () => showLicensePage(
                                          context: context,
                                          applicationName: 'Grove',
                                          applicationVersion: displayVersion,
                                        ),
                                        child: const Text(
                                          'Open-source licenses',
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                            isLast: true,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _projectSubtitle(String project) {
    final count = entries.where((entry) => entry.project == project).length;
    final minutes = entries
        .where((entry) => entry.project == project)
        .fold(0, (total, entry) => total + entry.minutes);
    return '$count ${count == 1 ? 'entry' : 'entries'}  ·  ${formatDuration(Duration(minutes: minutes))}';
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
    onAddProject(project);
  }

  Future<void> _showProjectActions(BuildContext context, String project) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Rename project'),
              onTap: () => Navigator.pop(context, 'rename'),
            ),
            if (projects.length > 1)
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
      onDeleteProject(project);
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
    onRenameProject(project, renamed);
  }

  Future<void> _showReminderTimePicker(BuildContext context) async {
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: reminderHour, minute: reminderMinute),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: Theme.of(
            context,
          ).colorScheme.copyWith(primary: Theme.of(context).appForest),
        ),
        child: child!,
      ),
    );
    if (!context.mounted || time == null) return;
    onReminderTimeChanged(time.hour, time.minute);
  }

  String _formatReminderTime() {
    final hour12 = reminderHour % 12 == 0 ? 12 : reminderHour % 12;
    final period = reminderHour < 12 ? 'AM' : 'PM';
    final minute = reminderMinute.toString().padLeft(2, '0');
    return '$hour12:$minute $period';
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
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Export entries as CSV',
                style: Theme.of(sheetContext).textTheme.headlineSmall,
              ),
              const SizedBox(height: 4),
              Text(
                'Exporting all $count ${count == 1 ? 'entry' : 'entries'} in your workspace.',
                style: Theme.of(sheetContext).textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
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

class GroveSheetOption<T> {
  const GroveSheetOption({required this.value, required this.label});

  final T value;
  final String label;
}

class GroveOptionSheet<T> extends StatelessWidget {
  const GroveOptionSheet({
    super.key,
    required this.title,
    required this.options,
    required this.selectedValue,
  });

  final String title;
  final List<GroveSheetOption<T>> options;
  final T selectedValue;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 10),
            RadioGroup<T>(
              groupValue: selectedValue,
              onChanged: (value) {
                if (value != null) Navigator.of(context).pop(value);
              },
              child: Column(
                children: options
                    .map(
                      (option) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Radio<T>(value: option.value),
                        title: Text(option.label),
                        onTap: () => Navigator.of(context).pop(option.value),
                      ),
                    )
                    .toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingsGroup extends StatelessWidget {
  const _SettingsGroup({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            title.toUpperCase(),
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.appMutedInk,
              fontSize: 11,
              letterSpacing: 1.2,
            ),
          ),
        ),
        Material(
          color: theme.appSurface,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Radii.md),
            side: BorderSide(color: theme.appLine),
          ),
          child: Column(children: children),
        ),
      ],
    );
  }
}

class _SettingsTile extends StatelessWidget {
  const _SettingsTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.trailing,
    this.isLast = false,
    this.accentColor,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Widget? trailing;
  final bool isLast;
  final Color? accentColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        ListTile(
          onTap: onTap,
          tileColor: accentColor == null ? null : theme.grove.dangerSoft,
          leading: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: accentColor == null
                  ? theme.grove.brandSoft
                  : theme.grove.dangerSoft,
              borderRadius: BorderRadius.circular(Radii.sm),
            ),
            child: icon == Icons.folder_outlined
                ? Center(
                    child: Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: theme.grove.projectColor(title),
                      ),
                    ),
                  )
                : Icon(icon, size: 20, color: accentColor ?? theme.appForest),
          ),
          title: Text(
            title,
            style: theme.textTheme.titleMedium?.copyWith(color: accentColor),
          ),
          subtitle: Text(subtitle),
          trailing:
              trailing ??
              (icon == Icons.folder_outlined
                  ? IconButton(
                      tooltip: 'Project actions',
                      onPressed: onTap,
                      icon: const Icon(Icons.more_horiz_rounded),
                    )
                  : Icon(
                      Icons.chevron_right_rounded,
                      color: theme.appMutedInk,
                    )),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 3,
          ),
        ),
        if (!isLast) const Divider(height: 1, indent: 68, endIndent: 16),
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
