import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../data/work_tracker_repository.dart';
import '../data/workspace_backup.dart';
import '../models/work_entry.dart';
import '../theme/app_theme.dart';
import 'home_screen.dart';
import 'insights_screen.dart';
import 'settings_screen.dart';
import 'timeline_screen.dart';
import 'workspace_controller.dart';

class AppShell extends StatefulWidget {
  const AppShell({this.repository, super.key});

  final WorkTrackerRepository? repository;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  late final WorkspaceController _workspace;
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    final repository =
        widget.repository ??
        InMemoryWorkTrackerRepository(
          snapshot: WorkspaceSnapshot(
            entries: WorkspaceController.seedEntries(),
            projects: WorkspaceController.seedProjects(),
            isInitialized: true,
          ),
        );
    _workspace = WorkspaceController(repository: repository)
      ..onSaveError = _showSaveError
      ..load();
  }

  @override
  void dispose() {
    _workspace.dispose();
    super.dispose();
  }

  void _showSaveError() {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('Your latest change could not be saved.')),
      );
  }

  void _openTimeline() {
    setState(() => _selectedIndex = 1);
  }

  Future<void> _backupWorkspace({required bool share}) async {
    try {
      await _workspace.flushPersistence();
      if (!mounted) return;
      final snapshot = _workspace.workspaceSnapshot();
      if (share) {
        await SharePlus.instance.share(
          ShareParams(
            title: 'Work Tracker backup',
            files: [
              XFile.fromData(
                WorkspaceBackup.bytes(snapshot),
                name: 'work_tracker_backup.json',
                mimeType: 'application/json',
              ),
            ],
            fileNameOverrides: const ['work_tracker_backup.json'],
          ),
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Workspace backup ready to share')),
          );
        }
      } else {
        final saved = await WorkspaceBackup.saveToDevice(snapshot);
        if (!mounted || !saved) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Workspace backup saved')));
      }
    } catch (error) {
      debugPrint('Unable to create workspace backup: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Workspace backup could not be created.'),
          ),
        );
      }
    }
  }

  Future<void> _restoreBackup() async {
    try {
      final imported = await WorkspaceBackup.pickFromDevice();
      if (!mounted || imported == null) return;
      final action = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Restore workspace backup?'),
          content: Text(
            'The backup contains ${imported.entries?.length ?? 0} entries and ${imported.projects?.length ?? 0} projects. Replace the current workspace or merge entries into it. Merge keeps current preferences.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            OutlinedButton(
              onPressed: () => Navigator.pop(context, 'merge'),
              child: const Text('Merge entries'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, 'replace'),
              child: const Text('Replace'),
            ),
          ],
        ),
      );
      if (action != null && mounted) {
        final restored = action == 'merge'
            ? _mergeWorkspace(imported)
            : imported.copyWith(isInitialized: true);
        final restoredSuccessfully = await _workspace.replaceWorkspace(
          restored,
        );
        if (restoredSuccessfully && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                action == 'merge'
                    ? 'Workspace backup merged'
                    : 'Workspace backup restored',
              ),
            ),
          );
        }
      }
    } on FormatException catch (error) {
      debugPrint('Invalid workspace backup: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('That backup file is invalid.')),
        );
      }
    } catch (error) {
      debugPrint('Unable to restore workspace backup: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Workspace backup could not be restored.'),
          ),
        );
      }
    }
  }

  WorkspaceSnapshot _mergeWorkspace(WorkspaceSnapshot imported) {
    final entriesById = <String, WorkEntry>{
      for (final entry in _workspace.entries) entry.id: entry,
    };
    for (final entry in imported.entries ?? const <WorkEntry>[]) {
      final existing = entriesById[entry.id];
      if (existing == null || _entriesMatch(existing, entry)) {
        entriesById[entry.id] = entry;
        continue;
      }

      var importedId = '${entry.id}-imported';
      var suffix = 2;
      while (entriesById.containsKey(importedId)) {
        importedId = '${entry.id}-imported-$suffix';
        suffix++;
      }
      entriesById[importedId] = entry.copyWith(id: importedId);
    }

    final projects = WorkspaceController.normalizeProjects([
      ..._workspace.projects,
      ...?imported.projects,
      ...entriesById.values.map((entry) => entry.project),
    ]);
    final normalizedEntries = entriesById.values
        .map(
          (entry) => entry.copyWith(
            project: projects.firstWhere(
              (project) => project.toLowerCase() == entry.project.toLowerCase(),
              orElse: () => entry.project.trim(),
            ),
          ),
        )
        .toList(growable: false);

    return WorkspaceSnapshot(
      entries: normalizedEntries,
      projects: projects,
      weeklyGoalHours: _workspace.weeklyGoalHours,
      weekStartsMonday: _workspace.weekStartsMonday,
      remindersEnabled: _workspace.remindersEnabled,
      includeDemoData: _workspace.includeDemoData,
      isInitialized: true,
    );
  }

  bool _entriesMatch(WorkEntry first, WorkEntry second) {
    return first.title == second.title &&
        first.project == second.project &&
        first.duration == second.duration &&
        calendarDate(first.date) == calendarDate(second.date) &&
        first.category == second.category &&
        first.note == second.note &&
        first.isDemo == second.isDemo;
  }

  Future<void> _clearWorkspace() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear workspace?'),
        content: const Text(
          'This permanently removes all entries and projects from this device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Clear all data'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _workspace.clearWorkspace();
    if (mounted && _workspace.loadError == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Workspace cleared')));
    }
  }

  void _removeEntry(WorkEntry entry) {
    final removedIndex = _workspace.removeEntry(entry);
    if (removedIndex == null) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Removed "${entry.title}"'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () {
              if (!mounted) return;
              _workspace.restoreEntry(entry, removedIndex);
            },
          ),
        ),
      );
  }

  void _addProject(String project) {
    if (!_workspace.addProject(project)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('That project already exists')),
      );
    }
  }

  void _renameProject(String oldName, String newName) {
    if (!_workspace.renameProject(oldName, newName)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Choose a unique project name')),
      );
    }
  }

  void _deleteProject(String project) {
    if (!_workspace.deleteProject(project)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Rename this project or move its entries before deleting it',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _workspace,
      builder: (context, _) {
        if (_workspace.isLoading) {
          return const Scaffold(
            body: SafeArea(child: Center(child: CircularProgressIndicator())),
          );
        }

        if (_workspace.loadError != null) {
          return Scaffold(
            body: SafeArea(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.cloud_off_outlined,
                        color: AppColors.forest,
                        size: 38,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _workspace.loadError!,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: _workspace.retryLoad,
                        child: const Text('Try again'),
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: () => _confirmRestoreSampleWorkspace(context),
                        child: const Text('Restore sample workspace'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }

        if (_workspace.needsWorkspaceSetup) {
          return _WorkspaceSetup(
            onChooseSample: () => _workspace.replaceWorkspace(
              _sampleWorkspace(),
            ),
            onChooseEmpty: () => _workspace.replaceWorkspace(
              const WorkspaceSnapshot(
                entries: [],
                projects: [],
                weeklyGoalHours: 40,
                weekStartsMonday: true,
                remindersEnabled: false,
                includeDemoData: false,
                isInitialized: true,
              ),
            ),
          );
        }

        final useRail = MediaQuery.sizeOf(context).width >= 600;

        return Scaffold(
          body: Row(
            children: [
              if (useRail)
                _SideNavigation(
                  selectedIndex: _selectedIndex,
                  onDestinationSelected: (index) {
                    setState(() => _selectedIndex = index);
                  },
                ),
              Expanded(
                child: IndexedStack(
                  index: _selectedIndex,
                  children: [
                    HomeScreen(
                      entries: _workspace.entries,
                      projects: _workspace.projects,
                      weeklyGoalHours: _workspace.weeklyGoalHours,
                      weekStartsMonday: _workspace.weekStartsMonday,
                      onAddEntry: _workspace.addEntry,
                      onEditEntry: _workspace.updateEntry,
                      onOpenTimeline: _openTimeline,
                      onDeleteEntry: _removeEntry,
                    ),
                    TimelineScreen(
                      entries: _workspace.entries,
                      projects: _workspace.projects,
                      queryEntries: _workspace.queryEntries,
                      onEditEntry: _workspace.updateEntry,
                      onDeleteEntry: _removeEntry,
                    ),
                    InsightsScreen(
                      entries: _workspace.includeDemoData
                          ? _workspace.entries
                          : _workspace.entries
                                .where((entry) => !entry.isDemo)
                                .toList(),
                      weeklyGoalHours: _workspace.weeklyGoalHours,
                      weekStartsMonday: _workspace.weekStartsMonday,
                      includeDemoData: _workspace.includeDemoData,
                      queryEntries: _workspace.queryEntries,
                    ),
                    SettingsScreen(
                      entries: _workspace.entries,
                      projects: _workspace.projects,
                      weeklyGoalHours: _workspace.weeklyGoalHours,
                      weekStartsMonday: _workspace.weekStartsMonday,
                      remindersEnabled: _workspace.remindersEnabled,
                      includeDemoData: _workspace.includeDemoData,
                      onWeeklyGoalChanged: _workspace.changeWeeklyGoal,
                      onWeekStartChanged: _workspace.changeWeekStart,
                      onRemindersChanged: _workspace.changeReminders,
                      onIncludeDemoDataChanged:
                          _workspace.changeIncludeDemoData,
                      onBackupWorkspace: () => _backupWorkspace(share: false),
                      onShareBackup: () => _backupWorkspace(share: true),
                      onRestoreBackup: _restoreBackup,
                      onClearWorkspace: _clearWorkspace,
                      onRestoreSampleWorkspace: () =>
                          _confirmRestoreSampleWorkspace(context),
                      onAddProject: _addProject,
                      onRenameProject: _renameProject,
                      onDeleteProject: _deleteProject,
                    ),
                  ],
                ),
              ),
            ],
          ),
          bottomNavigationBar: useRail
              ? null
              : _BottomNavigation(
                  selectedIndex: _selectedIndex,
                  onDestinationSelected: (index) {
                    setState(() => _selectedIndex = index);
                  },
                ),
        );
      },
    );
  }

  WorkspaceSnapshot _sampleWorkspace() {
    return WorkspaceSnapshot(
      entries: WorkspaceController.seedEntries(),
      projects: WorkspaceController.seedProjects(),
      weeklyGoalHours: 40,
      weekStartsMonday: true,
      remindersEnabled: false,
      includeDemoData: false,
      isInitialized: true,
    );
  }

  Future<void> _confirmRestoreSampleWorkspace(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Restore sample workspace?'),
        content: const Text(
          'This clears the saved local workspace and replaces it with sample entries.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Restore'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await _workspace.replaceWorkspace(_sampleWorkspace());
    }
  }
}

class _WorkspaceSetup extends StatelessWidget {
  const _WorkspaceSetup({
    required this.onChooseSample,
    required this.onChooseEmpty,
  });

  final Future<void> Function() onChooseSample;
  final Future<void> Function() onChooseEmpty;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(
                      color: AppColors.forest,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: const Icon(
                      Icons.insights_rounded,
                      color: AppColors.coral,
                      size: 30,
                    ),
                  ),
                  const SizedBox(height: 26),
                  Text(
                    'Set up your workspace.',
                    style: Theme.of(context).textTheme.displaySmall,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Choose how you want to begin. You can restore sample data or import a backup later from Settings.',
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 28),
                  FilledButton.icon(
                    onPressed: onChooseSample,
                    icon: const Icon(Icons.auto_awesome_outlined),
                    label: const Text('Explore sample data'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(56),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Includes example entries marked as sample data.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 20),
                  OutlinedButton.icon(
                    onPressed: onChooseEmpty,
                    icon: const Icon(Icons.edit_note_outlined),
                    label: const Text('Start with an empty workspace'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(56),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Begin with no entries or projects and add only your own work.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BottomNavigation extends StatelessWidget {
  const _BottomNavigation({
    required this.selectedIndex,
    required this.onDestinationSelected,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  @override
  Widget build(BuildContext context) {
    return NavigationBar(
      selectedIndex: selectedIndex,
      onDestinationSelected: onDestinationSelected,
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.grid_view_outlined),
          selectedIcon: Icon(Icons.grid_view_rounded),
          label: 'Overview',
        ),
        NavigationDestination(
          icon: Icon(Icons.view_agenda_outlined),
          selectedIcon: Icon(Icons.view_agenda_rounded),
          label: 'Timeline',
        ),
        NavigationDestination(
          icon: Icon(Icons.insights_outlined),
          selectedIcon: Icon(Icons.insights_rounded),
          label: 'Insights',
        ),
        NavigationDestination(
          icon: Icon(Icons.tune_outlined),
          selectedIcon: Icon(Icons.tune_rounded),
          label: 'Settings',
        ),
      ],
    );
  }
}

class _SideNavigation extends StatelessWidget {
  const _SideNavigation({
    required this.selectedIndex,
    required this.onDestinationSelected,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  @override
  Widget build(BuildContext context) {
    final extended = MediaQuery.sizeOf(context).width >= 900;

    return SafeArea(
      child: Container(
        width: extended ? 220 : 86,
        color: AppColors.white,
        child: NavigationRail(
          backgroundColor: AppColors.white,
          extended: extended,
          minWidth: 86,
          minExtendedWidth: 220,
          selectedIndex: selectedIndex,
          onDestinationSelected: onDestinationSelected,
          labelType: extended ? null : NavigationRailLabelType.all,
          leading: Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 28),
            child: _RailBrand(extended: extended),
          ),
          destinations: const [
            NavigationRailDestination(
              icon: Icon(Icons.grid_view_outlined),
              selectedIcon: Icon(Icons.grid_view_rounded),
              label: Text('Overview'),
            ),
            NavigationRailDestination(
              icon: Icon(Icons.view_agenda_outlined),
              selectedIcon: Icon(Icons.view_agenda_rounded),
              label: Text('Timeline'),
            ),
            NavigationRailDestination(
              icon: Icon(Icons.insights_outlined),
              selectedIcon: Icon(Icons.insights_rounded),
              label: Text('Insights'),
            ),
            NavigationRailDestination(
              icon: Icon(Icons.tune_outlined),
              selectedIcon: Icon(Icons.tune_rounded),
              label: Text('Settings'),
            ),
          ],
        ),
      ),
    );
  }
}

class _RailBrand extends StatelessWidget {
  const _RailBrand({required this.extended});

  final bool extended;

  @override
  Widget build(BuildContext context) {
    final mark = Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: AppColors.forest,
        borderRadius: BorderRadius.circular(14),
      ),
      child: const Icon(Icons.insights_rounded, color: AppColors.coral),
    );

    if (!extended) return mark;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        mark,
        const SizedBox(width: 11),
        Text(
          'WORK TRACKER',
          style: Theme.of(
            context,
          ).textTheme.labelLarge?.copyWith(letterSpacing: 1.1, fontSize: 11),
        ),
      ],
    );
  }
}
