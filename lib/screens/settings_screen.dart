import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../models/work_entry.dart';
import '../theme/app_theme.dart';
import '../widgets/work_entry_tile.dart';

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
    required this.onWeekStartChanged,
    required this.onRemindersChanged,
    required this.onReminderTimeChanged,
    required this.onThemeModeChanged,
    this.onWeeklyGoalHoursChanged,
    required this.onBackupWorkspace,
    required this.onShareBackup,
    required this.onRestoreBackup,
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
  final ValueChanged<bool> onWeekStartChanged;
  final ValueChanged<bool> onRemindersChanged;
  final void Function(int hour, int minute) onReminderTimeChanged;
  final ValueChanged<String> onThemeModeChanged;
  final ValueChanged<int>? onWeeklyGoalHoursChanged;
  final VoidCallback onBackupWorkspace;
  final VoidCallback onShareBackup;
  final VoidCallback onRestoreBackup;
  final VoidCallback onClearWorkspace;
  final ValueChanged<String> onAddProject;
  final void Function(String oldName, String newName) onRenameProject;
  final ValueChanged<String> onDeleteProject;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 780),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
            children: [
              Text('Settings', style: Theme.of(context).textTheme.displaySmall),
              const SizedBox(height: 5),
              Text(
                'Shape Work Tracker around the way you work.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 22),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Theme.of(context).appForest,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                        color: AppColors.coral,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        'WT',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(color: Theme.of(context).appOnForest),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Your workspace',
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(color: Theme.of(context).appOnForest),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${entries.length} entries recorded',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: Theme.of(context).appForestLight),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              _SettingsGroup(
                title: 'Preferences',
                children: [
                  _SettingsTile(
                    icon: Icons.brightness_6_outlined,
                    title: 'Theme',
                    subtitle: switch (themeMode) {
                      'light' => 'Light',
                      'dark' => 'Dark',
                      _ => 'Follow system',
                    },
                    onTap: () => _showThemeModePicker(context),
                  ),
                  _SettingsTile(
                    icon: Icons.calendar_month_outlined,
                    title: 'Week starts on',
                    subtitle: weekStartsMonday ? 'Monday' : 'Sunday',
                    onTap: () => _showWeekStartPicker(context),
                  ),
                  _SettingsTile(
                    icon: Icons.flag_outlined,
                    title: 'Weekly goal',
                    subtitle: weeklyGoalHours > 0
                        ? '$weeklyGoalHours hours / week'
                        : 'Off',
                    onTap: () => _showWeeklyGoalPicker(context),
                  ),
                  _SettingsTile(
                    icon: Icons.notifications_none_rounded,
                    title: 'Reminders',
                    subtitle: remindersEnabled
                        ? 'Daily at ${_formatReminderTime()}'
                        : 'Off',
                    trailing: Switch.adaptive(
                      value: remindersEnabled,
                      onChanged: onRemindersChanged,
                    ),
                    onTap: () => onRemindersChanged(!remindersEnabled),
                  ),
                  _SettingsTile(
                    icon: Icons.schedule_rounded,
                    title: 'Reminder time',
                    subtitle: _formatReminderTime(),
                    onTap: () => _showReminderTimePicker(context),
                    isLast: true,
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
                      onTap: () => _showProjectActions(context, item.value),
                      isLast: item.key == projects.length - 1,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _SettingsGroup(
                title: 'Data',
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
                    icon: Icons.delete_sweep_outlined,
                    title: 'Clear all workspace data',
                    subtitle: 'Remove entries and projects',
                    onTap: onClearWorkspace,
                    accentColor: AppColors.danger,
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
                    title: 'About Work Tracker',
                    subtitle: 'Version 0.1.0',
                    onTap: () {
                      showAboutDialog(
                        context: context,
                        applicationName: 'Work Tracker',
                        applicationVersion: '0.1.0',
                        applicationIcon: Icon(
                          Icons.insights_rounded,
                          color: Theme.of(context).appForest,
                        ),
                        children: const [
                          Text(
                            'A quiet space for recording the work you complete and learning where your time goes.',
                          ),
                        ],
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

  Future<void> _showThemeModePicker(BuildContext context) async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => _OptionSheet<String>(
        title: 'Theme',
        options: const [
          _SheetOption(value: 'system', label: 'Follow system'),
          _SheetOption(value: 'light', label: 'Light'),
          _SheetOption(value: 'dark', label: 'Dark'),
        ],
        selectedValue: themeMode,
      ),
    );
    if (!context.mounted || selected == null) return;
    onThemeModeChanged(selected);
  }

  Future<void> _showWeeklyGoalPicker(BuildContext context) async {
    final selected = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (context) => _OptionSheet<int>(
        title: 'Weekly Work Goal',
        options: const [
          _SheetOption(value: 0, label: 'Off (No goal)'),
          _SheetOption(value: 20, label: '20 hours / week (Part-time)'),
          _SheetOption(value: 30, label: '30 hours / week'),
          _SheetOption(value: 35, label: '35 hours / week'),
          _SheetOption(value: 40, label: '40 hours / week (Full-time)'),
          _SheetOption(value: 45, label: '45 hours / week'),
          _SheetOption(value: 50, label: '50 hours / week'),
        ],
        selectedValue: weeklyGoalHours,
      ),
    );
    if (!context.mounted || selected == null) return;
    onWeeklyGoalHoursChanged?.call(selected);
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

  Future<void> _showWeekStartPicker(BuildContext context) async {
    final selectedStart = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (context) => _OptionSheet<bool>(
        title: 'Week starts on',
        options: const [
          _SheetOption(value: true, label: 'Monday'),
          _SheetOption(value: false, label: 'Sunday'),
        ],
        selectedValue: weekStartsMonday,
      ),
    );
    if (!context.mounted || selectedStart == null) return;
    onWeekStartChanged(selectedStart);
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
              ListTile(
                leading: const Icon(Icons.ios_share_outlined),
                title: const Text('Share CSV file'),
                subtitle: const Text('Send to another app or contact'),
                onTap: () async {
                  Navigator.pop(sheetContext);
                  await SharePlus.instance.share(
                    ShareParams(
                      title: 'Work Tracker Export',
                      files: [
                        XFile.fromData(
                          Uint8List.fromList(utf8.encode(csvContent)),
                          name: 'work_tracker_entries.csv',
                          mimeType: 'text/csv',
                        ),
                      ],
                      fileNameOverrides: const ['work_tracker_entries.csv'],
                    ),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.save_alt_outlined),
                title: const Text('Save CSV file to device'),
                subtitle: const Text('Save as a .csv file'),
                onTap: () async {
                  Navigator.pop(sheetContext);
                  final path = await FilePicker.platform.saveFile(
                    fileName: 'work_tracker_entries.csv',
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
              ListTile(
                leading: const Icon(Icons.copy_rounded),
                title: const Text('Copy CSV to clipboard'),
                subtitle: const Text('Copy raw CSV data as text'),
                onTap: () async {
                  Navigator.pop(sheetContext);
                  await Clipboard.setData(ClipboardData(text: csvContent));
                  if (context.mounted) {
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        const SnackBar(
                            content: Text('CSV summary copied to clipboard')),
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
    final escaped = value.replaceAll('"', '""').replaceAll('\r\n', ' ').replaceAll('\n', ' ');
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

class _SheetOption<T> {
  const _SheetOption({required this.value, required this.label});

  final T value;
  final String label;
}

class _OptionSheet<T> extends StatelessWidget {
  const _OptionSheet({
    required this.title,
    required this.options,
    required this.selectedValue,
  });

  final String title;
  final List<_SheetOption<T>> options;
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
        Container(
          decoration: BoxDecoration(
            color: theme.appSurface,
            borderRadius: BorderRadius.circular(19),
            border: Border.all(color: theme.appLine),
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
          leading: Icon(icon, color: accentColor ?? theme.appForest),
          title: Text(
            title,
            style: theme.textTheme.titleMedium?.copyWith(color: accentColor),
          ),
          subtitle: Text(subtitle),
          trailing:
              trailing ??
              Icon(
                Icons.chevron_right_rounded,
                color: theme.appMutedInk,
              ),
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
