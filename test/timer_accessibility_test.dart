import 'dart:ui' show SemanticsAction;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter_test/flutter_test.dart';
import 'package:grove/data/grove_repository.dart';
import 'package:grove/main.dart';
import 'package:grove/screens/focus_session_page.dart';
import 'package:grove/screens/workspace_controller.dart';
import 'package:grove/theme/app_theme.dart';
import 'package:grove/widgets/timer_mini_player.dart';

class _TimerWorkspace extends WorkspaceController {
  _TimerWorkspace() : super(repository: InMemoryGroveRepository());
  bool running = true;
  bool active = true;
  int resets = 0;

  @override
  bool get isTimerRunning => running;
  @override
  bool get hasTimerActive => active;
  @override
  Duration get timerElapsed => active
      ? const Duration(hours: 120, minutes: 3, seconds: 1)
      : Duration.zero;
  @override
  String get timerTitle => 'Review the draft for Grove';
  @override
  String get timerProject => 'Forest restoration project';
  @override
  String get timerCategory => 'Planning';

  @override
  void startTimer() {
    running = true;
    active = true;
    notifyListeners();
  }

  @override
  void pauseTimer() {
    running = false;
    notifyListeners();
  }

  @override
  void resetTimer() {
    resets++;
    running = false;
    active = false;
    notifyListeners();
  }
}

Widget _wrap(Widget child) => MaterialApp(
  theme: buildAppTheme(brightness: Brightness.light),
  builder: (context, route) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(textScaler: const TextScaler.linear(2), disableAnimations: true),
    child: route!,
  ),
  home: Scaffold(body: child),
);

void _size(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('mini player exposes independent open and pause actions at 2x', (
    tester,
  ) async {
    _size(tester, const Size(320, 480));
    final workspace = _TimerWorkspace();
    addTearDown(workspace.dispose);
    final semantics = tester.ensureSemantics();
    try {
      var opened = 0;
      var logged = 0;
      Widget player({required bool canOpen}) => _wrap(
        ListenableBuilder(
          listenable: workspace,
          builder: (context, _) => Center(
            child: TimerMiniPlayer(
              workspace: workspace,
              onLogSession: () => logged++,
              onOpenFocus: canOpen ? () => opened++ : null,
            ),
          ),
        ),
      );
      await tester.pumpWidget(player(canOpen: true));
      await tester.pumpAndSettle();
      final focus = find.bySemanticsLabel(
        'Focus session: Review the draft for Grove',
      );
      final node = tester.getSemantics(focus);
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      expect(node.getSemanticsData().value, contains('Running'));
      expect(
        node.getSemanticsData().value,
        contains('120 hours, 3 minutes, 1 second'),
      );
      node.owner!.performAction(node.id, SemanticsAction.tap);
      expect(opened, 1);
      final pause = find.byTooltip('Pause timer');
      expect(tester.getSize(pause).shortestSide, greaterThanOrEqualTo(48));
      await tester.tap(pause);
      await tester.pumpAndSettle();
      expect(opened, 1);
      expect(logged, 0);
      expect(workspace.running, isFalse);
      expect(
        tester.getSemantics(focus).getSemanticsData().value,
        contains('Paused'),
      );
      expect(find.text('120:03:01'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp(r'\d+%')), findsNothing);

      await tester.pumpWidget(player(canOpen: false));
      await tester.pumpAndSettle();
      expect(
        tester
            .getSemantics(focus)
            .getSemanticsData()
            .hasAction(SemanticsAction.tap),
        isFalse,
      );
      expect(tester.takeException(), isNull);
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('discard review stays usable on a short phone at 2x', (
    tester,
  ) async {
    _size(tester, const Size(320, 380));
    final workspace = _TimerWorkspace();
    addTearDown(workspace.dispose);
    var logs = 0;
    await tester.pumpWidget(
      _wrap(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showFocusSession(
              context,
              workspace: workspace,
              onLog: () => logs++,
            ),
            child: const Text('Open Focus'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open Focus'));
    await tester.pumpAndSettle();
    final discard = find.byTooltip('Discard session');
    final focusScroll = find
        .descendant(
          of: find.byType(FocusSessionPage),
          matching: find.byType(Scrollable),
        )
        .first;
    Future<void> openReview() async {
      await tester.scrollUntilVisible(
        discard.hitTestable(),
        160,
        scrollable: focusScroll,
      );
      await tester.tap(discard);
      await tester.pumpAndSettle();
      expect(find.text('Discard session?'), findsOneWidget);
    }

    await openReview();
    final keep = find.widgetWithText(TextButton, 'Keep session');
    final confirm = find.widgetWithText(FilledButton, 'Discard');
    Future<void> choose(Finder choice) async {
      final sheetScroll = find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(Scrollable),
      );
      await tester.scrollUntilVisible(
        choice.hitTestable(),
        90,
        scrollable: sheetScroll,
      );
      expect(choice.hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(choice);
    }

    await choose(keep);
    await tester.pumpAndSettle();
    expect(workspace.resets, 0);
    expect(workspace.hasTimerActive, isTrue);
    await openReview();
    await choose(confirm);
    await tester.pumpAndSettle();
    expect(find.byType(FocusSessionPage), findsNothing);
    expect(workspace.resets, 1);
    expect(logs, 0);
  });

  testWidgets('a named accessibility action opens the floating log menu', (
    tester,
  ) async {
    _size(tester, const Size(320, 640));
    final semantics = tester.ensureSemantics();
    try {
      await tester.pumpWidget(
        GroveApp(
          repository: InMemoryGroveRepository(
            snapshot: const WorkspaceSnapshot(
              entries: [],
              projects: ['Grove'],
              isInitialized: true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final node = tester.getSemantics(find.bySemanticsLabel('Log work'));
      final data = node.getSemanticsData();
      expect(data.hasAction(SemanticsAction.tap), isTrue);
      expect(data.hasAction(SemanticsAction.longPress), isTrue);
      final more = data.customSemanticsActionIds!.single;
      expect(
        CustomSemanticsAction.getAction(more)?.label,
        'More logging options',
      );
      node.owner!.performAction(node.id, SemanticsAction.customAction, more);
      await tester.pumpAndSettle();
      expect(find.text('Log options'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text('Start timer'),
        ),
        findsOneWidget,
      );
      expect(find.text('Log yesterday'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    } finally {
      semantics.dispose();
    }
  });
}
