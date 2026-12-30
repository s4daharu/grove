import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grove/data/grove_repository.dart';
import 'package:grove/screens/focus_session_page.dart';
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
            body: const SizedBox.expand(),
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
        find.widgetWithText(FilledButton, 'Finish and log').hitTestable(),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  for (final brightness in Brightness.values) {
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
        expect(
          tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
          buildAppTheme(brightness: brightness).grove.canvas,
          reason: 'Focus follows the app theme',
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
          find.widgetWithText(FilledButton, 'Finish and log'),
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
