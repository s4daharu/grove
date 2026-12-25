import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grove/models/work_entry.dart';
import 'package:grove/screens/insights_screen.dart';
import 'package:grove/screens/timeline_screen.dart';
import 'package:grove/theme/app_theme.dart';
import 'package:grove/widgets/ui/grove_card.dart';
import 'package:grove/widgets/work_entry_tile.dart';

final _today = DateTime(2026, 12, 17);
final _entries = [
  WorkEntry(
    id: 'a',
    title: 'Build review',
    project: 'Studio',
    category: 'Build',
    date: _today,
    duration: const Duration(minutes: 90),
  ),
  WorkEntry(
    id: 'b',
    title: 'Sprint planning',
    project: 'Grove',
    category: 'Planning',
    date: _today,
    duration: const Duration(minutes: 45),
  ),
];

Future<void> _pump(
  WidgetTester tester,
  Widget body,
  Brightness brightness, {
  double width = 390,
  double scale = 1,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 828);
  addTearDown(tester.view.reset);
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
      home: Scaffold(body: body),
    ),
  );
  await tester.pumpAndSettle();
}

Widget _timeline() => TimelineScreen(
  entries: _entries,
  projects: const ['Grove', 'Studio'],
  dayLabelNow: _today,
  onEditEntry: (_) {},
  onDeleteEntry: (_) {},
);

void main() {
  testWidgets('Quiet ledger plots zero and one-minute logs proportionally', (
    tester,
  ) async {
    await _pump(
      tester,
      InsightsScreen(
        entries: [
          for (final (offset, minutes) in [(1, 1), (0, 2), (7, 6)])
            _entries.first.copyWith(
              id: 'offset-$offset',
              date: DateTime(2026, 12, 17 - offset),
              duration: Duration(minutes: minutes),
            ),
        ],
        weekStartsMonday: true,
        now: _today,
      ),
      Brightness.light,
    );
    List<double> heights(Finder scope) => [
      for (final bar
          in find
              .descendant(of: scope, matching: find.byType(AnimatedContainer))
              .evaluate())
        bar.size!.height,
    ];
    final days = heights(find.byKey(const Key('weekly-chart-plot')));
    expect(days, hasLength(7));
    expect(days[0], 0);
    expect(days[2], greaterThan(0));
    expect(days[3], closeTo(2 * days[2], 0.001));
    final weeks = heights(find.bySemanticsLabel(RegExp('Last four weeks:')));
    expect(weeks, hasLength(4));
    expect(weeks.take(2), [0, 0]);
    expect(weeks[2], closeTo(2 * weeks[3], 0.001));
    expect(find.byKey(const Key('ledger-goal-ticks')), findsNothing);
  });

  for (final brightness in Brightness.values) {
    testWidgets(
      'Ledger dates, joined rows and category selection ($brightness)',
      (tester) async {
        await _pump(tester, _timeline(), brightness);
        expect(find.text('Thu, Dec 17'), findsOneWidget);
        final rows = tester.widgetList<WorkEntryTile>(
          find.byType(WorkEntryTile),
        );
        expect(rows, hasLength(2));
        expect(rows.first.showTimelineNode, isTrue);
        expect(rows.first.isFirstInGroup, isTrue);
        expect(rows.last.isLastInGroup, isTrue);
        expect(find.byType(GroveCard), findsNothing);
        expect(find.text('Export'), findsOneWidget);
        expect(find.text('Filters'), findsOneWidget);
        await tester.tap(find.text('All categories').hitTestable());
        await tester.pumpAndSettle();
        await tester.tap(find.text('Planning').hitTestable());
        await tester.pumpAndSettle();
        expect(find.text('45m total'), findsOneWidget);
        expect(find.text('Build review'), findsNothing);
        final remaining = tester.widget<WorkEntryTile>(
          find.byType(WorkEntryTile),
        );
        expect(remaining.isFirstInGroup && remaining.isLastInGroup, isTrue);
        await tester.tap(find.text('Clear all'));
        await tester.pumpAndSettle();
        expect(find.text('2h 15m total'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('Ledger goal ticks and unboxed Insights ($brightness)', (
      tester,
    ) async {
      await _pump(
        tester,
        InsightsScreen(
          entries: _entries,
          weekStartsMonday: true,
          now: _today,
          weeklyGoalHours: 2,
        ),
        brightness,
      );
      expect(find.byType(GroveCard), findsNothing);
      final meter = find.byKey(const Key('ledger-goal-ticks'));
      expect(meter, findsOneWidget);
      final progress = tester.widget<LinearProgressIndicator>(
        find.descendant(
          of: meter,
          matching: find.byType(LinearProgressIndicator),
        ),
      );
      expect(progress.value, 1);
      expect(progress.semanticsLabel, 'Weekly goal progress');
      expect(find.text('113% of 2h goal'), findsOneWidget);
      expect(
        tester.widget<Text>(find.text('Daily rhythm')).style?.fontFamily,
        'Red Hat Display',
      );
      expect(
        tester.getTopLeft(find.text('Build')).dy,
        lessThan(tester.getTopLeft(find.text('Planning')).dy),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'Ledger filters and exact duration fit at 320dp with 200% text ($brightness)',
      (tester) async {
        await _pump(tester, _timeline(), brightness, width: 320, scale: 2);
        final category = find.text('All categories').hitTestable();
        await tester.scrollUntilVisible(
          category,
          100,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(category);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Planning').hitTestable());
        await tester.pumpAndSettle();
        expect(find.text('45m total'), findsOneWidget);
        final row = find.byType(WorkEntryTile);
        await tester.scrollUntilVisible(
          row.hitTestable(),
          100,
          scrollable: find.byType(Scrollable).first,
        );
        expect(
          find.descendant(of: row, matching: find.text('45m')),
          findsOneWidget,
        );
        final actions = find.byTooltip('Entry actions').hitTestable();
        await tester.scrollUntilVisible(
          actions,
          80,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(actions);
        await tester.pumpAndSettle();
        expect(find.text('Edit entry'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
