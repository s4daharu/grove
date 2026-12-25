import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grove/data/grove_repository.dart';
import 'package:grove/models/work_entry.dart';
import 'package:grove/screens/home_screen.dart';
import 'package:grove/screens/workspace_controller.dart';
import 'package:grove/theme/app_theme.dart';
import 'package:grove/widgets/ui/week_blocks.dart';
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
    testWidgets('Today puts the week above its own entries in $brightness', (
      tester,
    ) async {
      await _mount(tester, brightness);
      final heading = find.text('Today');
      expect(tester.widget<Text>(heading).style?.fontFamily, 'Red Hat Display');
      expect(find.text('Thursday'), findsOneWidget);
      expect(find.text('December 17'), findsOneWidget);
      expect(find.text('17h 45m to go'), findsOneWidget);
      expect(find.text('Start focus').hitTestable(), findsOneWidget);
      expect(find.text('2h 15m'), findsNWidgets(2), reason: 'week and day');
      final rows = tester
          .widgetList<WorkEntryTile>(find.byType(WorkEntryTile))
          .toList();
      expect(rows, hasLength(2));
      expect(rows.every((row) => row.showBlock), isTrue);
      final weekTop = tester.getTopLeft(find.byType(WeekBlocks)).dy;
      final headingTop = tester.getTopLeft(heading).dy;
      expect(weekTop, lessThan(headingTop));
      expect(
        headingTop,
        lessThan(tester.getTopLeft(find.text('Quick repeat')).dy),
      );
      expect(tester.takeException(), isNull);
    });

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

  testWidgets('week stacks announce logged time without the live timer', (
    tester,
  ) async {
    DateTime? selected;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: WeekBlocks(
            weekStart: DateTime(2026, 12, 14),
            selectedDay: _day,
            today: _day,
            entries: [
              ..._entries,
              // A day far past full height rescales rather than overflowing.
              for (var i = 0; i < 40; i++)
                _entries.first.copyWith(
                  id: 'long-$i',
                  date: DateTime(2026, 12, 15),
                  duration: const Duration(minutes: 20),
                ),
            ],
            liveElapsed: const Duration(minutes: 50),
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
    expect(find.text('Monday'), findsOneWidget);
    expect(find.text('Today'), findsOneWidget);
  });

  testWidgets('a running timer joins the chart and leaves when paused', (
    tester,
  ) async {
    final workspace = _LiveWorkspace();
    addTearDown(workspace.dispose);
    await _mount(tester, Brightness.light, timerWorkspace: workspace);
    Duration? live() =>
        tester.widget<WeekBlocks>(find.byType(WeekBlocks)).liveElapsed;
    expect(live(), const Duration(minutes: 5));
    expect(find.text('2h 15m'), findsNWidgets(2), reason: 'not logged yet');
    workspace.set(const Duration(minutes: 6));
    await tester.pump();
    expect(live(), const Duration(minutes: 6));
    workspace.set(const Duration(minutes: 6), running: false);
    await tester.pump();
    expect(live(), isNull);
  });
}
