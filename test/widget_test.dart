import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:work_tracker/data/work_tracker_repository.dart';
import 'package:work_tracker/models/active_work_session.dart';
import 'package:work_tracker/models/work_entry.dart';
import 'package:work_tracker/main.dart';

class _FakeWorkTrackerRepository implements WorkTrackerRepository {
  _FakeWorkTrackerRepository({this.snapshot});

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

void main() {
  test('round trips a work entry through JSON', () {
    final original = WorkEntry(
      id: 'entry-1',
      title: 'Review release notes',
      project: 'Work Tracker',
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
        'project': 'Work Tracker',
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
          project: 'Work Tracker',
          duration: const Duration(hours: 2),
          date: DateTime(2026, 8, 11),
          category: 'Build',
        ),
      ],
      projects: ['Work Tracker'],
      weeklyGoalHours: 30,
      weekStartsMonday: false,
      remindersEnabled: true,
    );

    final restored = WorkspaceSnapshot.fromJson(snapshot.toJson());

    expect(restored.entries?.single.title, 'Ship the build');
    expect(restored.projects, ['Work Tracker']);
    expect(restored.weeklyGoalHours, 30);
    expect(restored.weekStartsMonday, isFalse);
    expect(restored.remindersEnabled, isTrue);
  });

  test('tracks, pauses, resumes, and serializes a timer session', () {
    final resumedAt = DateTime(2026, 8, 12, 10);
    final session = ActiveWorkSession(
      id: 'timer-1',
      title: 'Implement timer',
      project: 'Work Tracker',
      category: 'Build',
      startedAt: resumedAt,
      elapsed: const Duration(minutes: 4),
      resumedAt: resumedAt,
    );

    expect(
      session.elapsedAt(resumedAt.add(const Duration(minutes: 6))),
      const Duration(minutes: 10),
    );

    final paused = session.pause(resumedAt.add(const Duration(minutes: 6)));
    expect(paused.isRunning, isFalse);
    expect(paused.elapsed, const Duration(minutes: 10));

    final restored = ActiveWorkSession.fromJson(paused.toJson());
    expect(restored.elapsed, const Duration(minutes: 10));
    expect(restored.isRunning, isFalse);
  });

  test('rejects an invalid workspace snapshot', () {
    expect(
      () => WorkspaceSnapshot.fromJson({
        'version': 2,
        'entries': [],
        'projects': ['Work Tracker'],
        'weeklyGoalHours': 40.5,
        'weekStartsMonday': true,
        'remindersEnabled': false,
      }),
      throwsFormatException,
    );
  });

  testWidgets('shows the work dashboard', (tester) async {
    await tester.pumpWidget(const WorkTrackerApp());
    await tester.pumpAndSettle();

    expect(find.text('Make your work visible.'), findsOneWidget);
    expect(find.text('WEEKLY PULSE'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Log work'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Log work'), findsOneWidget);
  });

  testWidgets('can start, pause, resume, and discard a timer', (tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const WorkTrackerApp());
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byWidgetPredicate(
        (widget) =>
            widget is TextField &&
            widget.decoration?.hintText == 'What are you working on?',
      ),
      'Write release notes',
    );
    await tester.tap(find.text('Start timer'));
    await tester.pumpAndSettle();

    expect(find.text('TIMER RUNNING'), findsOneWidget);
    expect(find.text('Pause'), findsOneWidget);

    await tester.tap(find.text('Pause'));
    await tester.pumpAndSettle();
    expect(find.text('TIMER PAUSED'), findsOneWidget);

    await tester.tap(find.text('Resume'));
    await tester.pumpAndSettle();
    expect(find.text('TIMER RUNNING'), findsOneWidget);

    await tester.tap(find.byTooltip('Timer actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard timer'));
    await tester.pumpAndSettle();
    expect(find.text('Discard this timer?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Discard'));
    await tester.pumpAndSettle();
    expect(find.text('Track a session'), findsOneWidget);
  });

  testWidgets('can move between the dashboard and timeline', (tester) async {
    await tester.pumpWidget(const WorkTrackerApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.view_agenda_outlined));
    await tester.pumpAndSettle();

    expect(
      find.text('A record of the work you have moved forward.'),
      findsOneWidget,
    );
  });

  testWidgets('can delete an entry and undo the deletion', (tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const WorkTrackerApp());
    await tester.pumpAndSettle();

    final entryTile = find.byKey(const ValueKey('home-entry-seed-1'));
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

    expect(entryTile, findsNothing);
    expect(find.text('Undo'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('home-entry-seed-1')), findsOneWidget);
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
    final repository = _FakeWorkTrackerRepository(
      snapshot: WorkspaceSnapshot(
        entries: [savedEntry],
        weeklyGoalHours: 30,
        weekStartsMonday: false,
        remindersEnabled: true,
      ),
    );

    await tester.pumpWidget(WorkTrackerApp(repository: repository));
    await tester.pumpAndSettle();

    expect(find.text('Recovered from storage'), findsOneWidget);
    expect(find.text('30h goal'), findsOneWidget);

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

    expect(repository.saveWorkspaceCalls, 1);
    expect(find.text('Recovered from storage'), findsNothing);
  });

  testWidgets('can edit an existing entry', (tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const WorkTrackerApp());
    await tester.pumpAndSettle();

    final entryTile = find.byKey(const ValueKey('home-entry-seed-1'));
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
    await tester.pumpWidget(const WorkTrackerApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.view_agenda_outlined));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('timeline-search')),
      'onboarding',
    );
    await tester.pump();

    expect(find.byKey(const ValueKey('timeline-entry-seed-1')), findsOneWidget);
    expect(find.byKey(const ValueKey('timeline-entry-seed-2')), findsNothing);
  });

  testWidgets('can add a project from settings', (tester) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final repository = _FakeWorkTrackerRepository();
    await tester.pumpWidget(WorkTrackerApp(repository: repository));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.tune_outlined));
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
}
