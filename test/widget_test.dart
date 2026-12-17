import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'package:grove/data/grove_repository.dart';
import 'package:grove/models/work_entry.dart';
import 'package:grove/main.dart';
import 'package:grove/screens/insights_screen.dart';
import 'package:grove/screens/timeline_screen.dart';
import 'package:grove/services/live_timer_store.dart';
import 'package:grove/services/notification_service.dart';
import 'package:grove/widgets/ui/grove_sliver_header.dart';

class _FakeGroveRepository implements GroveRepository {
  _FakeGroveRepository({this.snapshot});

  WorkspaceSnapshot? snapshot;
  int saveWorkspaceCalls = 0;

  @override
  Future<WorkspaceSnapshot> load() async =>
      snapshot ?? const WorkspaceSnapshot();

  @override
  Future<void> saveWorkspace(WorkspaceSnapshot nextSnapshot) async {
    saveWorkspaceCalls++;
    snapshot = nextSnapshot;
  }

  @override
  Future<void> clear() async {
    snapshot = const WorkspaceSnapshot();
  }
}

WorkEntry _entry({
  required String id,
  required String title,
  String project = 'Grove',
  int daysAgo = 0,
}) {
  final now = DateTime.now();
  return WorkEntry(
    id: id,
    title: title,
    project: project,
    duration: const Duration(hours: 1),
    date: DateTime(now.year, now.month, now.day - daysAgo, 9),
    category: 'Build',
  );
}

void main() {
  test('round trips a work entry through JSON', () {
    final original = WorkEntry(
      id: 'entry-1',
      title: 'Review release notes',
      project: 'Grove',
      duration: const Duration(minutes: 35),
      date: DateTime(2026, 8, 11, 23, 45),
      category: 'Other',
      note: 'Capture the final testing notes.',
    );

    final restored = WorkEntry.fromJson(original.toJson());

    expect(restored.id, original.id);
    expect(restored.title, original.title);
    expect(restored.duration, original.duration);
    expect(restored.date, DateTime(2026, 8, 11));
    expect(restored.category, original.category);
    expect(restored.note, original.note);
  });

  test('rejects invalid persisted work entries', () {
    expect(
      () => WorkEntry.fromJson({
        'id': 'bad',
        'title': 'Missing duration',
        'project': 'Grove',
        'durationMinutes': 0,
        'date': '2026-08-11T00:00:00.000',
        'category': 'Build',
      }),
      throwsFormatException,
    );
  });

  test('round trips a workspace snapshot', () {
    final snapshot = WorkspaceSnapshot(
      entries: [
        WorkEntry(
          id: 'entry-1',
          title: 'Ship the build',
          project: 'Grove',
          duration: const Duration(hours: 2),
          date: DateTime(2026, 8, 11),
          category: 'Build',
        ),
      ],
      projects: ['Grove'],
      weekStartsMonday: false,
      remindersEnabled: true,
    );

    final restored = WorkspaceSnapshot.fromJson(snapshot.toJson());

    expect(restored.entries?.single.title, 'Ship the build');
    expect(restored.projects, ['Grove']);
    expect(restored.weekStartsMonday, isFalse);
    expect(restored.remindersEnabled, isTrue);
  });

  test('rejects an invalid workspace snapshot', () {
    expect(
      () => WorkspaceSnapshot.fromJson({
        'version': 6,
        'initialized': true,
        'entries': [],
        'projects': ['Grove'],
        'weekStartsMonday': 'not-a-bool',
        'remindersEnabled': false,
      }),
      throwsFormatException,
    );
  });

  testWidgets('shows the work dashboard', (tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = _FakeGroveRepository(
      snapshot: WorkspaceSnapshot(
        entries: [_entry(id: 'saved-1', title: 'Shipped the build')],
        projects: ['Grove'],
        isInitialized: true,
      ),
    );
    await tester.pumpWidget(GroveApp(repository: repository));
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byType(LedgerWordmark),
        matching: find.text('Grove'),
      ),
      findsOneWidget,
    );
    expect(find.text('Shipped the build'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('log-work-button')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byKey(const ValueKey('log-work-button')), findsOneWidget);
  });

  testWidgets('shows entry notes in the log list', (tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final entry = WorkEntry(
      id: 'noted-entry',
      title: 'Fixed checkout edge case',
      project: 'Grove',
      duration: const Duration(minutes: 45),
      date: DateTime.now(),
      category: 'Build',
      note: 'Refund path was throwing for guest carts.',
    );
    final repository = _FakeGroveRepository(
      snapshot: WorkspaceSnapshot(
        entries: [entry],
        projects: ['Grove'],
        isInitialized: true,
      ),
    );
    await tester.pumpWidget(GroveApp(repository: repository));
    await tester.pumpAndSettle();

    expect(
      find.text('Refund path was throwing for guest carts.'),
      findsOneWidget,
    );
  });

  testWidgets('can move between the dashboard and timeline', (tester) async {
    await tester.pumpWidget(const GroveApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.format_list_bulleted_outlined));
    await tester.pumpAndSettle();

    expect(find.byType(TimelineScreen), findsOneWidget);
    expect(find.text('Search entries'), findsOneWidget);
  });

  testWidgets('can delete an entry and undo the deletion', (tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final entry = _entry(id: 'saved-1', title: 'Shipped the build');
    final repository = _FakeGroveRepository(
      snapshot: WorkspaceSnapshot(
        entries: [entry],
        projects: ['Grove'],
        isInitialized: true,
      ),
    );
    await tester.pumpWidget(GroveApp(repository: repository));
    await tester.pumpAndSettle();

    final entryTile = find.byKey(const ValueKey('home-entry-saved-1'));
    expect(entryTile, findsOneWidget);
    final actionButton = find.descendant(
      of: entryTile,
      matching: find.byType(PopupMenuButton<String>),
    );
    await tester.ensureVisible(actionButton);
    await tester.tap(actionButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete entry'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(entryTile, findsNothing);
    expect(find.text('Undo'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('home-entry-saved-1')), findsOneWidget);
    expect(repository.snapshot!.entries!.single.title, 'Shipped the build');
  });

  testWidgets('loads a saved workspace and persists entry changes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final savedEntry = WorkEntry(
      id: 'saved-entry',
      title: 'Recovered from storage',
      project: 'Client work',
      duration: const Duration(minutes: 50),
      date: DateTime(2026, 8, 11, 9),
      category: 'Meetings',
    );
    final repository = _FakeGroveRepository(
      snapshot: WorkspaceSnapshot(
        entries: [savedEntry],
        weekStartsMonday: false,
        remindersEnabled: true,
        isInitialized: true,
      ),
    );

    await tester.pumpWidget(GroveApp(repository: repository));
    await tester.pumpAndSettle();

    expect(find.text('Recovered from storage'), findsOneWidget);

    final entryTile = find.byKey(const ValueKey('home-entry-saved-entry'));
    final actionButton = find.descendant(
      of: entryTile,
      matching: find.byType(PopupMenuButton<String>),
    );
    await tester.ensureVisible(actionButton);
    await tester.tap(actionButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete entry'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(repository.saveWorkspaceCalls, 1);
    expect(find.text('Recovered from storage'), findsNothing);
  });

  testWidgets('can edit an existing entry', (tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final entry = _entry(id: 'saved-1', title: 'Polished onboarding flow');
    final repository = _FakeGroveRepository(
      snapshot: WorkspaceSnapshot(
        entries: [entry],
        projects: ['Grove'],
        isInitialized: true,
      ),
    );
    await tester.pumpWidget(GroveApp(repository: repository));
    await tester.pumpAndSettle();

    final entryTile = find.byKey(const ValueKey('home-entry-saved-1'));
    final actionButton = find.descendant(
      of: entryTile,
      matching: find.byType(PopupMenuButton<String>),
    );
    await tester.ensureVisible(actionButton);
    await tester.tap(actionButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit entry'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Polished onboarding flow'),
      'Reworked onboarding flow',
    );
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();

    expect(find.text('Reworked onboarding flow'), findsOneWidget);
    expect(find.text('Polished onboarding flow'), findsNothing);
  });

  testWidgets('can search timeline entries', (tester) async {
    final repository = _FakeGroveRepository(
      snapshot: WorkspaceSnapshot(
        entries: [
          _entry(id: 'saved-1', title: 'Polished onboarding flow'),
          _entry(id: 'saved-2', title: 'Sprint planning'),
        ],
        projects: ['Grove'],
        isInitialized: true,
      ),
    );
    await tester.pumpWidget(GroveApp(repository: repository));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.format_list_bulleted_outlined));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('timeline-search')),
      'onboarding',
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('timeline-entry-saved-1')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('timeline-entry-saved-2')), findsNothing);
  });

  testWidgets('can add a project from settings', (tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final repository = _FakeGroveRepository(
      snapshot: WorkspaceSnapshot(
        entries: [],
        projects: [],
        isInitialized: true,
      ),
    );
    await tester.pumpWidget(GroveApp(repository: repository));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Projects'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Projects').hitTestable());
    await tester.pumpAndSettle();
    final addProjectTile = find.ancestor(
      of: find.text('Add project'),
      matching: find.byType(ListTile),
    );
    await tester.scrollUntilVisible(
      addProjectTile,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(addProjectTile);
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Client work');
    await tester.tap(find.widgetWithText(FilledButton, 'Add project'));
    await tester.pumpAndSettle();

    expect(find.text('Client work'), findsOneWidget);
    expect(repository.saveWorkspaceCalls, 1);
    expect(repository.snapshot?.projects, contains('Client work'));
  });

  testWidgets('can duplicate / log again today an existing entry', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final entry = _entry(id: 'orig-1', title: 'Code review task');
    final repository = _FakeGroveRepository(
      snapshot: WorkspaceSnapshot(
        entries: [entry],
        projects: ['Grove'],
        isInitialized: true,
      ),
    );
    await tester.pumpWidget(GroveApp(repository: repository));
    await tester.pumpAndSettle();

    final entryTile = find.byKey(const ValueKey('home-entry-orig-1'));
    final actionButton = find.descendant(
      of: entryTile,
      matching: find.byType(PopupMenuButton<String>),
    );
    await tester.ensureVisible(actionButton);
    await tester.tap(actionButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Log again today'));
    await tester.pumpAndSettle();

    expect(find.text('Save entry'), findsOneWidget);
    await tester.tap(find.text('Save entry'));
    await tester.pumpAndSettle();

    expect(repository.saveWorkspaceCalls, 1);
    expect(repository.snapshot?.entries?.length, 2);
  });

  testWidgets('can use live focus timer and log the session', (tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    addTearDown(() => SharedPreferencesAsyncPlatform.instance = null);

    final repository = _FakeGroveRepository(
      snapshot: const WorkspaceSnapshot(
        entries: [],
        projects: ['Grove'],
        isInitialized: true,
      ),
    );
    await tester.pumpWidget(GroveApp(repository: repository));
    await tester.pumpAndSettle();

    expect(find.text('Live Tracker'), findsOneWidget);
    await tester.tap(find.text('Live Tracker'));
    await tester.pumpAndSettle();

    expect(find.text('Start Timer'), findsOneWidget);
    await tester.tap(find.text('Start Timer'));
    await tester.pump(const Duration(seconds: 2));

    expect(find.text('Pause'), findsOneWidget);
    await tester.tap(find.text('Pause'));
    await tester.pumpAndSettle();

    expect(find.text('Log'), findsOneWidget);
    await tester.tap(find.text('Log'));
    await tester.pumpAndSettle();

    expect(find.text('Save entry'), findsOneWidget);
    await tester.tap(find.text('Save entry'));
    await tester.pumpAndSettle();

    expect(repository.saveWorkspaceCalls, 1);
    expect(repository.snapshot?.entries?.length, 1);
  });

  testWidgets('shows weekly goal progress and allows toggle in insights', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final repository = _FakeGroveRepository(
      snapshot: WorkspaceSnapshot(
        entries: [_entry(id: 'e1', title: 'Task 1')],
        projects: ['Grove'],
        weeklyGoalHours: 40,
        isInitialized: true,
      ),
    );
    await tester.pumpWidget(GroveApp(repository: repository));
    await tester.pumpAndSettle();

    expect(find.text('Weekly Goal'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.bar_chart_outlined));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Category'),
      300,
      scrollable: find
          .descendant(
            of: find.byType(InsightsScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.text('Category'), findsOneWidget);
    expect(find.text('Project'), findsOneWidget);

    await tester.tap(find.text('Project'));
    await tester.pumpAndSettle();

    expect(find.text('Grove'), findsWidgets);
  });

  testWidgets('opens the activity heatmap from insights', (tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final repository = _FakeGroveRepository(
      snapshot: WorkspaceSnapshot(
        entries: [_entry(id: 'e1', title: 'Task 1')],
        projects: ['Grove'],
        isInitialized: true,
      ),
    );
    await tester.pumpWidget(GroveApp(repository: repository));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.bar_chart_outlined));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Activity heatmap'),
      300,
      scrollable: find
          .descendant(
            of: find.byType(InsightsScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.ensureVisible(find.text('Activity heatmap'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Activity heatmap'));
    await tester.pumpAndSettle();

    expect(find.text('Activity'), findsOneWidget);
    expect(find.textContaining('in the last 12 weeks'), findsOneWidget);
  });

  testWidgets('can log work from dashboard button and save entry', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final repository = _FakeGroveRepository(
      snapshot: const WorkspaceSnapshot(
        entries: [],
        projects: ['Grove'],
        isInitialized: true,
      ),
    );
    await tester.pumpWidget(GroveApp(repository: repository));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('log-work-button')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('log-work-button')));
    await tester.pumpAndSettle();

    expect(find.text('Save entry'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'e.g. Fixed checkout edge case'),
      'Implemented new feature',
    );
    await tester.tap(find.text('Save entry'));
    await tester.pumpAndSettle();

    expect(find.text('Implemented new feature'), findsOneWidget);
    expect(repository.saveWorkspaceCalls, 1);
    expect(repository.snapshot?.entries?.length, 1);
    expect(repository.snapshot?.entries?.first.id.isNotEmpty, isTrue);
    expect(
      repository.snapshot?.entries?.first.title,
      'Implemented new feature',
    );
  });

  testWidgets('can log work using quick preset and save entry', (tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final repository = _FakeGroveRepository(
      snapshot: WorkspaceSnapshot(
        entries: [_entry(id: 'previous', title: 'Daily standup', daysAgo: 1)],
        projects: ['Grove'],
        isInitialized: true,
      ),
    );
    await tester.pumpWidget(GroveApp(repository: repository));
    await tester.pumpAndSettle();

    final presetFinder = find.text('+ Daily standup');
    expect(presetFinder, findsOneWidget);
    await tester.tap(presetFinder);
    await tester.pumpAndSettle();

    expect(repository.saveWorkspaceCalls, 1);
    expect(repository.snapshot?.entries?.length, 2);
    expect(repository.snapshot?.entries?.first.title, 'Daily standup');
  });

  testWidgets('restores the live timer across app restarts', (tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    addTearDown(() => SharedPreferencesAsyncPlatform.instance = null);

    final repository = _FakeGroveRepository(
      snapshot: const WorkspaceSnapshot(
        entries: [],
        projects: ['Grove'],
        isInitialized: true,
      ),
    );
    await tester.pumpWidget(GroveApp(repository: repository));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Live Tracker'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start Timer'));
    await tester.pump(const Duration(seconds: 2));

    expect(find.text('Tracking active session...'), findsOneWidget);

    // Simulate the process being killed and the app opened again.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pumpWidget(GroveApp(repository: repository));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Tracking active session...'), findsOneWidget);

    // Pausing is persisted too, so the session returns paused.
    await tester.tap(find.text('Pause'));
    await tester.pump();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pumpWidget(GroveApp(repository: repository));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Session paused'), findsOneWidget);
    expect(find.text('Resume'), findsOneWidget);
  });

  testWidgets('browses the month calendar and opens a filtered day', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final repository = _FakeGroveRepository(
      snapshot: WorkspaceSnapshot(
        entries: [_entry(id: 'month-1', title: 'Calendar entry')],
        projects: ['Grove'],
        isInitialized: true,
      ),
    );
    await tester.pumpWidget(GroveApp(repository: repository));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.bar_chart_outlined));
    await tester.pumpAndSettle();

    expect(find.text('Month view'), findsOneWidget);
    expect(find.text('${monthName(now.month)} ${now.year}'), findsOneWidget);
    expect(find.text('1 active day · 1h'), findsOneWidget);

    // Browsing to the previous month updates the summary.
    await tester.tap(find.byTooltip('Previous month'));
    await tester.pumpAndSettle();
    final previousMonth = DateTime(now.year, now.month - 1, 1);
    expect(
      find.text('${monthName(previousMonth.month)} ${previousMonth.year}'),
      findsOneWidget,
    );
    expect(find.text('No entries this month yet'), findsOneWidget);

    // Returning and tapping a day with entries filters the timeline.
    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();
    final todayKey = ValueKey(
      'month-day-${today.year}-${today.month}-${today.day}',
    );
    await tester.ensureVisible(find.byKey(todayKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(todayKey));
    await tester.pumpAndSettle();

    expect(find.text('Calendar entry'), findsOneWidget);
    expect(find.byIcon(Icons.filter_alt_off_outlined), findsOneWidget);
  });

  testWidgets('offers local backups in settings', (tester) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      GroveApp(
        repository: _FakeGroveRepository(
          snapshot: const WorkspaceSnapshot(
            entries: [],
            projects: ['Grove'],
            isInitialized: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Data & backup'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Data & backup').hitTestable());
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Local backups'),
      300,
      scrollable: find.byType(Scrollable).first,
    );

    expect(find.text('Local backups'), findsOneWidget);
    expect(find.textContaining('Up to 5'), findsOneWidget);
  });

  testWidgets('handles actions from the timer notification', (tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    addTearDown(() => SharedPreferencesAsyncPlatform.instance = null);

    final repository = _FakeGroveRepository(
      snapshot: const WorkspaceSnapshot(
        entries: [],
        projects: ['Grove'],
        isInitialized: true,
      ),
    );
    await tester.pumpWidget(GroveApp(repository: repository));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Live Tracker'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start Timer'));
    await tester.pump(const Duration(seconds: 1));

    final running = (await LiveTimerStore.read())!;
    final pause = LiveTimerNotificationAction(
      actionId: NotificationService.pauseActionId,
      sessionId: running.sessionId!,
      revision: running.revision,
    );
    NotificationService.onAction!(pause);
    await tester.pump();
    expect(find.text('Resume'), findsOneWidget);

    final paused = (await LiveTimerStore.read())!;
    NotificationService.onAction!(
      LiveTimerNotificationAction(
        actionId: NotificationService.resumeActionId,
        sessionId: paused.sessionId!,
        revision: paused.revision,
      ),
    );
    await tester.pump();
    expect(find.text('Pause'), findsOneWidget);

    NotificationService.onAction!(pause);
    await tester.pump();
    expect(
      find.text('Pause'),
      findsOneWidget,
      reason: 'old Pause cannot stop a resumed timer',
    );

    // Leave the timer paused so no ticker keeps running after the test.
    await tester.tap(find.text('Pause'));
    await tester.pump();
  });
}
