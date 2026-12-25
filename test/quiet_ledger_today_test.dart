import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grove/data/grove_repository.dart';
import 'package:grove/models/work_entry.dart';
import 'package:grove/screens/focus_session_page.dart';
import 'package:grove/screens/home_screen.dart';
import 'package:grove/screens/workspace_controller.dart';
import 'package:grove/theme/app_theme.dart';
import 'package:grove/widgets/ui/week_strip.dart';
import 'package:grove/widgets/work_entry_editor.dart';
import 'package:grove/widgets/work_entry_tile.dart';

final _day = DateTime(2026, 12, 17);
final _entries = [
  for (final (id, title, minutes, category) in [
    ('1', 'Build review', 90, 'Build'),
    ('2', 'Sprint planning', 45, 'Planning'),
  ])
    WorkEntry(
      id: id,
      title: title,
      date: _day,
      duration: Duration(minutes: minutes),
      project: 'Studio',
      category: category,
    ),
];

class _LiveWorkspace extends WorkspaceController {
  _LiveWorkspace() : super(repository: InMemoryGroveRepository());
  Duration _elapsed = const Duration(minutes: 5);
  bool _running = true;

  void set(Duration elapsed, {bool running = true}) {
    _elapsed = elapsed;
    _running = running;
    notifyListeners();
  }

  @override
  bool get isTimerRunning => _running;
  @override
  bool get hasTimerActive => true;
  @override
  Duration get timerElapsed => _elapsed;
}

Future<void> _mount(
  WidgetTester tester,
  Brightness brightness, {
  double scale = 1,
  int goal = 20,
  DateTime? now,
  WorkspaceController? timerWorkspace,
}) async {
  tester.view.physicalSize = scale > 1
      ? const Size(320, 640)
      : const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final workspace =
      timerWorkspace ??
      WorkspaceController(repository: InMemoryGroveRepository());
  if (timerWorkspace == null) addTearDown(workspace.dispose);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(brightness: brightness),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(scale),
          disableAnimations: true,
        ),
        child: child!,
      ),
      home: HomeScreen(
        workspace: workspace,
        entries: _entries,
        projects: const ['Studio'],
        weekStartsMonday: true,
        weeklyGoalHours: goal,
        now: now ?? _day,
        onAddEntry: (_) {},
        onEditEntry: (_) {},
        onDeleteEntry: (_) {},
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  for (final brightness in Brightness.values) {
    testWidgets(
      'Today names the day, then its total and entries in $brightness',
      (tester) async {
        await _mount(tester, brightness);
        final heading = find.text('Today');
        expect(
          tester.widget<Text>(heading).style?.fontFamily,
          'Red Hat Display',
        );
        expect(find.text('Thursday, December 17'), findsOneWidget);
        expect(find.text('17h 45m to go'), findsOneWidget);
        expect(find.text('Start focus').hitTestable(), findsOneWidget);
        expect(find.text('2h 15m'), findsOneWidget, reason: 'the day');
        expect(find.text('2h 15m of 20h'), findsOneWidget, reason: 'the week');
        expect(find.text('2 entries'), findsOneWidget);
        expect(find.byType(WorkEntryTile), findsNWidgets(2));
        final weekTop = tester.getTopLeft(find.byType(WeekStrip)).dy;
        final headingTop = tester.getTopLeft(heading).dy;
        expect(headingTop, lessThan(weekTop));
        expect(
          weekTop,
          lessThan(tester.getTopLeft(find.byType(WorkEntryTile).first).dy),
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('large-text day selection switches the list in $brightness', (
      tester,
    ) async {
      await _mount(tester, brightness, scale: 2, goal: 0);
      final home = tester.state<HomeScreenState>(find.byType(HomeScreen));
      Finder day(String label) => find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.label == label,
      );
      await tester.tap(day('Yesterday').hitTestable());
      await tester.pumpAndSettle();
      expect(home.activeDisplayDay, DateTime(2026, 12, 16));
      expect(find.text('Yesterday'), findsOneWidget);
      expect(find.byType(WorkEntryTile), findsNothing);
      expect(find.textContaining('to go'), findsNothing);
      await tester.tap(day('Today').hitTestable());
      await tester.pumpAndSettle();
      expect(home.activeDisplayDay, _day);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a reached goal is stated instead of negative time', (
    tester,
  ) async {
    await _mount(tester, Brightness.light, goal: 2);
    expect(find.text('Goal reached'), findsOneWidget);
    expect(find.textContaining('to go'), findsNothing);
  });

  testWidgets('week days announce their logged time', (tester) async {
    DateTime? selected;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: WeekStrip(
            weekStart: DateTime(2026, 12, 14),
            selectedDay: _day,
            today: _day,
            entries: [
              ..._entries,
              for (var i = 0; i < 40; i++)
                _entries.first.copyWith(
                  id: 'long-$i',
                  date: DateTime(2026, 12, 15),
                  duration: const Duration(minutes: 20),
                ),
            ],
            onSelectDay: (day) => selected = day,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    Finder stack(String label, String value) => find.byWidgetPredicate(
      (w) =>
          w is Semantics &&
          w.properties.label == label &&
          w.properties.value == value,
    );
    expect(stack('Today', '2h 15m logged'), findsOneWidget);
    expect(stack('Dec 14', '0m logged'), findsOneWidget);
    expect(stack('Dec 18, upcoming', '0m logged'), findsOneWidget);
    await tester.tap(stack('Dec 15', '13h 20m logged'));
    expect(selected, DateTime(2026, 12, 15));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a day chosen last week is dropped when the week rolls over', (
    tester,
  ) async {
    final workspace = WorkspaceController(
      repository: InMemoryGroveRepository(),
    );
    addTearDown(workspace.dispose);
    await _mount(tester, Brightness.light, timerWorkspace: workspace);
    final home = tester.state<HomeScreenState>(find.byType(HomeScreen));
    await tester.tap(
      find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.label == 'Yesterday',
      ),
    );
    await tester.pumpAndSettle();
    expect(home.activeDisplayDay, DateTime(2026, 12, 16));

    // Still the same week: the choice stays.
    await _mount(
      tester,
      Brightness.light,
      timerWorkspace: workspace,
      now: DateTime(2026, 12, 20),
    );
    expect(home.activeDisplayDay, DateTime(2026, 12, 16));

    await _mount(
      tester,
      Brightness.light,
      timerWorkspace: workspace,
      now: DateTime(2026, 12, 21),
    );
    expect(home.activeDisplayDay, DateTime(2026, 12, 21));
    expect(find.text('Monday, December 21'), findsOneWidget);
    expect(find.text('Today'), findsOneWidget);
  });

  testWidgets('earlier weeks open by arrow or swipe and stop at today', (
    tester,
  ) async {
    await _mount(tester, Brightness.light);
    final home = tester.state<HomeScreenState>(find.byType(HomeScreen));
    IconButton next() => tester.widget<IconButton>(
      find.ancestor(
        of: find.byIcon(Icons.chevron_right_rounded),
        matching: find.byType(IconButton),
      ),
    );
    expect(next().onPressed, isNull);
    expect(find.byTooltip('Back to today'), findsNothing);

    await tester.tap(find.byTooltip('Previous week'));
    await tester.pumpAndSettle();
    expect(home.activeDisplayDay, DateTime(2026, 12, 10));
    expect(find.text('Thursday, December 10'), findsOneWidget);
    expect(find.text('Week of Dec 7'), findsOneWidget);
    expect(find.text('20h under goal'), findsOneWidget);
    expect(find.byType(WorkEntryTile), findsNothing);
    // The dock's Log button is the one way to log here, so none repeats it.
    expect(find.text('Tap + to log work.'), findsOneWidget);
    expect(find.text('Log entry'), findsNothing);

    await tester.fling(find.byType(WeekStrip), const Offset(200, 0), 800);
    await tester.pumpAndSettle();
    expect(home.activeDisplayDay, DateTime(2026, 12, 3));
    await tester.fling(find.byType(WeekStrip), const Offset(-200, 0), 800);
    await tester.pumpAndSettle();
    expect(home.activeDisplayDay, DateTime(2026, 12, 10));

    // Saturday of last week has no counterpart yet, so forward means today.
    await tester.tap(
      find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.label == 'Dec 12',
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Next week'));
    await tester.pumpAndSettle();
    expect(home.activeDisplayDay, _day);
    await tester.fling(find.byType(WeekStrip), const Offset(-200, 0), 800);
    await tester.pumpAndSettle();
    expect(home.activeDisplayDay, _day);

    for (var i = 0; i < 51; i++) {
      await tester.tap(find.byTooltip('Previous week'));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(find.textContaining(', 2025'), findsOneWidget);
    await tester.tap(find.byTooltip('Back to today'));
    await tester.pumpAndSettle();
    expect(home.activeDisplayDay, _day);
    expect(find.text('2h 15m of 20h'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an earlier week fits a narrow phone at 200% text', (
    tester,
  ) async {
    await _mount(tester, Brightness.light, scale: 2);
    await tester.tap(find.byTooltip('Previous week'));
    await tester.pumpAndSettle();
    for (final label in ['Back to today', 'Previous week', 'Next week']) {
      expect(find.byTooltip(label).hitTestable(), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('Start focus opens an editable session that can be finished', (
    tester,
  ) async {
    final workspace = WorkspaceController(
      repository: InMemoryGroveRepository(
        snapshot: const WorkspaceSnapshot(
          projects: ['Studio'],
          isInitialized: true,
        ),
      ),
    );
    addTearDown(workspace.dispose);
    await workspace.load();
    await _mount(tester, Brightness.light, timerWorkspace: workspace);
    await tester.tap(find.text('Start focus'));
    await tester.pumpAndSettle();
    expect(find.byType(FocusSessionPage), findsOneWidget);
    expect(workspace.isTimerRunning, isTrue);
    final title = tester.widget<EditableText>(find.byType(EditableText));
    expect(title.focusNode.hasFocus, isTrue);
    tester.testTextInput.enterText('Write notes');
    await tester.pump();
    expect(workspace.timerTitle, 'Write notes');

    // The button that opened Focus is gone from Today by now.
    await tester.tap(find.text('Finish and log'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final form = find.byType(WorkEntryEditor);
    expect(tester.widget<WorkEntryEditor>(form).entry?.title, 'Write notes');
    Navigator.of(tester.element(form)).pop();
    await tester.pumpAndSettle();
    workspace.resetTimer();
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a running timer never counts as logged time', (tester) async {
    final workspace = _LiveWorkspace();
    addTearDown(workspace.dispose);
    await _mount(tester, Brightness.light, timerWorkspace: workspace);
    expect(find.text('0:05:00'), findsOneWidget);
    expect(find.text('2h 15m'), findsOneWidget, reason: 'not logged yet');
    workspace.set(const Duration(minutes: 6));
    await tester.pump();
    expect(find.text('0:06:00'), findsOneWidget);
    expect(find.text('2h 15m'), findsOneWidget);
    workspace.set(const Duration(minutes: 6), running: false);
    await tester.pump();
    expect(find.text('Resume'), findsOneWidget);
    expect(find.text('2h 15m'), findsOneWidget);
  });
}
