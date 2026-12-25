import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grove/data/grove_repository.dart';
import 'package:grove/models/work_entry.dart';
import 'package:grove/screens/focus_session_page.dart';
import 'package:grove/screens/home_screen.dart';
import 'package:grove/screens/workspace_controller.dart';
import 'package:grove/theme/app_theme.dart';
import 'package:grove/widgets/timer_mini_player.dart';

class _TimerWorkspace extends WorkspaceController {
  _TimerWorkspace() : super(repository: InMemoryGroveRepository());
  bool running = true;

  @override
  bool get isTimerRunning => running;
  @override
  bool get hasTimerActive => true;
  @override
  Duration get timerElapsed => const Duration(hours: 2, minutes: 3, seconds: 1);
  @override
  String get timerTitle => 'Polishing checkout';

  @override
  void pauseTimer() {
    running = false;
    notifyListeners();
  }

  @override
  void startTimer() {
    running = true;
    notifyListeners();
  }
}

void _size(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Widget _app(Widget child, Brightness brightness, {double scale = 1}) =>
    MaterialApp(
      theme: buildAppTheme(brightness: brightness),
      builder: (context, page) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(scale),
          disableAnimations: true,
        ),
        child: page!,
      ),
      home: child,
    );

final _entries = [
  for (final (title, day, minutes) in [
    ('Shipped the build', 15, 90),
    ('Sprint planning', 15, 45),
    ('Draft release notes', 9, 60),
    ('Client handoff', 12, 45),
  ])
    WorkEntry(
      id: title,
      title: title,
      project: 'Grove',
      duration: Duration(minutes: minutes),
      date: DateTime(2026, 11, day),
      category: 'Build',
    ),
];

Widget _today(_TimerWorkspace workspace, {bool sharedTimer = false}) =>
    HomeScreen(
      usesSharedTimerPlayer: sharedTimer,
      workspace: workspace,
      entries: _entries,
      projects: const ['Grove'],
      weekStartsMonday: true,
      weeklyGoalHours: 40,
      now: DateTime(2026, 11, 15),
      onAddEntry: (_) {},
      onEditEntry: (_) {},
      onDeleteEntry: (_) {},
    );

void main() {
  testWidgets(
    'shared mobile timer keeps a visible route to the active Focus session',
    (tester) async {
      _size(tester, const Size(390, 844));
      final workspace = _TimerWorkspace();
      addTearDown(workspace.dispose);
      await tester.pumpWidget(
        _app(
          Scaffold(
            body: _today(workspace, sharedTimer: true),
            bottomNavigationBar: Builder(
              builder: (context) => TimerMiniPlayer(
                workspace: workspace,
                onLogSession: () {},
                onOpenFocus: () => showFocusSession(
                  context,
                  workspace: workspace,
                  onLog: () {},
                ),
              ),
            ),
          ),
          Brightness.light,
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('editorial-active-timer')),
        findsNothing,
      );
      final directLog = find.byKey(const ValueKey('home-log-live-session'));
      await tester.ensureVisible(directLog);
      await tester.pumpAndSettle();
      expect(directLog.hitTestable(), findsOneWidget);
      expect(tester.widget<FilledButton>(directLog).onPressed, isNotNull);
      final focus = find.text('Polishing checkout');
      expect(focus.hitTestable(), findsOneWidget);
      await tester.tap(focus);
      await tester.pumpAndSettle();
      expect(find.byType(FocusSessionPage), findsOneWidget);
      expect(
        find.widgetWithText(FilledButton, 'Pause').hitTestable(),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(FilledButton, 'Review & log').hitTestable(),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  for (final brightness in Brightness.values) {
    testWidgets('Today leads with the week, then the day in $brightness', (
      tester,
    ) async {
      _size(tester, const Size(390, 844));
      final workspace = _TimerWorkspace();
      addTearDown(workspace.dispose);
      await tester.pumpWidget(_app(_today(workspace), brightness));
      await tester.pumpAndSettle();

      final context = tester.element(find.byType(HomeScreen));
      final theme = Theme.of(context).grove;
      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(
        scaffold.backgroundColor ?? Theme.of(context).scaffoldBackgroundColor,
        theme.canvas,
      );
      final daily = find.byKey(const ValueKey('editorial-daily-time'));
      expect(
        find.descendant(of: daily, matching: find.text('2h 15m')),
        findsOneWidget,
      );
      expect(daily.hitTestable(), findsOneWidget);
      final weekTotal = find.byKey(const ValueKey('today-week-total'));
      expect(
        find.descendant(of: weekTotal, matching: find.text('4h')),
        findsOneWidget,
      );
      expect(find.text('36h to go'), findsOneWidget);
      expect(find.text('goal 40h'), findsOneWidget);
      expect(
        tester.getTopLeft(weekTotal).dy,
        lessThan(tester.getTopLeft(daily).dy),
      );
      final timer = find.byKey(const ValueKey('editorial-active-timer'));
      await tester.scrollUntilVisible(
        timer,
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(timer.hitTestable(), findsOneWidget);
      expect(
        tester.getTopLeft(timer).dy,
        lessThan(tester.getTopLeft(daily).dy),
      );
      expect(find.text('2:03:01'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'Focus shares the hour-aware clock and remains operable at 200% in $brightness',
      (tester) async {
        _size(tester, const Size(320, 520));
        final workspace = _TimerWorkspace();
        addTearDown(workspace.dispose);
        await tester.pumpWidget(
          _app(
            FocusSessionPage(workspace: workspace, onLog: () {}),
            brightness,
            scale: 2,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('2:03:01'), findsOneWidget);
        final context = tester.element(find.byType(FocusSessionPage));
        expect(
          tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
          Theme.of(context).grove.canvas,
        );
        final pause = find.widgetWithText(FilledButton, 'Pause');
        await tester.scrollUntilVisible(
          pause.hitTestable(),
          120,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        for (final button in [
          pause,
          find.widgetWithText(FilledButton, 'Review & log'),
          find.byTooltip('Focus actions'),
        ]) {
          expect(tester.getSize(button).shortestSide, greaterThanOrEqualTo(48));
        }
        expect(tester.takeException(), isNull);
        await tester.tap(pause);
        await tester.pumpAndSettle();
        expect(workspace.running, isFalse);
        expect(
          find.widgetWithText(FilledButton, 'Resume').hitTestable(),
          findsOneWidget,
        );
        expect(find.text('2:03:01'), findsOneWidget);
      },
    );
  }
}
