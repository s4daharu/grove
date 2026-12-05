import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grove/data/grove_repository.dart';
import 'package:grove/models/work_entry.dart';
import 'package:grove/screens/home_screen.dart';
import 'package:grove/screens/insights_screen.dart';
import 'package:grove/screens/settings_screen.dart';
import 'package:grove/screens/timeline_screen.dart';
import 'package:grove/screens/focus_session_page.dart';
import 'package:grove/screens/workspace_controller.dart';
import 'package:grove/theme/app_theme.dart';
import 'package:grove/widgets/work_entry_editor.dart';
import 'package:grove/widgets/ui/grove_nav_bar.dart';
import 'package:grove/widgets/ui/duration_stepper.dart';
import 'package:grove/widgets/work_entry_tile.dart';
import 'package:grove/widgets/timer_mini_player.dart';
import 'package:grove/widgets/ui/grove_sheet.dart';

final _now = DateTime(2026, 11, 15);
final _entry = WorkEntry(
  id: 'visible',
  title: 'Shipped the build',
  project: 'Grove',
  duration: const Duration(minutes: 90),
  date: _now,
  category: 'Build',
);

Widget _wrap(Widget child, {bool dark = false, double scale = 1}) =>
    MaterialApp(
      theme: buildAppTheme(
        brightness: dark ? Brightness.dark : Brightness.light,
      ),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(scale),
          disableAnimations: true,
        ),
        child: child!,
      ),
      home: Scaffold(body: child),
    );

void main() {
  testWidgets('dock maps its four tabs and exposes one log action', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var selected = -1;
    var logs = 0;
    var options = 0;
    await tester.pumpWidget(
      _wrap(
        GroveNavBar(
          selectedIndex: 0,
          onSelect: (index) => selected = index,
          onLog: () => logs++,
          onLogLongPress: () => options++,
        ),
        scale: 1.3,
      ),
    );
    for (final (icon, index) in [
      (Icons.view_agenda_outlined, 1),
      (Icons.insights_outlined, 2),
      (Icons.tune_outlined, 3),
    ]) {
      await tester.tap(find.byIcon(icon));
      expect(selected, index);
    }
    await tester.tap(find.byKey(const ValueKey('log-work-button')));
    await tester.longPress(find.byKey(const ValueKey('log-work-button')));
    expect(logs, 1);
    expect(options, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('first recent entry is visible at 360 × 640 including dock', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final workspace = WorkspaceController(
      repository: InMemoryGroveRepository(),
    );
    addTearDown(workspace.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: HomeScreen(
            workspace: workspace,
            entries: [_entry],
            projects: const ['Grove'],
            weekStartsMonday: true,
            weeklyGoalHours: 40,
            now: _now,
            onAddEntry: (_) {},
            onEditEntry: (_) {},
            onOpenTimeline: () {},
            onDeleteEntry: (_) {},
          ),
          bottomNavigationBar: GroveNavBar(
            selectedIndex: 0,
            onSelect: (_) {},
            onLog: () {},
            onLogLongPress: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final card = find.byKey(const ValueKey('home-entry-visible'));
    expect(card, findsOneWidget);
    expect(tester.getTopLeft(card).dy, lessThan(560));
    expect(tester.takeException(), isNull);
  });

  for (final dark in [false, true]) {
    testWidgets('small phone at 1.3 scale, ${dark ? 'dark' : 'light'}', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final workspace = WorkspaceController(
        repository: InMemoryGroveRepository(),
      );
      addTearDown(workspace.dispose);
      for (final screen in <Widget>[
        HomeScreen(
          workspace: workspace,
          entries: [_entry],
          projects: const ['Grove'],
          weekStartsMonday: true,
          now: _now,
          weeklyGoalHours: 40,
          onAddEntry: (_) {},
          onEditEntry: (_) {},
          onOpenTimeline: () {},
          onDeleteEntry: (_) {},
        ),
        TimelineScreen(
          entries: [_entry],
          projects: const ['Grove'],
          onEditEntry: (_) {},
          onDeleteEntry: (_) {},
        ),
        InsightsScreen(entries: [_entry], weekStartsMonday: true, now: _now),
        SettingsScreen(
          entries: [_entry],
          projects: const ['Grove'],
          weekStartsMonday: true,
          remindersEnabled: true,
          reminderHour: 20,
          reminderMinute: 30,
          themeMode: dark ? 'dark' : 'light',
          onWeekStartChanged: (_) {},
          onRemindersChanged: (_) {},
          onReminderTimeChanged: (_, _) {},
          onThemeModeChanged: (_) {},
          onBackupWorkspace: () {},
          onShareBackup: () {},
          onRestoreBackup: () {},
          onOpenLocalBackups: () {},
          onOpenGoogleDriveBackups: () {},
          onClearWorkspace: () {},
          onAddProject: (_) {},
          onRenameProject: (_, _) {},
          onDeleteProject: (_) {},
        ),
        const WorkEntryEditor(projects: ['Grove']),
        FocusSessionPage(workspace: workspace, onLog: () {}),
      ]) {
        await tester.pumpWidget(_wrap(screen, dark: dark, scale: 1.3));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '${screen.runtimeType}');
        if (screen is InsightsScreen) {
          for (var index = 0; index < 8; index++) {
            await tester.drag(
              find.byType(CustomScrollView),
              const Offset(0, -400),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
          }
        }
      }
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('duration stepper clamps and increments', (tester) async {
    var minutes = 1;
    await tester.pumpWidget(
      _wrap(
        StatefulBuilder(
          builder: (context, update) => DurationStepper(
            minutes: minutes,
            onChanged: (value) => update(() => minutes = value),
          ),
        ),
      ),
    );
    await tester.tap(find.byTooltip('Decrease duration'));
    expect(minutes, 1);
    await tester.tap(find.byTooltip('Increase duration'));
    expect(minutes, 6);
  });

  testWidgets('expanded timer fits a small phone at 1.3 scale', (tester) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final workspace = WorkspaceController(
      repository: InMemoryGroveRepository(),
    );
    addTearDown(workspace.dispose);
    await tester.pumpWidget(
      _wrap(
        HomeScreen(
          workspace: workspace,
          entries: [_entry],
          projects: const ['Grove'],
          weekStartsMonday: true,
          now: _now,
          onAddEntry: (_) {},
          onEditEntry: (_) {},
          onOpenTimeline: () {},
          onDeleteEntry: (_) {},
        ),
        scale: 1.3,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Start Timer'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('Pause'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pause'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    workspace.resetTimer();
  });

  testWidgets('wide Home and Insights use two columns without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final workspace = WorkspaceController(
      repository: InMemoryGroveRepository(),
    );
    addTearDown(workspace.dispose);
    for (final screen in <Widget>[
      HomeScreen(
        workspace: workspace,
        entries: [_entry],
        projects: const ['Grove'],
        weekStartsMonday: true,
        now: _now,
        onAddEntry: (_) {},
        onEditEntry: (_) {},
        onOpenTimeline: () {},
        onDeleteEntry: (_) {},
      ),
      InsightsScreen(entries: [_entry], weekStartsMonday: true, now: _now),
    ]) {
      await tester.pumpWidget(_wrap(screen, scale: 1.3));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Timeline lazily builds a 5,000-entry day', (tester) async {
    final entries = List.generate(
      5000,
      (index) => _entry.copyWith(id: '$index', title: 'Task $index'),
    );
    await tester.pumpWidget(
      _wrap(
        TimelineScreen(
          entries: entries,
          projects: const ['Grove'],
          onEditEntry: (_) {},
          onDeleteEntry: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(WorkEntryTile).evaluate().length, lessThan(30));
    expect(find.byKey(const ValueKey('timeline-entry-4999')), findsNothing);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(find.byType(WorkEntryTile).evaluate().length, lessThan(30));
    expect(
      find.byKey(const ValueKey('timeline-search')).hitTestable(),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('filter sheet applies categories and Reset restores results', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        TimelineScreen(
          entries: [
            _entry,
            _entry.copyWith(
              id: 'meeting',
              title: 'Team review',
              category: 'Meetings',
            ),
          ],
          projects: const ['Grove'],
          onEditEntry: (_) {},
          onDeleteEntry: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Filters'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(GroveSheet),
        matching: find.widgetWithText(ChoiceChip, 'Meetings'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Show 1 entry'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('timeline-entry-visible')), findsNothing);
    expect(
      find.byKey(const ValueKey('timeline-entry-meeting')),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.filter_alt_off_outlined), findsOneWidget);
    await tester.tap(find.byTooltip('Filters'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reset'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('timeline-entry-visible')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('timeline-entry-meeting')),
      findsOneWidget,
    );
  });

  testWidgets('mini player opens Focus instead of logging on body tap', (
    tester,
  ) async {
    final workspace = WorkspaceController(
      repository: InMemoryGroveRepository(),
    );
    addTearDown(workspace.dispose);
    workspace.startTimer();
    workspace.pauseTimer();
    var logs = 0;
    var focus = 0;
    await tester.pumpWidget(
      _wrap(
        TimerMiniPlayer(
          workspace: workspace,
          onLogSession: () => logs++,
          onOpenFocus: () => focus++,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Live Focus Session'));
    expect(focus, 1);
    expect(logs, 0);
  });

  testWidgets('Focus pause, resume and log are explicit', (tester) async {
    final workspace = WorkspaceController(
      repository: InMemoryGroveRepository(),
    );
    addTearDown(workspace.dispose);
    var logged = false;
    await tester.pumpWidget(
      _wrap(
        Builder(
          builder: (context) => TextButton(
            onPressed: () {
              workspace.startTimer();
              showFocusSession(
                context,
                workspace: workspace,
                onLog: () => logged = true,
              );
            },
            child: const Text('Open Focus'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open Focus'));
    await tester.pumpAndSettle();
    expect(find.text('RUNNING'), findsOneWidget);
    await tester.tap(find.byTooltip('Pause'));
    await tester.pump();
    expect(workspace.isTimerRunning, isFalse);
    expect(find.text('PAUSED'), findsOneWidget);
    await tester.tap(find.byTooltip('Resume'));
    await tester.pump();
    expect(workspace.isTimerRunning, isTrue);
    await tester.tap(find.byTooltip('Log session'));
    await tester.pumpAndSettle();
    expect(logged, isTrue);
    workspace.resetTimer();
  });

  testWidgets('dirty editor asks before discarding', (tester) async {
    await tester.pumpWidget(
      _wrap(
        Builder(
          builder: (context) => FilledButton(
            onPressed: () => showWorkEntryEditorSheet(
              context: context,
              builder: (_) => const WorkEntryEditor(projects: ['Grove']),
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Unsaved work');
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);
    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();
    expect(find.text('Unsaved work'), findsOneWidget);
  });
}
