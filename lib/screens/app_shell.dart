import 'dart:async';
import 'dart:ui' show ViewFocusEvent, ViewFocusState;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../data/grove_repository.dart';
import '../data/workspace_backup.dart';
import '../models/work_entry.dart';
import '../services/local_backup_service.dart';
import '../services/google_drive_backup_service.dart';
import '../services/notification_service.dart';
import '../theme/app_theme.dart';
import '../widgets/local_backups_sheet.dart';
import '../widgets/google_drive_backups_sheet.dart';
import '../widgets/timer_mini_player.dart';
import '../widgets/log_work_sheet.dart';
import '../widgets/work_entry_editor.dart';
import '../widgets/ui/grove_nav_bar.dart';
import '../widgets/ui/grove_sliver_header.dart';
import '../widgets/ui/empty_state.dart';
import '../widgets/ui/grove_sheet.dart';
import '../widgets/ui/action_tile.dart';
import '../widgets/ui/skeleton.dart';
import 'focus_session_page.dart';
import 'home_screen.dart';
import 'insights_screen.dart';
import 'settings_screen.dart';
import 'settings_workspace_pages.dart';
import 'timeline_screen.dart';
import 'workspace_controller.dart';

class AppShell extends StatefulWidget {
  const AppShell({required this.workspace, super.key});

  final WorkspaceController workspace;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  WorkspaceController get _workspace => widget.workspace;
  int _selectedIndex = 0;
  int _targetIndex = 0;
  bool _tabSwitching = false;
  late final AnimationController _tabFade;
  late final Animation<double> _tabOpacity;
  late final Animation<Offset> _tabSlide;
  final GlobalKey<TimelineScreenState> _timelineKey = GlobalKey();
  bool _launchActionHandled = false;
  late final GoogleDriveBackupService _driveBackupService =
      GoogleDriveBackupService();

  @override
  void initState() {
    super.initState();
    _tabFade = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      reverseDuration: const Duration(milliseconds: 180),
      value: 1,
    );
    _tabOpacity = CurvedAnimation(parent: _tabFade, curve: Curves.easeInOut);
    _tabSlide = Tween<Offset>(
      begin: const Offset(0, .012),
      end: Offset.zero,
    ).animate(_tabOpacity);
    _workspace.onSaveError = _showSaveError;
    _workspace.addListener(_onWorkspaceChanged);
    NotificationService.onAction = _handleNotificationAction;
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => unawaited(_applyLaunchAction()),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tabFade.dispose();
    _driveBackupService.dispose();
    _workspace.removeListener(_onWorkspaceChanged);
    if (NotificationService.onAction == _handleNotificationAction) {
      NotificationService.onAction = null;
    }
    if (_workspace.onSaveError == _showSaveError) {
      _workspace.onSaveError = null;
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_workspace.reconcileTimerFromStorage());
      unawaited(_workspace.refreshReminderClock());
    }
  }

  @override
  void didChangeViewFocus(ViewFocusEvent event) {
    if (event.state == ViewFocusState.focused) {
      unawaited(_workspace.reconcileTimerFromStorage());
    }
  }

  void _onWorkspaceChanged() {
    unawaited(_applyLaunchAction());
  }

  /// Reacts to a notification action that launched the app (for example the
  /// timer notification's Save button) once the workspace is loaded.
  Future<void> _applyLaunchAction() async {
    if (_launchActionHandled || _workspace.isLoading) return;
    _launchActionHandled = true;
    final action = await NotificationService.launchedAction();
    if (!mounted || action == null) return;
    _handleNotificationAction(action);
  }

  void _handleNotificationAction(LiveTimerNotificationAction action) {
    unawaited(_applyTimerNotificationAction(action));
  }

  Future<void> _applyTimerNotificationAction(
    LiveTimerNotificationAction action,
  ) async {
    await _workspace.reconcileTimerFromStorage();
    if (!mounted || action.sessionId != _workspace.timerSessionId) return;
    if (action.actionId != NotificationService.saveActionId &&
        action.revision != _workspace.timerRevision) {
      return;
    }
    switch (action.actionId) {
      case NotificationService.pauseActionId:
        _workspace.pauseTimer();
      case NotificationService.resumeActionId:
        _workspace.startTimer();
      case NotificationService.saveActionId:
        await _logLiveSession();
    }
  }

  void _showSaveError() {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('Your latest change could not be saved.')),
      );
  }

  /// Switches tabs with a quick fade-through so the change of context is
  /// visible while every screen keeps its state.
  Future<void> _selectTab(int index) async {
    if (index == _targetIndex && !_tabSwitching) return;
    HapticFeedback.selectionClick();
    _targetIndex = index;
    if (_tabSwitching) return;
    _tabSwitching = true;
    while (mounted && _targetIndex != _selectedIndex) {
      if (!mounted) break;
      final reduceMotion = MediaQuery.disableAnimationsOf(context);
      if (!reduceMotion) await _tabFade.reverse(from: 1);
      if (!mounted) break;
      setState(() => _selectedIndex = _targetIndex);
      if (reduceMotion) {
        _tabFade.value = 1;
      } else {
        await _tabFade.forward(from: 0);
      }
    }
    _tabSwitching = false;
  }

  final _insightsKey = GlobalKey<InsightsScreenState>();

  void _openInsights() {
    _insightsKey.currentState?.showCurrentWeek();
    unawaited(_selectTab(2));
  }

  Future<void> _logWork({DateTime? date}) async {
    final today = calendarDate(DateTime.now());
    final logDate =
        date ??
        (_selectedIndex == 0
            ? _homeKey.currentState?.activeDisplayDay
            : null) ??
        today;
    if (calendarDate(logDate).isAfter(today)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Choose today or a past day to log work.'),
        ),
      );
      return;
    }
    await showLogWorkSheet(
      context,
      workspace: _workspace,
      entries: _workspace.entries,
      projects: _workspace.projects,
      date: logDate,
      onAdd: _workspace.addEntry,
    );
  }

  final _homeKey = GlobalKey<HomeScreenState>();

  void _openFocus() => unawaited(
    showFocusSession(context, workspace: _workspace, onLog: _logLiveSession),
  );

  Future<void> _logOptions() async {
    final action = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) => GroveSheet(
        title: 'Log options',
        child: Column(
          children: [
            ActionTile(
              icon: Icons.play_arrow_rounded,
              title: 'Start timer',
              onTap: () => Navigator.pop(context, 'timer'),
            ),
            ActionTile(
              icon: Icons.add_rounded,
              title: 'Log work',
              onTap: () => Navigator.pop(context, 'log'),
            ),
            ActionTile(
              icon: Icons.history_rounded,
              title: 'Log yesterday',
              onTap: () => Navigator.pop(context, 'yesterday'),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (action == 'timer') {
      _workspace.startTimer();
      _openFocus();
    }
    if (action == 'log') await _logWork();
    if (action == 'yesterday') {
      final now = DateTime.now();
      await _logWork(date: DateTime(now.year, now.month, now.day - 1));
    }
  }

  void _openTimelineFiltered({
    String? category,
    String? project,
    DateTime? from,
    DateTime? through,
  }) {
    unawaited(_selectTab(1));
    _timelineKey.currentState?.applyFilter(
      category: category,
      project: project,
      from: from,
      through: through,
    );
  }

  Future<void> _logLiveSession() => showLiveTimerLogReview(context, _workspace);

  Future<void> _backupWorkspace({required bool share}) async {
    try {
      await _workspace.flushPersistence();
      if (!mounted) return;
      final snapshot = _workspace.workspaceSnapshot();
      if (share) {
        await SharePlus.instance.share(
          ShareParams(
            title: 'Grove backup',
            files: [
              XFile.fromData(
                WorkspaceBackup.bytes(snapshot),
                name: 'grove_backup.json',
                mimeType: 'application/json',
              ),
            ],
            fileNameOverrides: const ['grove_backup.json'],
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
      await _applyRestore(imported);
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

  /// Confirms and applies an imported snapshot, whether it came from a file
  /// or the local rotation.
  Future<void> _applyRestore(WorkspaceSnapshot imported) async {
    final action = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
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
    if (action == null || !mounted) return;

    if (action == 'merge') {
      final outcome = await _workspace.mergeWorkspace(imported);
      if (!mounted) return;
      final message = switch (outcome) {
        WorkspaceBackupOutcome.applied => 'Workspace backup merged',
        WorkspaceBackupOutcome.unchanged => 'Nothing new to merge',
        WorkspaceBackupOutcome.failed => null,
      };
      if (message != null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message)));
      }
      return;
    }
    final restoredSuccessfully = await _performProtectedWorkspaceChange(
      () => _workspace.replaceWorkspace(
        imported.copyWith(isInitialized: true),
        captureBeforeReplace: true,
      ),
    );
    if (restoredSuccessfully && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Workspace backup restored')),
      );
    }
  }

  /// Opens the local backup rotation and restores or saves the chosen
  /// snapshot.
  Future<void> _showLocalBackups() async {
    final backups = await LocalBackupService.list();
    if (!mounted) return;
    final selection = await showLocalBackupsSheet(context, backups);
    if (selection == null || !mounted) return;
    final imported = await LocalBackupService.read(selection.backup);
    if (!mounted) return;
    if (imported == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('That local backup could not be read.')),
      );
      return;
    }
    if (selection.action == LocalBackupAction.export) {
      await _saveLocalBackupCopy(selection.backup, imported);
      return;
    }
    await _applyRestore(imported);
  }

  /// Cloud backups use the same validated snapshot and restore/merge flow
  /// as local JSON backups. Never overwrite current work without confirmation.
  Future<void> _showGoogleDriveBackups() async {
    final selected = await showGoogleDriveBackupsSheet(
      context,
      store: _driveBackupService,
      onUpload: () async {
        await _workspace.flushPersistence();
        await _driveBackupService.upload(_workspace.workspaceSnapshot());
      },
    );
    if (!mounted || selected == null) return;
    try {
      final imported = await _driveBackupService.download(selected);
      if (!mounted) return;
      await _applyRestore(imported);
    } on FormatException catch (error) {
      debugPrint('Invalid Google Drive backup: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('That cloud backup is invalid.')),
        );
      }
    } catch (error) {
      debugPrint('Unable to download Google Drive backup: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Cloud backup could not be loaded.')),
        );
      }
    }
  }

  /// Saves a local snapshot to a user-chosen file outside the app so the
  /// copy survives uninstalling.
  Future<void> _saveLocalBackupCopy(
    LocalBackup backup,
    WorkspaceSnapshot snapshot,
  ) async {
    try {
      final stamp = backup.fileName
          .replaceFirst('backup-', '')
          .replaceFirst('.json', '');
      final saved = await WorkspaceBackup.saveToDevice(
        snapshot,
        fileName: 'grove_$stamp.json',
      );
      if (!mounted || !saved) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Backup copy saved')));
    } catch (error) {
      debugPrint('Unable to save local backup copy: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Backup copy could not be saved.')),
        );
      }
    }
  }

  Future<void> _clearWorkspace() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const Text('Clear workspace?'),
        content: const Text(
          'Remove all entries and projects and reset settings on this device. '
          'Grove must save a local safety backup first.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).grove.danger,
              foregroundColor: Theme.of(context).grove.onDanger,
            ),
            child: const Text('Clear all data'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final cleared = await _performProtectedWorkspaceChange(
      _workspace.clearWorkspace,
    );
    if (cleared && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Workspace cleared')));
    }
  }

  Future<bool> _performProtectedWorkspaceChange(
    Future<bool> Function() change,
  ) async {
    try {
      final changed = await change();
      if (changed && mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
      }
      return changed;
    } on WorkspaceSafetyBackupException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
      return false;
    }
  }

  void _removeEntry(WorkEntry entry) {
    final removedIndex = _workspace.removeEntry(entry);
    if (removedIndex == null) return;
    HapticFeedback.mediumImpact();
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

  // A pushed page outlives the Settings tab during a restore or reset. Build
  // it from the live workspace so project totals and CSV exports stay current.
  void _openSettingsPage(Widget Function() page) {
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        transitionDuration: Motion.duration(context),
        reverseTransitionDuration: Motion.duration(context),
        transitionsBuilder: (_, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
        pageBuilder: (_, _, _) => ListenableBuilder(
          listenable: _workspace,
          builder: (context, _) {
            if (_workspace.loadError != null) {
              return Scaffold(
                appBar: AppBar(),
                body: Center(child: Text(_workspace.loadError!)),
              );
            }
            if (_workspace.isLoading) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }
            return page();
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

  // The fade-through slide must not paint into the dock's outer margins.
  Widget _slideTabs({required Widget child}) => ClipRect(
    child: SlideTransition(position: _tabSlide, child: child),
  );

  Widget _buildMiniTimer({required bool useRail}) {
    if (!_workspace.hasTimerActive || (useRail && _selectedIndex == 0)) {
      return const SizedBox(width: double.infinity);
    }

    final player = TimerMiniPlayer(
      workspace: _workspace,
      onLogSession: _logLiveSession,
      onOpenFocus: _openFocus,
    );
    if (!useRail) {
      return SafeArea(top: false, bottom: false, child: player);
    }

    return SafeArea(
      top: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: player,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _workspace,
      builder: (context, _) {
        if (_workspace.isLoading) {
          return const Scaffold(body: SafeArea(child: HomeLoadingState()));
        }

        if (_workspace.loadError != null) {
          return Scaffold(
            body: SafeArea(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: EmptyState(
                    icon: Icons.cloud_off_rounded,
                    title: _workspace.loadError!,
                    action: FilledButton(
                      onPressed: _workspace.retryLoad,
                      child: const Text('Try again'),
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        if (_workspace.needsWorkspaceSetup) {
          return Scaffold(
            body: SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  child: EmptyState(
                    icon: Icons.spa_rounded,
                    title: 'A calmer way to see\nwhere your time goes',
                    body:
                        'Log work in seconds\nTrack focus sessions live\nSee weekly patterns',
                    secondaryAction: TextButton(
                      onPressed: _restoreBackup,
                      child: const Text('Restore from a backup'),
                    ),
                    action: FilledButton(
                      onPressed: () => _workspace.replaceWorkspace(
                        const WorkspaceSnapshot(
                          entries: [],
                          projects: [],
                          weekStartsMonday: true,
                          remindersEnabled: false,
                          isInitialized: true,
                        ),
                      ),
                      child: const Text('Start your workspace'),
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        final useRail = MediaQuery.sizeOf(context).width >= 600;
        final miniTimer = _buildMiniTimer(useRail: useRail);

        // The phone dock has no Settings tab, so Back returns to Today.
        return PopScope(
          canPop: useRail || _selectedIndex != 3,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) unawaited(_selectTab(0));
          },
          child: Scaffold(
            // Reserve the measured dock and player once. Scaffold removes their
            // bottom safe inset from the tabs, leaving only the content gutters.
            body: Row(
              children: [
                if (useRail)
                  _SideNavigation(
                    onLog: _logWork,
                    selectedIndex: _selectedIndex,
                    onDestinationSelected: (index) =>
                        unawaited(_selectTab(index)),
                  ),
                Expanded(
                  child: FadeTransition(
                    opacity: _tabOpacity,
                    child: _slideTabs(
                      child: IndexedStack(
                        index: _selectedIndex,
                        children: [
                          HomeScreen(
                            key: _homeKey,
                            workspace: _workspace,
                            usesSharedTimerPlayer: !useRail,
                            entries: _workspace.entries,
                            projects: _workspace.projects,
                            weekStartsMonday: _workspace.weekStartsMonday,
                            weeklyGoalHours: _workspace.weeklyGoalHours,
                            onAddEntry: _workspace.addEntry,
                            onEditEntry: _workspace.updateEntry,
                            onOpenSettings: useRail
                                ? null
                                : () => unawaited(_selectTab(3)),
                            onOpenInsights: _openInsights,
                            onDeleteEntry: _removeEntry,
                          ),
                          TimelineScreen(
                            key: _timelineKey,
                            entries: _workspace.entries,
                            projects: _workspace.projects,
                            weekStartsMonday: _workspace.weekStartsMonday,
                            queryEntries: _workspace.queryEntries,
                            onAddEntry: _workspace.addEntry,
                            onEditEntry: _workspace.updateEntry,
                            onDeleteEntry: _removeEntry,
                          ),
                          InsightsScreen(
                            key: _insightsKey,
                            entries: _workspace.entries,
                            weekStartsMonday: _workspace.weekStartsMonday,
                            weeklyGoalHours: _workspace.weeklyGoalHours,
                            queryEntries: _workspace.queryEntries,
                            onOpenTimelineFiltered: _openTimelineFiltered,
                          ),
                          SettingsScreen(
                            projectCount: _workspace.projects.length,
                            onOpenProjects: () => _openSettingsPage(
                              () => ProjectsPage(
                                entries: _workspace.entries,
                                projects: _workspace.projects,
                                onAddProject: _addProject,
                                onRenameProject: _renameProject,
                                onDeleteProject: _deleteProject,
                              ),
                            ),
                            onOpenDataBackup: () => _openSettingsPage(
                              () => DataBackupPage(
                                entries: _workspace.entries,
                                onBackupWorkspace: () =>
                                    _backupWorkspace(share: false),
                                onShareBackup: () =>
                                    _backupWorkspace(share: true),
                                onRestoreBackup: _restoreBackup,
                                onOpenLocalBackups: _showLocalBackups,
                                onOpenGoogleDriveBackups:
                                    _showGoogleDriveBackups,
                                onClearWorkspace: _clearWorkspace,
                              ),
                            ),
                            weekStartsMonday: _workspace.weekStartsMonday,
                            remindersEnabled: _workspace.remindersEnabled,
                            reminderHour: _workspace.reminderHour,
                            reminderMinute: _workspace.reminderMinute,
                            themeMode: _workspace.themeMode,
                            weeklyGoalHours: _workspace.weeklyGoalHours,
                            onWeekStartChanged: _workspace.changeWeekStart,
                            onRemindersChanged: _workspace.changeReminders,
                            onReminderTimeChanged:
                                _workspace.changeReminderTime,
                            onThemeModeChanged: _workspace.changeThemeMode,
                            onWeeklyGoalHoursChanged:
                                _workspace.changeWeeklyGoalHours,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            bottomNavigationBar: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (MediaQuery.disableAnimationsOf(context))
                  miniTimer
                else
                  AnimatedSize(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.topCenter,
                    child: miniTimer,
                  ),
                if (!useRail)
                  GroveNavBar(
                    selectedIndex: _selectedIndex,
                    onLog: _logWork,
                    onLogLongPress: _logOptions,
                    onSelect: (index) => unawaited(_selectTab(index)),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SideNavigation extends StatelessWidget {
  const _SideNavigation({
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.onLog,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final VoidCallback onLog;

  @override
  Widget build(BuildContext context) {
    final extended = MediaQuery.sizeOf(context).width >= 900;
    final theme = Theme.of(context);
    final g = theme.grove;
    final railTheme = theme.navigationRailTheme;
    final labelFont = theme.textTheme.labelMedium?.fontFamily;

    return SafeArea(
      child: SizedBox(
        width: extended ? 220 : 86,
        child: GroveNavigationChrome(
          shape: Border(right: BorderSide(color: g.hairline)),
          child: NavigationRail(
            backgroundColor: Colors.transparent,
            scrollable: true,
            useIndicator: true,
            extended: extended,
            minWidth: 86,
            minExtendedWidth: 220,
            selectedIndex: selectedIndex,
            onDestinationSelected: onDestinationSelected,
            labelType: extended ? null : NavigationRailLabelType.all,
            selectedLabelTextStyle: railTheme.selectedLabelTextStyle?.copyWith(
              fontFamily: labelFont,
            ),
            unselectedLabelTextStyle: railTheme.unselectedLabelTextStyle
                ?.copyWith(fontFamily: labelFont),
            leading: Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 28),
              child: Column(
                children: [
                  _RailBrand(extended: extended),
                  const SizedBox(height: 20),
                  if (extended)
                    FilledButton.icon(
                      key: const ValueKey('log-work-button'),
                      onPressed: onLog,
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Log work'),
                    )
                  else
                    IconButton.filled(
                      key: const ValueKey('log-work-button'),
                      onPressed: onLog,
                      tooltip: 'Log work',
                      icon: const Icon(Icons.add_rounded),
                    ),
                ],
              ),
            ),
            destinations: const [
              NavigationRailDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home_rounded),
                label: Text('Today'),
              ),
              NavigationRailDestination(
                icon: Icon(Icons.format_list_bulleted_outlined),
                selectedIcon: Icon(Icons.format_list_bulleted_rounded),
                label: Text('Timeline'),
              ),
              NavigationRailDestination(
                icon: Icon(Icons.bar_chart_outlined),
                selectedIcon: Icon(Icons.bar_chart_rounded),
                label: Text('Insights'),
              ),
              NavigationRailDestination(
                icon: Icon(Icons.settings_outlined),
                selectedIcon: Icon(Icons.settings_rounded),
                label: Text('Settings'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RailBrand extends StatelessWidget {
  const _RailBrand({required this.extended});

  final bool extended;

  @override
  Widget build(BuildContext context) =>
      LedgerWordmark(fontSize: 22, markOnly: !extended);
}
