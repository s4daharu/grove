import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grove/data/grove_repository.dart';
import 'package:grove/main.dart';
import 'package:grove/screens/workspace_controller.dart';
import 'package:grove/services/live_timer_store.dart';
import 'package:grove/theme/app_theme.dart';
import 'package:grove/theme/timer_display.dart';
import 'package:grove/widgets/timer_mini_player.dart';
import 'package:grove/widgets/ui/grove_nav_bar.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

const _selectedIcons = [
  Icons.grid_view_rounded,
  Icons.view_agenda_rounded,
  Icons.insights_rounded,
  Icons.tune_rounded,
];

class _NegativeTimer extends WorkspaceController {
  _NegativeTimer() : super(repository: InMemoryGroveRepository());

  @override
  bool get hasTimerActive => true;

  @override
  Duration get timerElapsed => const Duration(seconds: -1);
}

void main() {
  test(
    'shared timer digits roll over at the hour with padded minute parts',
    () {
      expect(formatLiveTimer(const Duration(minutes: 9, seconds: 5)), '09:05');
      expect(
        formatLiveTimer(const Duration(minutes: 59, seconds: 59)),
        '59:59',
      );
      expect(formatLiveTimer(const Duration(hours: 1)), '1:00:00');
      expect(
        formatLiveTimer(const Duration(hours: 2, minutes: 3, seconds: 1)),
        '2:03:01',
      );
    },
  );

  for (final brightness in Brightness.values) {
    testWidgets('dock chrome and selected ink stay fixed in $brightness', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      (Color?, Color?, double, ShapeBorder?, Color?, Color?)? reference;
      for (var tab = 0; tab < _selectedIcons.length; tab++) {
        await tester.pumpWidget(
          MaterialApp(
            theme: buildAppTheme(brightness: brightness),
            home: Scaffold(
              bottomNavigationBar: GroveNavBar(
                selectedIndex: tab,
                onSelect: (_) {},
                onLog: () {},
                onLogLongPress: () {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final nav = find.byType(GroveNavBar);
        final material = tester.widget<Material>(
          find.descendant(of: nav, matching: find.byType(Material)).first,
        );
        final selected = find.byIcon(_selectedIcons[tab]);
        final icon = tester.widget<Icon>(selected);
        final fill =
            tester
                    .widget<AnimatedContainer>(
                      find.ancestor(
                        of: selected,
                        matching: find.byType(AnimatedContainer),
                      ),
                    )
                    .decoration!
                as BoxDecoration;
        final current = (
          material.color,
          material.shadowColor,
          material.elevation,
          material.shape,
          icon.color,
          fill.color,
        );
        reference ??= current;
        expect(current, reference);
        expect(find.byTooltip('Log work'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });
  }

  testWidgets('a dock passed directly to Scaffold never covers the body', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: const Center(child: Text('Underlying screen content')),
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
    final dock = find.byType(GroveNavBar);
    expect(tester.getSize(dock).height, inInclusiveRange(56.0, 88.0));
    expect(
      find.text('Underlying screen content').hitTestable(),
      findsOneWidget,
    );
  });

  testWidgets('paused mini timer stays above the dock on every phone tab', (
    tester,
  ) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    addTearDown(() => SharedPreferencesAsyncPlatform.instance = null);
    await LiveTimerStore.write(
      const LiveTimerState(
        sessionId: 'navigation-timer',
        title: 'Keep editing the chapter',
        project: 'Grove',
        category: 'Build',
        accumulated: Duration(hours: 2, minutes: 3, seconds: 1),
      ),
    );
    tester.view.physicalSize = const Size(390, 780);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(bottom: 24);
    tester.view.viewPadding = const FakeViewPadding(bottom: 24);
    addTearDown(tester.view.reset);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

    await tester.pumpWidget(
      GroveApp(
        repository: InMemoryGroveRepository(
          snapshot: const WorkspaceSnapshot(
            projects: ['Grove'],
            isInitialized: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final nav = find.byType(GroveNavBar);
    final mini = find.byType(TimerMiniPlayer);
    Rect? miniReference;
    for (var tab = 0; tab < _selectedIcons.length; tab++) {
      final dock = tester.widget<GroveNavBar>(nav);
      dock.onSelect(tab);
      await tester.pumpAndSettle();
      expect(mini, findsOneWidget, reason: 'tab $tab has the active timer');
      expect(tester.getSize(nav).height, inInclusiveRange(64.0, 100.0));
      expect(tester.getSize(mini).height, lessThanOrEqualTo(86));
      expect(
        find.ancestor(of: mini, matching: find.byType(AnimatedSize)),
        findsNothing,
        reason: 'the mini is not wrapped in a disabled size animation',
      );
      final rect = tester.getRect(mini);
      miniReference ??= rect;
      expect(rect, miniReference);
      expect(rect.bottom, lessThanOrEqualTo(tester.getTopLeft(nav).dy));
      expect(
        find.descendant(of: mini, matching: find.text('2:03:01')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: mini, matching: find.byTooltip('Resume timer')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('elapsed formatter keeps a negative device clock at zero', (
    tester,
  ) async {
    final workspace = _NegativeTimer();
    addTearDown(workspace.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: TimerMiniPlayer(workspace: workspace, onLogSession: () {}),
        ),
      ),
    );
    expect(find.text('00:00'), findsOneWidget);
  });

  testWidgets('short tablet rail keeps its navigation and Log control', (
    tester,
  ) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    addTearDown(() => SharedPreferencesAsyncPlatform.instance = null);
    tester.view.physicalSize = const Size(720, 340);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      GroveApp(
        repository: InMemoryGroveRepository(
          snapshot: const WorkspaceSnapshot(isInitialized: true),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final rail = find.byType(NavigationRail);
    expect(rail, findsOneWidget);
    expect(
      find.descendant(of: rail, matching: find.text('Today')),
      findsOneWidget,
    );
    final settings = find.descendant(of: rail, matching: find.text('Settings'));
    await tester.ensureVisible(settings);
    await tester.tap(settings);
    await tester.pumpAndSettle();
    expect(tester.widget<NavigationRail>(rail).selectedIndex, 3);
    expect(find.byKey(const ValueKey('log-work-button')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
