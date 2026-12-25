import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grove/data/grove_repository.dart';
import 'package:grove/screens/focus_session_page.dart';
import 'package:grove/screens/home_screen.dart';
import 'package:grove/screens/workspace_controller.dart';
import 'package:grove/theme/app_theme.dart';
import 'package:grove/widgets/ui/grove_nav_bar.dart';
import 'package:grove/widgets/work_entry_editor.dart';

Widget _phone(WorkspaceController workspace, {double scale = 1.3}) =>
    MaterialApp(
      theme: buildAppTheme(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations: true,
          textScaler: TextScaler.linear(scale),
        ),
        child: child!,
      ),
      home: Scaffold(
        bottomNavigationBar: GroveNavBar(
          selectedIndex: 0,
          onSelect: (_) {},
          onLog: () {},
          onLogLongPress: () {},
        ),
        body: HomeScreen(
          workspace: workspace,
          entries: const [],
          projects: const ['Grove'],
          weekStartsMonday: true,
          weeklyGoalHours: 40,
          now: DateTime(2026, 12, 16),
          onAddEntry: (_) {},
          onEditEntry: (_) {},
          onDeleteEntry: (_) {},
        ),
      ),
    );

void _compactViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(320, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  setUpAll(() async {
    await (FontLoader(
      'Inter',
    )..addFont(rootBundle.load('assets/fonts/Inter-Variable.ttf'))).load();
  });

  testWidgets(
    'editorial empty Today shows its first Log action above the dock',
    (tester) async {
      _compactViewport(tester);
      final workspace = WorkspaceController(
        repository: InMemoryGroveRepository(),
      );
      addTearDown(workspace.dispose);
      await tester.pumpWidget(_phone(workspace, scale: 2));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('today-week-total')), findsOneWidget);
      final log = find.byKey(const ValueKey('editorial-first-log'));
      expect(log.hitTestable(), findsOneWidget);
      await tester.tap(log);
      await tester.pumpAndSettle();
      expect(find.byType(WorkEntryEditor), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'editorial mobile timer keeps active actions above the dock at large text',
    (tester) async {
      _compactViewport(tester);
      final workspace = WorkspaceController(
        repository: InMemoryGroveRepository(
          snapshot: const WorkspaceSnapshot(isInitialized: true),
        ),
      );
      addTearDown(workspace.dispose);
      await workspace.load();
      await tester.pumpWidget(_phone(workspace, scale: 2));
      await tester.pumpAndSettle();

      final start = find.byTooltip('Start Timer');
      expect(start.hitTestable(), findsOneWidget);
      await tester.tap(start);
      await tester.pumpAndSettle();
      expect(find.byType(FocusSessionPage), findsOneWidget);
      Navigator.of(tester.element(find.byType(FocusSessionPage))).pop();
      await tester.pumpAndSettle();

      final timer = find.byKey(const ValueKey('editorial-active-timer'));
      final summary = find.byKey(const ValueKey('editorial-daily-time'));
      expect(timer.hitTestable(), findsOneWidget);
      if (summary.evaluate().isNotEmpty) {
        expect(
          tester.getTopLeft(timer).dy,
          lessThan(tester.getTopLeft(summary).dy),
        );
      }
      expect(find.byType(TextField), findsNothing);

      final pause = find.text('Pause');
      expect(pause.hitTestable(), findsOneWidget);
      await tester.tap(pause);
      await tester.pumpAndSettle();
      expect(workspace.isTimerRunning, isFalse);
      final resume = find.text('Resume');
      expect(resume.hitTestable(), findsOneWidget);
      await tester.tap(resume);
      await tester.pumpAndSettle();
      expect(workspace.isTimerRunning, isTrue);

      final focus = find.text('Open Focus');
      expect(focus.hitTestable(), findsOneWidget);
      await tester.tap(focus);
      await tester.pumpAndSettle();
      expect(find.byType(FocusSessionPage), findsOneWidget);
      Navigator.of(tester.element(find.byType(FocusSessionPage))).pop();
      await tester.pumpAndSettle();

      final log = find.text('Log');
      expect(log.hitTestable(), findsOneWidget);
      await tester.tap(log);
      await tester.pumpAndSettle();
      final form = find.byType(WorkEntryEditor);
      expect(form, findsOneWidget);
      expect(
        tester.widget<WorkEntryEditor>(form).entry?.title,
        'Focus session',
      );
      Navigator.of(tester.element(form)).pop();
      await tester.pumpAndSettle();
      expect(
        workspace.isTimerRunning,
        isTrue,
        reason: 'closing the draft never resets the timer',
      );
      await tester.scrollUntilVisible(
        summary,
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(summary.hitTestable(), findsOneWidget);
      workspace.resetTimer();
      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.takeException(), isNull);
    },
  );
}
