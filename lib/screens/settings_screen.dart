import 'package:flutter/material.dart';

import '../app_info.dart';
import '../theme/app_theme.dart';
import '../widgets/ui/grove_sheet.dart';
import '../widgets/ui/grove_sliver_header.dart';
import '../widgets/ui/segmented_pill.dart';
import '../widgets/ui/settings_group.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    required this.projectCount,
    required this.onOpenProjects,
    required this.onOpenDataBackup,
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
    super.key,
  });

  final int projectCount;
  final VoidCallback onOpenProjects;
  final VoidCallback onOpenDataBackup;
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
                      SettingsGroup(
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
                      SettingsGroup(
                        title: 'Work week',
                        children: [
                          _SettingsValueTile(
                            title: 'Week starts on',
                            value: weekStartsMonday ? 'Monday' : 'Sunday',
                            onTap: () => _showWeekStartChoices(context),
                          ),
                          _SettingsValueTile(
                            title: 'Weekly goal',
                            value: _goalLabel(weeklyGoalHours),
                            onTap: onWeeklyGoalHoursChanged == null
                                ? null
                                : () => _showGoalChoices(context),
                            isLast: true,
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      SettingsGroup(
                        title: 'Reminders',
                        children: [
                          SwitchListTile.adaptive(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 3,
                            ),
                            title: Text(
                              'Daily reminder',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            value: remindersEnabled,
                            onChanged: onRemindersChanged,
                          ),
                          if (remindersEnabled) ...[
                            const Divider(height: 1, indent: 16, endIndent: 16),
                            _SettingsValueTile(
                              title: 'Reminder time',
                              value: _formatReminderTime(),
                              onTap: () => _showReminderTimePicker(context),
                              isLast: true,
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 24),
                      SettingsGroup(
                        title: 'Workspace',
                        children: [
                          SettingsTile(
                            icon: Icons.folder_open_outlined,
                            title: 'Projects',
                            subtitle: projectCount == 0
                                ? 'Add your first project'
                                : '$projectCount ${projectCount == 1 ? 'project' : 'projects'}',
                            onTap: onOpenProjects,
                          ),
                          SettingsTile(
                            icon: Icons.inventory_2_outlined,
                            title: 'Data & backup',
                            subtitle: 'Export, back up or restore your work',
                            onTap: onOpenDataBackup,
                            isLast: true,
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      SettingsGroup(
                        title: 'About',
                        children: [
                          SettingsTile(
                            icon: Icons.info_outline_rounded,
                            title: 'About Grove',
                            subtitle: 'Version $displayVersion',
                            onTap: () {
                              showModalBottomSheet<void>(
                                context: context,
                                isScrollControlled: true,
                                useSafeArea: true,
                                builder: (context) => GroveSheet(
                                  title: 'About Grove',
                                  scrollHeader: true,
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
                                      const SizedBox(height: 8),
                                      const Text(
                                        'Grove saves your work on this device. You can use it without an account. Android may also back up app data if device backup is on.',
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

  Future<void> _showWeekStartChoices(BuildContext context) async {
    final choice = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => GroveOptionSheet<bool>(
        title: 'Week starts on',
        options: const [
          GroveSheetOption(value: true, label: 'Monday'),
          GroveSheetOption(value: false, label: 'Sunday'),
        ],
        selectedValue: weekStartsMonday,
      ),
    );
    if (context.mounted && choice != null) onWeekStartChanged(choice);
  }

  String _goalLabel(int hours) => hours == 0 ? 'Off' : '${hours}h';

  Future<void> _showGoalChoices(BuildContext context) async {
    final goalHours = {0, 20, 30, 35, 40, 45, 50, weeklyGoalHours}.toList()
      ..sort();
    final choice = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => GroveOptionSheet<int>(
        title: 'Weekly goal',
        options: [
          for (final hours in goalHours)
            GroveSheetOption(value: hours, label: _goalLabel(hours)),
        ],
        selectedValue: weeklyGoalHours,
        beforeChoices: const _CustomGoalInput(),
      ),
    );
    if (context.mounted && choice != null) {
      onWeeklyGoalHoursChanged?.call(choice);
    }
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
    this.beforeChoices,
  });

  final String title;
  final List<GroveSheetOption<T>> options;
  final T selectedValue;
  final Widget? beforeChoices;

  @override
  Widget build(BuildContext context) {
    return GroveSheet(
      title: title,
      scrollHeader: true,
      child: RadioGroup<T>(
        groupValue: selectedValue,
        onChanged: (value) {
          if (value != null) Navigator.of(context).pop(value);
        },
        child: Column(
          children: [
            ?beforeChoices,
            for (final option in options)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Radio<T>(value: option.value),
                title: Text(option.label),
                onTap: () => Navigator.of(context).pop(option.value),
              ),
          ],
        ),
      ),
    );
  }
}

class _SettingsValueTile extends StatelessWidget {
  const _SettingsValueTile({
    required this.title,
    required this.value,
    required this.onTap,
    this.isLast = false,
  });

  final String title;
  final String value;
  final VoidCallback? onTap;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        // Keep both labels readable even when they cannot comfortably
        // share a line at the user's text scale.
        final stackValue =
            constraints.maxWidth < 420 &&
            MediaQuery.textScalerOf(context).scale(14) > 22;
        final valueText = Text(
          value,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.grove.inkMuted,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        );
        return Column(
          children: [
            ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 3,
              ),
              onTap: onTap,
              title: Text(title, style: theme.textTheme.titleMedium),
              subtitle: stackValue ? valueText : null,
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!stackValue) valueText,
                  if (onTap != null)
                    Icon(
                      Icons.chevron_right_rounded,
                      color: theme.grove.inkMuted,
                    ),
                ],
              ),
            ),
            if (!isLast) const Divider(height: 1, indent: 16, endIndent: 16),
          ],
        );
      },
    );
  }
}

class _CustomGoalInput extends StatefulWidget {
  const _CustomGoalInput();

  @override
  State<_CustomGoalInput> createState() => _CustomGoalInputState();
}

class _CustomGoalInputState extends State<_CustomGoalInput> {
  final _hours = TextEditingController();
  bool _invalid = false;

  @override
  void dispose() {
    _hours.dispose();
    super.dispose();
  }

  void _submit() {
    // Reject fractions and pasted non-decimal values instead of changing
    // their meaning. Only the separate Off choice can clear the goal.
    final text = _hours.text.trim();
    final hours = int.tryParse(text, radix: 10);
    if (hours == null || hours < 1 || hours > 168) {
      setState(() => _invalid = true);
      return;
    }
    Navigator.of(context).pop(hours);
  }

  @override
  Widget build(BuildContext context) {
    final field = TextField(
      controller: _hours,
      keyboardType: TextInputType.number,
      textInputAction: TextInputAction.done,
      onSubmitted: (_) => _submit(),
      onChanged: (_) {
        if (_invalid) setState(() => _invalid = false);
      },
      decoration: InputDecoration(
        labelText: 'Custom hours',
        hintText: '1–168',
        errorText: _invalid ? 'Enter a whole number from 1 to 168.' : null,
        errorMaxLines: 5,
      ),
    );
    final save = FilledButton(onPressed: _submit, child: const Text('Save'));
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: MediaQuery.textScalerOf(context).scale(14) > 20
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [field, const SizedBox(height: 12), save],
            )
          : Row(
              children: [
                Expanded(child: field),
                const SizedBox(width: 12),
                save,
              ],
            ),
    );
  }
}
