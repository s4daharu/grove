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
  _TimerWorkspace({
    this.activeElapsed = const Duration(hours: 120, minutes: 3, seconds: 1),
  }) : super(repository: InMemoryGroveRepository());
  final Duration activeElapsed;
  bool running = true;
  bool active = true;
  int resets = 0;

  @override
  bool get isTimerRunning => running;
  @override
  bool get hasTimerActive => active;
  @override
  Duration get timerElapsed => active ? activeElapsed : Duration.zero;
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

Widget _wrap(Widget child, {Brightness brightness = Brightness.light}) =>
    MaterialApp(
      theme: buildAppTheme(brightness: brightness),
      builder: (context, route) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: const TextScaler.linear(2),
          disableAnimations: true,
        ),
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
  test('shared timer colors preserve contrast in both schemes', () {
    double contrast(Color left, Color right) {
      final a = left.computeLuminance() + .05;
      final b = right.computeLuminance() + .05;
      return a > b ? a / b : b / a;
    }

    for (final dark in [false, true]) {
      final g = dark ? GroveTokens.night : GroveTokens.light;
      for (final (text, background) in [
        (g.ink, g.canvas),
        (g.ink, g.surface),
        (g.inkMuted, g.canvas),
        (g.inkMuted, g.surface),
        (g.onBrandFill, g.brandFill),
        (g.onBrandSoft, g.brandSoft),
        (g.danger, g.dangerSoft),
      ]) {
        expect(contrast(text, background), greaterThanOrEqualTo(4.5));
      }
      expect(contrast(g.outline, g.surface), greaterThanOrEqualTo(3));
    }
  });

  for (final brightness in Brightness.values) {
    testWidgets(
      'mini player icon is orange only while running in $brightness',
      (tester) async {
        _size(tester, const Size(390, 480));
        final workspace = _TimerWorkspace();
        addTearDown(workspace.dispose);
        await tester.pumpWidget(
          _wrap(
            brightness: brightness,
            ListenableBuilder(
              listenable: workspace,
              builder: (context, _) => TimerMiniPlayer(
                workspace: workspace,
                onLogSession: () {},
                onOpenFocus: () {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final g = Theme.of(tester.element(find.byType(TimerMiniPlayer))).grove;
        Color? iconTile() {
          final tile = tester.widget<Container>(
            find
                .ancestor(
                  of: find.byIcon(Icons.timer_outlined),
                  matching: find.byType(Container),
                )
                .first,
          );
          return (tile.decoration! as BoxDecoration).color;
        }

        expect(iconTile(), g.live);
        workspace.pauseTimer();
        await tester.pumpAndSettle();
        expect(iconTile(), g.brandSoft);
      },
    );
  }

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

  for (final brightness in Brightness.values) {
    testWidgets(
      'Focus separates the timer controls and their intent at 2x in $brightness',
      (tester) async {
        _size(tester, const Size(320, 520));
        final workspace = _TimerWorkspace();
        addTearDown(workspace.dispose);
        final semantics = tester.ensureSemantics();
        try {
          await tester.pumpWidget(
            _wrap(
              FocusSessionPage(workspace: workspace, onLog: () {}),
              brightness: brightness,
            ),
          );
          await tester.pumpAndSettle();
          final pause = find.widgetWithText(FilledButton, 'Pause');
          final log = find.widgetWithText(FilledButton, 'Finish and log');
          final overflow = find.byTooltip('Focus actions');
          final scroll = find
              .descendant(
                of: find.byType(FocusSessionPage),
                matching: find.byType(Scrollable),
              )
              .first;
          await tester.scrollUntilVisible(
            pause.hitTestable(),
            120,
            scrollable: scroll,
          );
          await tester.pumpAndSettle();
          for (final control in [pause, log, overflow]) {
            expect(
              tester.getSize(control).shortestSide,
              greaterThanOrEqualTo(48),
            );
          }
          expect(find.text('Discard session'), findsNothing);
          final more = tester.getSemantics(overflow).getSemanticsData();
          expect(more.hasAction(SemanticsAction.tap), isTrue);
          await tester.tap(pause);
          await tester.pumpAndSettle();
          expect(workspace.running, isFalse);
          expect(workspace.active, isTrue);
          expect(workspace.resets, 0);
          expect(find.widgetWithText(FilledButton, 'Resume'), findsOneWidget);
          expect(tester.takeException(), isNull);
        } finally {
          semantics.dispose();
        }
      },
    );
  }

  testWidgets('Focus and mini-player both show leading hours below one hour', (
    tester,
  ) async {
    _size(tester, const Size(320, 520));
    final workspace = _TimerWorkspace(
      activeElapsed: const Duration(minutes: 9, seconds: 5),
    );
    addTearDown(workspace.dispose);

    await tester.pumpWidget(
      _wrap(TimerMiniPlayer(workspace: workspace, onLogSession: () {})),
    );
    expect(find.text('0:09:05'), findsOneWidget);
    await tester.pumpWidget(
      _wrap(FocusSessionPage(workspace: workspace, onLog: () {})),
    );
    expect(find.text('0:09:05'), findsOneWidget);
    expect(tester.takeException(), isNull);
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
    Future<void> openReview() async {
      expect(find.text('Discard session'), findsNothing);
      await tester.tap(find.byTooltip('Focus actions').hitTestable());
      await tester.pumpAndSettle();
      expect(workspace.resets, 0);
      await tester.tap(find.text('Discard session').hitTestable());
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
