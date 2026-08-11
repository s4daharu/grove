import 'package:flutter/material.dart';

import '../data/work_tracker_repository.dart';
import '../models/active_work_session.dart';
import '../models/work_entry.dart';
import '../theme/app_theme.dart';
import 'home_screen.dart';
import 'insights_screen.dart';
import 'settings_screen.dart';
import 'timeline_screen.dart';

class AppShell extends StatefulWidget {
  const AppShell({this.repository, super.key});

  final WorkTrackerRepository? repository;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  late List<WorkEntry> _entries;
  late List<String> _projects;
  ActiveWorkSession? _activeSession;
  late final WorkTrackerRepository _repository;
  Future<void> _persistenceQueue = Future<void>.value();
  bool _isLoading = true;
  String? _loadError;
  int _selectedIndex = 0;
  int _weeklyGoalHours = 40;
  bool _weekStartsMonday = true;
  bool _remindersEnabled = false;

  @override
  void initState() {
    super.initState();
    _entries = _seedEntries();
    _projects = _seedProjects();
    _repository = widget.repository ?? InMemoryWorkTrackerRepository();
    _loadWorkspace();
  }

  Future<void> _loadWorkspace() async {
    try {
      final snapshot = await _repository.load();
      if (!mounted) return;

      setState(() {
        if (snapshot.entries != null) _entries = snapshot.entries!;
        final savedProjects = snapshot.projects == null
            ? <String>[]
            : _normalizeProjects(snapshot.projects!);
        _projects = savedProjects.isEmpty
            ? _projectsFromEntries(_entries)
            : savedProjects;
        _weeklyGoalHours = _validWeeklyGoal(snapshot.weeklyGoalHours);
        _weekStartsMonday = snapshot.weekStartsMonday;
        _remindersEnabled = snapshot.remindersEnabled;
        _activeSession = snapshot.activeSession;
        _loadError = null;
      });
    } catch (error) {
      debugPrint('Unable to load saved workspace: $error');
      if (mounted) {
        setState(() => _loadError = 'Saved workspace could not be loaded.');
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _restoreSampleWorkspace() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });

    final snapshot = WorkspaceSnapshot(
      entries: _seedEntries(),
      projects: _seedProjects(),
      activeSession: null,
      weeklyGoalHours: 40,
      weekStartsMonday: true,
      remindersEnabled: false,
    );

    try {
      await _repository.clear();
      await _repository.saveWorkspace(snapshot);
      if (!mounted) return;
      setState(() {
        _entries = snapshot.entries!;
        _projects = snapshot.projects!;
        _weeklyGoalHours = snapshot.weeklyGoalHours;
        _weekStartsMonday = snapshot.weekStartsMonday;
        _remindersEnabled = snapshot.remindersEnabled;
        _activeSession = snapshot.activeSession;
      });
    } catch (error) {
      debugPrint('Unable to restore sample workspace: $error');
      if (mounted) {
        setState(() => _loadError = 'Local data could not be reset.');
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _addEntry(WorkEntry entry) {
    final project = _canonicalProject(entry.project);
    final normalizedEntry = entry.copyWith(project: project);
    final projects = _withProject(_projects, project);
    setState(() {
      _entries = [normalizedEntry, ..._entries];
      _projects = projects;
      _selectedIndex = 0;
    });
    _saveWorkspace();
  }

  void _updateEntry(WorkEntry updatedEntry) {
    final index = _entries.indexWhere((entry) => entry.id == updatedEntry.id);
    if (index == -1) return;

    final project = _canonicalProject(updatedEntry.project);
    final normalizedEntry = updatedEntry.copyWith(project: project);
    final projects = _withProject(_projects, project);
    setState(() {
      _entries = [..._entries]..[index] = normalizedEntry;
      _projects = projects;
    });
    _saveWorkspace();
  }

  void _openTimeline() {
    setState(() => _selectedIndex = 1);
  }

  void _removeEntry(WorkEntry entry) {
    final removedIndex = _entries.indexWhere((item) => item.id == entry.id);
    if (removedIndex == -1) return;

    setState(() {
      _entries = [..._entries]..removeAt(removedIndex);
    });
    _saveWorkspace();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Removed "${entry.title}"'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () {
              if (!mounted) return;
              setState(() {
                final insertAt = removedIndex > _entries.length
                    ? _entries.length
                    : removedIndex;
                _entries = [..._entries]..insert(insertAt, entry);
              });
              _saveWorkspace();
            },
          ),
        ),
      );
  }

  void _changeWeeklyGoal(int hours) {
    setState(() => _weeklyGoalHours = hours);
    _saveWorkspace();
  }

  void _changeWeekStart(bool startsMonday) {
    setState(() => _weekStartsMonday = startsMonday);
    _saveWorkspace();
  }

  void _changeReminders(bool enabled) {
    setState(() => _remindersEnabled = enabled);
    _saveWorkspace();
  }

  void _startTimer(TimerStartRequest request) {
    if (_activeSession != null) return;

    final project = _canonicalProject(request.project);
    final projects = _withProject(_projects, project);
    setState(() {
      _projects = projects;
      _activeSession = ActiveWorkSession(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        title: request.title.trim(),
        project: project,
        category: request.category,
        startedAt: DateTime.now(),
        elapsed: Duration.zero,
        resumedAt: DateTime.now(),
      );
    });
    _saveWorkspace();
  }

  void _pauseTimer() {
    final session = _activeSession;
    if (session == null) return;
    setState(() => _activeSession = session.pause(DateTime.now()));
    _saveWorkspace();
  }

  void _resumeTimer() {
    final session = _activeSession;
    if (session == null || session.isRunning) return;
    setState(() => _activeSession = session.resume(DateTime.now()));
    _saveWorkspace();
  }

  void _discardTimer() {
    if (_activeSession == null) return;
    setState(() => _activeSession = null);
    _saveWorkspace();
  }

  void _adjustTimer(Duration duration) {
    final session = _activeSession;
    if (session == null) return;
    setState(
      () => _activeSession = session.adjustElapsed(duration, DateTime.now()),
    );
    _saveWorkspace();
  }

  void _finishTimer() {
    final session = _activeSession;
    if (session == null) return;
    final duration = session.elapsedAt(DateTime.now());
    if (duration.inSeconds < 60) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Log at least one minute of work')),
      );
      return;
    }

    final entry = WorkEntry(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      title: session.title,
      project: session.project,
      duration: Duration(minutes: (duration.inSeconds / 60).round()),
      date: calendarDate(DateTime.now()),
      category: session.category,
    );
    setState(() {
      _entries = [entry, ..._entries];
      _activeSession = null;
      _selectedIndex = 0;
    });
    _saveWorkspace();
  }

  void _retryLoad() {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    _loadWorkspace();
  }

  void _addProject(String project) {
    final projects = _withProject(_projects, project);
    if (projects.length == _projects.length) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('That project already exists')),
      );
      return;
    }
    setState(() => _projects = projects);
    _saveWorkspace();
  }

  void _renameProject(String oldName, String newName) {
    final trimmedName = newName.trim();
    if (trimmedName.isEmpty ||
        _projects.any(
          (project) =>
              project.toLowerCase() == trimmedName.toLowerCase() &&
              project != oldName,
        )) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Choose a unique project name')),
      );
      return;
    }

    setState(() {
      _projects = _projects
          .map((project) => project == oldName ? trimmedName : project)
          .toList(growable: false);
      _entries = _entries
          .map(
            (entry) => entry.project == oldName
                ? entry.copyWith(project: trimmedName)
                : entry,
          )
          .toList(growable: false);
    });
    _saveWorkspace();
  }

  void _deleteProject(String project) {
    if (_projects.length <= 1) return;
    final hasEntries = _entries.any((entry) => entry.project == project);
    if (hasEntries) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Rename this project or move its entries before deleting it',
          ),
        ),
      );
      return;
    }
    setState(() {
      _projects = _projects
          .where((item) => item != project)
          .toList(growable: false);
    });
    _saveWorkspace();
  }

  void _saveWorkspace() {
    final snapshot = WorkspaceSnapshot(
      entries: List<WorkEntry>.unmodifiable(_entries),
      projects: List<String>.unmodifiable(_projects),
      activeSession: _activeSession,
      weeklyGoalHours: _weeklyGoalHours,
      weekStartsMonday: _weekStartsMonday,
      remindersEnabled: _remindersEnabled,
    );
    _queuePersistence(() => _repository.saveWorkspace(snapshot));
  }

  void _queuePersistence(Future<void> Function() operation) {
    _persistenceQueue = _persistenceQueue.then((_) async {
      try {
        await operation();
      } catch (error) {
        debugPrint('Unable to save workspace: $error');
        if (mounted) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              const SnackBar(
                content: Text('Your latest change could not be saved.'),
              ),
            );
        }
      }
    });
  }

  List<WorkEntry> _seedEntries() {
    final now = DateTime.now();
    DateTime at(int daysAgo, int hour, int minute) =>
        DateTime(now.year, now.month, now.day - daysAgo, hour, minute);

    return [
      WorkEntry(
        id: 'seed-1',
        title: 'Polished onboarding flow',
        project: 'Work Tracker',
        duration: const Duration(hours: 2, minutes: 15),
        date: at(0, 10, 30),
        category: 'Build',
        note: 'Simplified the first-run experience and tightened the copy.',
      ),
      WorkEntry(
        id: 'seed-2',
        title: 'Sprint planning',
        project: 'Product team',
        duration: const Duration(hours: 1),
        date: at(0, 9, 0),
        category: 'Planning',
      ),
      WorkEntry(
        id: 'seed-3',
        title: 'Mapped the data model',
        project: 'Work Tracker',
        duration: const Duration(hours: 3, minutes: 30),
        date: at(1, 14, 0),
        category: 'Build',
        note: 'Outlined entries, projects, and weekly summaries.',
      ),
      WorkEntry(
        id: 'seed-4',
        title: 'Design critique',
        project: 'Product team',
        duration: const Duration(minutes: 45),
        date: at(2, 11, 15),
        category: 'Meetings',
      ),
      WorkEntry(
        id: 'seed-5',
        title: 'Read about offline-first sync',
        project: 'Personal development',
        duration: const Duration(hours: 1, minutes: 20),
        date: at(3, 16, 30),
        category: 'Learning',
      ),
      WorkEntry(
        id: 'seed-6',
        title: 'Set up project foundations',
        project: 'Work Tracker',
        duration: const Duration(hours: 2, minutes: 40),
        date: at(5, 13, 0),
        category: 'Build',
      ),
    ];
  }

  List<String> _seedProjects() => const [
    'Work Tracker',
    'Product team',
    'Personal development',
  ];

  List<String> _projectsFromEntries(List<WorkEntry> entries) {
    return _normalizeProjects(entries.map((entry) => entry.project).toList());
  }

  List<String> _normalizeProjects(Iterable<String> projects) {
    final normalized = <String>[];
    final seen = <String>{};
    for (final project in projects) {
      final trimmed = project.trim();
      final key = trimmed.toLowerCase();
      if (trimmed.isEmpty || !seen.add(key)) continue;
      normalized.add(trimmed);
    }
    return normalized;
  }

  List<String> _withProject(List<String> projects, String project) {
    return _normalizeProjects([...projects, project]);
  }

  String _canonicalProject(String project) {
    final trimmed = project.trim();
    return _projects.firstWhere(
      (existing) => existing.toLowerCase() == trimmed.toLowerCase(),
      orElse: () => trimmed,
    );
  }

  int _validWeeklyGoal(int value) => value > 0 ? value : 40;

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: SafeArea(child: Center(child: CircularProgressIndicator())),
      );
    }

    if (_loadError != null) {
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
                    _loadError!,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _retryLoad,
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
                  entries: _entries,
                  projects: _projects,
                  weeklyGoalHours: _weeklyGoalHours,
                  weekStartsMonday: _weekStartsMonday,
                  onAddEntry: _addEntry,
                  onEditEntry: _updateEntry,
                  onOpenTimeline: _openTimeline,
                  onDeleteEntry: _removeEntry,
                  activeSession: _activeSession,
                  onStartTimer: _startTimer,
                  onPauseTimer: _pauseTimer,
                  onResumeTimer: _resumeTimer,
                  onFinishTimer: _finishTimer,
                  onDiscardTimer: _discardTimer,
                  onAdjustTimer: _adjustTimer,
                ),
                TimelineScreen(
                  entries: _entries,
                  projects: _projects,
                  onEditEntry: _updateEntry,
                  onDeleteEntry: _removeEntry,
                ),
                InsightsScreen(
                  entries: _entries,
                  weeklyGoalHours: _weeklyGoalHours,
                  weekStartsMonday: _weekStartsMonday,
                ),
                SettingsScreen(
                  entries: _entries,
                  projects: _projects,
                  weeklyGoalHours: _weeklyGoalHours,
                  weekStartsMonday: _weekStartsMonday,
                  remindersEnabled: _remindersEnabled,
                  onWeeklyGoalChanged: _changeWeeklyGoal,
                  onWeekStartChanged: _changeWeekStart,
                  onRemindersChanged: _changeReminders,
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
      await _restoreSampleWorkspace();
    }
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
      child: const Icon(Icons.timer_outlined, color: AppColors.coral),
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
