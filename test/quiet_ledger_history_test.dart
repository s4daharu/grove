import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grove/models/work_entry.dart';
import 'package:grove/screens/insights_screen.dart';
import 'package:grove/screens/timeline_screen.dart';
import 'package:grove/theme/app_theme.dart';
import 'package:grove/widgets/ui/day_mix_bar.dart';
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

Future<void> _filterByPlanning(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Filters'));
  await tester.pumpAndSettle();
  final planning = find.widgetWithText(ChoiceChip, 'Planning');
  await tester.ensureVisible(planning);
  await tester.pumpAndSettle();
  await tester.tap(planning);
  await tester.pumpAndSettle();
  await tester.tap(find.text('Show 1 entry'));
  await tester.pumpAndSettle();
}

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
    expect(days, hasLength(2), reason: 'Empty days have no block');
    expect(days[0], greaterThan(0));
    expect(days[1], closeTo(2 * days[0], 0.001));
    final weeks = heights(find.bySemanticsLabel(RegExp('Last four weeks:')));
    expect(weeks, hasLength(4));
    expect(weeks.take(2), [0, 0]);
    expect(weeks[2], closeTo(2 * weeks[3], 0.001));
    expect(find.byKey(const Key('ledger-goal-ticks')), findsNothing);
  });

  for (final brightness in Brightness.values) {
    testWidgets(
      'Timeline names recent days and filters from one button ($brightness)',
      (tester) async {
        await _pump(tester, _timeline(), brightness);
        expect(find.text('Today'), findsOneWidget);
        expect(find.byType(WorkEntryTile), findsNWidgets(2));
        expect(find.byType(DayMixBar), findsOneWidget);
        expect(find.byType(GroveCard), findsNothing);
        expect(find.byTooltip('Export CSV'), findsOneWidget);
        // The day already shows its total; a summary would only repeat it.
        expect(find.text('2 entries'), findsNothing);
        expect(find.text('Clear all'), findsNothing);

        await _filterByPlanning(tester);
        expect(find.text('45m total'), findsOneWidget);
        expect(find.text('Build review'), findsNothing);
        await tester.tap(find.text('Clear all'));
        await tester.pumpAndSettle();
        expect(find.text('Build review'), findsOneWidget);
        expect(find.text('45m total'), findsNothing);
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
        tester.widget<Text>(find.text('Where time went')).style?.fontFamily,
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
        await _filterByPlanning(tester);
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
        await tester.tap(row);
        await tester.pumpAndSettle();
        expect(find.text('Sprint planning'), findsNWidgets(2));
        expect(find.text('Edit'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('Timeline bars share a scale and one category order', (
    tester,
  ) async {
    WorkEntry entry(String id, String category, int daysAgo, int minutes) =>
        _entries.first.copyWith(
          id: id,
          category: category,
          date: DateTime(2026, 12, 17 - daysAgo),
          duration: Duration(minutes: minutes),
        );
    await _pump(
      tester,
      TimelineScreen(
        entries: [
          entry('a', 'Planning', 0, 60),
          entry('b', 'Build', 0, 60),
          entry('c', 'Build', 0, 60),
          entry('d', 'Build', 1, 360),
          entry('e', 'Meetings', 2, 30),
        ],
        projects: const ['Studio'],
        dayLabelNow: _today,
        onEditEntry: (_) {},
        onDeleteEntry: (_) {},
      ),
      Brightness.light,
    );
    expect(find.text('Yesterday'), findsOneWidget);
    expect(find.text('Tue, Dec 15'), findsOneWidget);
    // Entries of one category merge into a single part of the bar.
    expect(find.bySemanticsLabel('Build 2h, Planning 1h'), findsOneWidget);
    List<double> widths(int day) => [
      for (final part
          in find
              .descendant(
                of: find.byType(DayMixBar).at(day),
                matching: find.byType(Container),
              )
              .evaluate())
        part.size!.width,
    ];
    final fullWidth = widths(1).single;
    expect(widths(0), hasLength(2));
    expect(widths(0).first, greaterThan(widths(0).last));
    expect(widths(0).fold(2.0, (sum, w) => sum + w), closeTo(fullWidth / 2, 1));
    expect(widths(2).single, closeTo(fullWidth / 12, 1));
  });

  testWidgets('Timeline explains an empty project and names the dates', (
    tester,
  ) async {
    await _pump(
      tester,
      TimelineScreen(
        entries: _entries,
        projects: const ['Grove', 'Unused'],
        dayLabelNow: _today,
        onEditEntry: (_) {},
        onDeleteEntry: (_) {},
      ),
      Brightness.light,
    );
    final state = tester.state<TimelineScreenState>(
      find.byType(TimelineScreen),
    );
    state.applyFilter(project: 'Unused');
    await tester.pumpAndSettle();
    expect(find.text('No matching entries'), findsOneWidget);
    expect(find.textContaining('Log your first entry'), findsNothing);
    for (final (from, label) in [
      (_today, 'Today'),
      (DateTime(2026, 12, 14), 'Dec 14 – Dec 17'),
      (DateTime(2025, 12, 30), 'Dec 30, 2025 – Dec 17'),
    ]) {
      state.applyFilter(from: from, through: _today);
      await tester.pumpAndSettle();
      expect(find.widgetWithText(InputChip, label), findsOneWidget);
    }
  });

  testWidgets('Timeline filter sheet marks the chosen dates', (tester) async {
    await _pump(tester, _timeline(), Brightness.light);
    bool isSelected(String label) => tester
        .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, label))
        .selected;
    await tester.tap(find.byTooltip('Filters'));
    await tester.pumpAndSettle();
    expect(isSelected('Any date'), isTrue);
    await tester.ensureVisible(find.text('Last 7 days'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Last 7 days'));
    await tester.pumpAndSettle();
    expect(isSelected('Last 7 days'), isTrue);
    expect(isSelected('Any date'), isFalse);
    expect(isSelected('Custom…'), isFalse);
  });
}
