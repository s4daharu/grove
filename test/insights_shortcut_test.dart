import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grove/data/grove_repository.dart';
import 'package:grove/main.dart';
import 'package:grove/screens/insights_screen.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  testWidgets('Today weekly shortcut returns to the current week and top', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    addTearDown(() => SharedPreferencesAsyncPlatform.instance = null);
    await tester.pumpWidget(
      GroveApp(
        repository: InMemoryGroveRepository(
          snapshot: const WorkspaceSnapshot(isInitialized: true),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final weekLink = find.byWidgetPredicate(
      (widget) =>
          widget is Semantics &&
          widget.properties.label == 'Open weekly insights',
    );
    await tester.ensureVisible(weekLink);
    await tester.tap(weekLink);
    await tester.pumpAndSettle();
    expect(
      find.text('Nothing logged yet this week').hitTestable(),
      findsOneWidget,
    );
    await tester.tap(find.byTooltip('Previous week'));
    await tester.pumpAndSettle();
    expect(find.text('Nothing logged this week').hitTestable(), findsOneWidget);

    final view = find.descendant(
      of: find.byType(InsightsScreen),
      matching: find.byType(CustomScrollView),
    );
    await tester.drag(view, const Offset(0, -560));
    await tester.pumpAndSettle();
    expect(find.text('Nothing logged this week').hitTestable(), findsNothing);

    await tester.tap(find.byIcon(Icons.home_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.bar_chart_outlined));
    await tester.pumpAndSettle();
    // The normal tab switch keeps the historical browsing session.
    expect(
      tester
          .widget<IconButton>(
            find.byWidgetPredicate(
              (widget) => widget is IconButton && widget.tooltip == 'Next week',
            ),
          )
          .onPressed,
      isNotNull,
    );
    expect(find.text('Nothing logged this week').hitTestable(), findsNothing);
    await tester.tap(find.byIcon(Icons.home_outlined));
    await tester.pumpAndSettle();
    await tester.tap(weekLink);
    await tester.pumpAndSettle();
    expect(
      find.text('Nothing logged yet this week').hitTestable(),
      findsOneWidget,
    );
    expect(
      tester
          .widget<IconButton>(
            find.byWidgetPredicate(
              (widget) => widget is IconButton && widget.tooltip == 'Next week',
            ),
          )
          .onPressed,
      isNull,
    );

    // An earlier week on Today opens that same week.
    await tester.tap(find.byIcon(Icons.home_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Previous week'));
    await tester.pumpAndSettle();
    await tester.tap(weekLink);
    await tester.pumpAndSettle();
    expect(find.text('Nothing logged this week').hitTestable(), findsOneWidget);
  });
}
