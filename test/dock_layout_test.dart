import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grove/data/grove_repository.dart';
import 'package:grove/main.dart';
import 'package:grove/models/work_entry.dart';
import 'package:grove/screens/home_screen.dart';
import 'package:grove/widgets/timer_mini_player.dart';
import 'package:grove/widgets/ui/grove_nav_bar.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

final _dock = find.byType(GroveNavBar);
final _mini = find.byType(TimerMiniPlayer);
final _viewport = find.byType(Viewport).first;

Future<void> _openPhone(
  WidgetTester tester, {
  required Size size,
  required double scale,
  required double bottom,
  double gesture = 0,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.view.padding = FakeViewPadding(
    top: 24,
    bottom: bottom,
    right: size.width > size.height ? 44 : 0,
  );
  tester.view.viewPadding = tester.view.padding;
  tester.view.systemGestureInsets = FakeViewPadding(bottom: gesture);
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  addTearDown(tester.view.reset);
  SharedPreferencesAsyncPlatform.instance =
      InMemorySharedPreferencesAsync.empty();
  addTearDown(() => SharedPreferencesAsyncPlatform.instance = null);

  final today = DateTime.now();
  await tester.pumpWidget(
    GroveApp(
      repository: InMemoryGroveRepository(
        snapshot: WorkspaceSnapshot(
          entries: List.generate(
            12,
            (index) => WorkEntry(
              id: 'entry-$index',
              title: 'Work $index',
              project: 'Grove',
              category: 'Build',
              duration: const Duration(minutes: 30),
              date: today,
            ),
          ),
          projects: const ['Grove'],
          isInitialized: true,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _scrollToEnd(WidgetTester tester) async {
  final position = tester
      .state<ScrollableState>(find.byType(Scrollable).first)
      .position;
  // Lazy lists can revise their estimated length while materializing the tail.
  for (var attempt = 0; attempt < 4 && position.extentAfter > 0; attempt++) {
    position.jumpTo(position.maxScrollExtent);
    await tester.pumpAndSettle();
  }
  expect(position.extentAfter, 0);
}

void main() {
  setUpAll(() async {
    await (FontLoader(
      'Inter',
    )..addFont(rootBundle.load('assets/fonts/Inter-Variable.ttf'))).load();
  });

  for (final (size, scale, bottom, gesture, expectedGap) in const [
    (Size(320, 640), 2.0, 48.0, 0.0, 48.0),
    (Size(360, 720), 1.0, 24.0, 32.0, 32.0),
    (Size(390, 844), 1.0, 0.0, 0.0, 8.0),
    (Size(568, 320), 2.0, 24.0, 24.0, 24.0),
  ]) {
    testWidgets('dock reserves space on all tabs at $size / $scale×', (
      tester,
    ) async {
      await _openPhone(
        tester,
        size: size,
        scale: scale,
        bottom: bottom,
        gesture: gesture,
      );
      final workspace = tester
          .widget<HomeScreen>(find.byType(HomeScreen))
          .workspace;

      Future<void> checkTab(int index, {required bool active}) async {
        tester.widget<GroveNavBar>(_dock).onSelect(index);
        await tester.pumpAndSettle();
        final chrome = find.descendant(
          of: _dock,
          matching: find.byType(GroveNavigationChrome),
        );
        expect(tester.getBottomRight(chrome).dy, size.height - expectedGap);
        expect(
          find.byKey(const ValueKey('log-work-button')).hitTestable(),
          findsOneWidget,
        );
        expect(_mini, active ? findsOneWidget : findsNothing);
        if (active) {
          expect(tester.getBottomRight(_mini).dy, tester.getTopLeft(_dock).dy);
          expect(find.byTooltip('Resume timer').hitTestable(), findsOneWidget);
        }
        final bodyBottom = tester.getTopLeft(active ? _mini : _dock).dy;
        expect(tester.getBottomRight(_viewport).dy, closeTo(bodyBottom, .01));
        expect(MediaQuery.paddingOf(tester.element(_viewport)).bottom, 0);
        expect(tester.getSize(_viewport).height, greaterThanOrEqualTo(96));
        if (active) {
          final miniChrome = find.descendant(
            of: _mini,
            matching: find.byType(GroveNavigationChrome),
          );
          expect(
            tester.getTopRight(miniChrome).dx,
            lessThanOrEqualTo(size.width - tester.view.padding.right),
          );
        }
        await _scrollToEnd(tester);
        // The final gutter is for the content, not a second copy of the dock.
        if (index == 0) {
          final list = tester.widget<ListView>(find.byType(ListView).first);
          expect(list.padding!.resolve(TextDirection.ltr).bottom, 24);
        } else if (index == 1) {
          final footers = tester.widgetList<SliverToBoxAdapter>(
            find.byType(SliverToBoxAdapter),
          );
          expect((footers.last.child! as SizedBox).height, 28);
        } else {
          final paddings = tester.widgetList<SliverPadding>(
            find.byType(SliverPadding),
          );
          expect(
            paddings.map(
              (widget) => widget.padding.resolve(TextDirection.ltr).bottom,
            ),
            contains(28.0),
          );
        }
        expect(tester.takeException(), isNull);
      }

      for (var tab = 0; tab < 4; tab++) {
        await checkTab(tab, active: false);
      }
      workspace.startTimer();
      workspace.pauseTimer();
      await tester.pumpAndSettle();
      for (var tab = 0; tab < 4; tab++) {
        await checkTab(tab, active: true);
      }
      workspace.resetTimer();
      await tester.pumpAndSettle();
      await checkTab(0, active: false);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets(
    'Timeline keeps input focus as the keyboard reduces body height',
    (tester) async {
      await _openPhone(
        tester,
        size: const Size(320, 640),
        scale: 2,
        bottom: 24,
      );
      await tester.tap(find.byIcon(Icons.format_list_bulleted_outlined));
      await tester.pumpAndSettle();
      final search = find.byKey(const ValueKey('timeline-search'));
      await tester.tap(search);
      await tester.pumpAndSettle();
      tester.view.viewInsets = const FakeViewPadding(bottom: 280);
      await tester.pumpAndSettle();
      final editable = find.descendant(
        of: search,
        matching: find.byType(EditableText),
      );
      expect(tester.widget<EditableText>(editable).focusNode.hasFocus, isTrue);
      expect(search.hitTestable(), findsOneWidget);
      tester.testTextInput.enterText('Work 11');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(tester.widget<EditableText>(editable).controller.text, 'Work 11');
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expect(tester.widget<EditableText>(editable).focusNode.hasFocus, isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  for (final size in const [Size(320, 640), Size(568, 320)]) {
    testWidgets(
      'last Timeline entry stays reachable at $size / 2× with timer',
      (tester) async {
        await _openPhone(tester, size: size, scale: 2, bottom: 48);
        final workspace = tester
            .widget<HomeScreen>(find.byType(HomeScreen))
            .workspace;
        workspace.startTimer();
        workspace.pauseTimer();
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.format_list_bulleted_outlined));
        await tester.pumpAndSettle();
        await _scrollToEnd(tester);
        final last = find.text('Work 11');
        // A full row can be taller than a short viewport; scroll its title
        // into view rather than assuming the whole row fits at once.
        await tester.ensureVisible(last);
        await tester.pumpAndSettle();
        expect(last.hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}
