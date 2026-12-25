import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grove/models/work_entry.dart';
import 'package:grove/screens/insights_screen.dart';
import 'package:grove/theme/app_theme.dart';
import 'package:grove/widgets/activity_heatmap.dart';

final _today = DateTime(2026, 3, 8, 12);

WorkEntry _entry(String category, int minutes, {DateTime? day}) => WorkEntry(
  id: category,
  title: category,
  project: 'Grove',
  duration: Duration(minutes: minutes),
  date: day ?? _today,
  category: category,
);

Widget _wrap(Widget child, {bool dark = false, double scale = 1}) =>
    MaterialApp(
      theme: buildAppTheme(
        brightness: dark ? Brightness.dark : Brightness.light,
      ),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(scale),
          disableAnimations: true,
        ),
        child: child!,
      ),
      home: Scaffold(body: child),
    );

Future<void> _openMonth(WidgetTester tester) async {
  final button = find.widgetWithText(FilledButton, 'Month');
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'Insight comparison uses completed days but keeps the live total',
    (tester) async {
      final entries = [
        _entry('Build', 90, day: DateTime(2026, 3, 9)),
        _entry('Build', 90, day: DateTime(2026, 3, 10)),
        _entry('Build', 500, day: DateTime(2026, 3, 11)),
        _entry('Build', 60, day: DateTime(2026, 3, 2)),
        _entry('Build', 60, day: DateTime(2026, 3, 3)),
        _entry('Build', 200, day: DateTime(2026, 3, 4)),
        _entry('Build', 1000, day: DateTime(2026, 3, 8)),
        _entry('Build', 600, day: DateTime(2026, 2, 23)),
        _entry('Build', 60, day: DateTime(2026, 3, 1)),
      ];
      await tester.pumpWidget(
        _wrap(
          InsightsScreen(
            entries: entries,
            weekStartsMonday: true,
            weeklyGoalHours: 40,
            now: DateTime(2026, 3, 11, 12),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('1h ahead of last week'), findsOneWidget);
      final semantics = tester.ensureSemantics();
      for (final figure in ['This week\n3h', 'Last week\n2h']) {
        expect(find.bySemanticsLabel(figure), findsOneWidget);
      }
      semantics.dispose();
      expect(
        find.text("Both through Tuesday. Today's 8h 20m isn't counted yet."),
        findsOneWidget,
      );
      expect(find.text('Wednesday, 8h 20m'), findsOneWidget);
      expect(find.text('3h 46m over 3 active days'), findsOneWidget);
      expect(find.text('Completed-week average 11h'), findsOneWidget);

      await tester.tap(find.byTooltip('Previous week'));
      await tester.pumpAndSettle();
      expect(find.text('Mar 2 – 8'), findsOneWidget);
      expect(find.text('55% of current 40h goal'), findsOneWidget);
      expect(find.text('11h more than the week before'), findsOneWidget);
      expect(find.text('Week total'), findsOneWidget);
      expect(find.text('Week before'), findsOneWidget);
      expect(find.textContaining('Both through'), findsNothing);
      expect(find.text('Completed-week average 8h 15m'), findsOneWidget);
      await tester.tap(find.byTooltip('Next week'));
      await tester.pumpAndSettle();
      expect(find.text('Mar 9 – 15'), findsOneWidget);
      expect(find.text('1h ahead of last week'), findsOneWidget);
    },
  );

  testWidgets('Sunday-start comparison retains matching dates across DST', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        InsightsScreen(
          entries: [
            _entry('Build', 60, day: DateTime(2026, 3, 8, 12)),
            _entry('Build', 120, day: DateTime(2026, 3, 9, 12)),
            _entry('Build', 240, day: DateTime(2026, 3, 10, 12)),
            _entry('Build', 30, day: DateTime(2026, 3, 1, 12)),
            _entry('Build', 30, day: DateTime(2026, 3, 2, 12)),
            _entry('Build', 600, day: DateTime(2026, 3, 3, 12)),
          ],
          weekStartsMonday: false,
          now: DateTime(2026, 3, 10, 12),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('2h ahead of last week'), findsOneWidget);
  });

  testWidgets('week selection anchors a UTC clock to the local calendar', (
    tester,
  ) async {
    // Late Sunday in New York is already Monday UTC. The visible week must
    // still be the local Monday–Sunday week including that Sunday.
    final lateSunday = DateTime(2026, 3, 8, 23, 30).toUtc();
    await tester.pumpWidget(
      _wrap(
        InsightsScreen(
          entries: [
            _entry('Build', 60, day: DateTime(2026, 3, 7)),
            _entry('Build', 30, day: DateTime(2026, 2, 28)),
            _entry('Build', 300, day: DateTime(2026, 3, 8)),
          ],
          weekStartsMonday: true,
          now: lateSunday,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Mar 2 – 8'), findsOneWidget);
    expect(find.text('30m ahead of last week'), findsOneWidget);
    expect(
      find.text("Both through Saturday. Today's 5h isn't counted yet."),
      findsOneWidget,
    );
  });

  testWidgets('same-week midnight refresh compares only newly completed days', (
    tester,
  ) async {
    final entries = [
      _entry('Build', 300, day: DateTime(2026, 3, 9)),
      _entry('Build', 60, day: DateTime(2026, 3, 2)),
    ];
    Future<void> render(DateTime now) async {
      await tester.pumpWidget(
        _wrap(
          InsightsScreen(entries: entries, weekStartsMonday: true, now: now),
        ),
      );
      await tester.pumpAndSettle();
    }

    await render(DateTime(2026, 3, 9, 23));
    expect(find.textContaining('last week'), findsNothing);
    await render(DateTime(2026, 3, 10));
    expect(find.text('4h ahead of last week'), findsOneWidget);
  });

  testWidgets('a zero prior comparison period makes no comparison', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        InsightsScreen(
          entries: [
            _entry('Build', 75, day: DateTime(2026, 3, 9)),
            // Activity last Friday doesn't create a Monday baseline.
            _entry('Build', 900, day: DateTime(2026, 3, 6)),
          ],
          weekStartsMonday: true,
          now: DateTime(2026, 3, 10, 12),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('1h 15m logged this week'), findsOneWidget);
    expect(find.text('1 entry on 1 day.'), findsOneWidget);
    expect(find.textContaining('last week'), findsNothing);
  });

  testWidgets('weekday averages count completed occurrences, not future days', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        InsightsScreen(
          entries: [
            _entry('Build', 240, day: DateTime(2026, 3, 4)),
            _entry('Build', 1000, day: DateTime(2026, 3, 11)),
          ],
          weekStartsMonday: true,
          now: DateTime(2026, 3, 11, 12),
        ),
      ),
    );
    await tester.scrollUntilVisible(find.text('Weekday pattern'), 300);
    expect(find.text('Average per weekday · Feb 9 – Mar 10'), findsOneWidget);
    final labels = tester
        .widgetList<Semantics>(find.byType(Semantics))
        .map((widget) => widget.properties.label);
    expect(labels, contains('Wed average 60 minutes'));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'breakdown drill-down retains the final civil day on a DST week',
    (tester) async {
      DateTime? observedFrom;
      DateTime? observedThrough;
      String? observedCategory;
      await tester.pumpWidget(
        _wrap(
          InsightsScreen(
            entries: [_entry('Build', 45)],
            weekStartsMonday: true,
            now: _today,
            onOpenTimelineFiltered: ({category, project, from, through}) {
              observedCategory = category;
              observedFrom = from;
              observedThrough = through;
            },
          ),
        ),
      );
      await tester.scrollUntilVisible(find.text('Build').last, 350);
      await tester.ensureVisible(find.text('Build').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Build').last);
      expect(observedCategory, 'Build');
      expect(observedFrom, DateTime(2026, 3, 2));
      expect(observedThrough, DateTime(2026, 3, 8));
    },
  );

  testWidgets('the conclusion stays plain when a week is empty or level', (
    tester,
  ) async {
    Future<void> expectConclusion(
      List<WorkEntry> entries,
      String headline,
      String explanation,
    ) async {
      await tester.pumpWidget(
        _wrap(
          InsightsScreen(
            entries: entries,
            weekStartsMonday: true,
            now: DateTime(2026, 3, 11, 12),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(headline), findsOneWidget);
      expect(find.text(explanation), findsOneWidget);
    }

    final lastWeek = _entry('Build', 60, day: DateTime(2026, 3, 2));
    await expectConclusion(
      [],
      'Nothing logged yet this week',
      'Your work shows up here as you log it.',
    );
    await expectConclusion(
      [lastWeek],
      'Nothing logged yet this week',
      'Last week had 1h by Tuesday.',
    );
    await expectConclusion(
      [lastWeek, _entry('Build', 60, day: DateTime(2026, 3, 10))],
      'Level with last week',
      'Both through Tuesday.',
    );
    await expectConclusion(
      [lastWeek, _entry('Build', 45, day: DateTime(2026, 3, 9))],
      '15m behind last week',
      'Both through Tuesday.',
    );
  });

  testWidgets('grouping by project recolors the chart to match', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        InsightsScreen(
          entries: [
            _entry('Build', 60),
            _entry('Learning', 30),
            _entry('Meetings', 30).copyWith(project: 'Client work'),
          ],
          weekStartsMonday: true,
          now: _today,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final g = Theme.of(tester.element(find.byType(InsightsScreen))).grove;
    List<Color?> chartColors() => [
      for (final block
          in find
              .descendant(
                of: find.byKey(const Key('weekly-chart-plot')),
                matching: find.descendant(
                  of: find.byType(AnimatedContainer),
                  matching: find.byType(DecoratedBox),
                ),
              )
              .evaluate())
        ((block.widget as DecoratedBox).decoration as BoxDecoration).color,
    ];
    expect(chartColors(), [
      g.category('Learning').solid,
      g.category('Meetings').solid,
      g.category('Build').solid,
    ]);
    final grouping = find.text('By category');
    await tester.ensureVisible(grouping);
    await tester.pumpAndSettle();
    await tester.tap(grouping);
    await tester.pumpAndSettle();
    await tester.tap(find.text('By project'));
    await tester.pumpAndSettle();
    expect(find.text('Client work'), findsOneWidget);
    expect(chartColors(), [
      g.projectColor('Client work'),
      g.projectColor('Grove'),
    ]);
  });

  testWidgets('a result from an obsolete query cannot replace local Insights', (
    tester,
  ) async {
    final pending = Completer<List<WorkEntry>>();
    await tester.pumpWidget(
      _wrap(
        InsightsScreen(
          entries: [_entry('Build', 35)],
          weekStartsMonday: true,
          now: _today,
          queryEntries: ({from, through, project, category, search}) =>
              pending.future,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.pumpWidget(
      _wrap(
        InsightsScreen(
          entries: [_entry('Build', 35)],
          weekStartsMonday: true,
          now: _today,
        ),
      ),
    );
    pending.complete([_entry('Learning', 190)]);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Build'), 220);
    await tester.pumpAndSettle();
    expect(find.text('35m logged this week'), findsOneWidget);
    expect(find.text('Learning'), findsNothing);
  });

  testWidgets('month grid is readable and drills into a full-size day', (
    tester,
  ) async {
    final selected = <DateTime>[];
    await tester.pumpWidget(
      _wrap(
        InsightsScreen(
          entries: [_entry('Build', 765)],
          weekStartsMonday: true,
          now: _today,
          onOpenTimelineFiltered: ({from, through, category, project}) {
            expect(from, through);
            selected.add(from!);
          },
        ),
      ),
    );
    await _openMonth(tester);
    final day = find.byKey(const ValueKey('month-day-2026-3-8'));
    await tester.ensureVisible(day);
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: day, matching: find.byType(Text)),
      findsOneWidget,
    );
    expect(tester.getSize(day).width, greaterThanOrEqualTo(48));
    expect(tester.getSize(day).height, greaterThanOrEqualTo(48));
    final tooltip = tester.widget<Tooltip>(
      find.descendant(of: day, matching: find.byType(Tooltip)),
    );
    expect(tooltip.message, 'Today · 12h 45m');
    await tester.tap(day);
    await tester.pumpAndSettle();
    expect(selected, [DateTime(2026, 3, 8)]);
    expect(day, findsNothing, reason: 'The sheet makes way for Timeline');
  });

  testWidgets('320dp month view switches from undersized cells to day rows', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final semantics = tester.ensureSemantics();
    try {
      final selected = <DateTime>[];
      await tester.pumpWidget(
        _wrap(
          InsightsScreen(
            entries: [_entry('Build', 765)],
            weekStartsMonday: true,
            now: _today,
            onOpenTimelineFiltered: ({from, through, category, project}) {
              expect(from, through);
              selected.add(from!);
            },
          ),
        ),
      );
      await _openMonth(tester);
      final day = find.bySemanticsLabel(RegExp('Today, Sunday.*March 8')).last;
      await tester.ensureVisible(day);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('month-day-2026-3-8')), findsNothing);
      expect(tester.getSize(day).width, greaterThanOrEqualTo(48));
      await tester.tap(day);
      expect(selected, [DateTime(2026, 3, 8)]);
    } finally {
      semantics.dispose();
    }
  });

  for (final dark in [false, true]) {
    testWidgets('large text can open a full-date chart row at 320dp ($dark)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final handle = tester.ensureSemantics();
      try {
        final selected = <DateTime>[];
        await tester.pumpWidget(
          _wrap(
            InsightsScreen(
              entries: [_entry('Build', 765)],
              weekStartsMonday: true,
              now: _today,
              onOpenTimelineFiltered: ({category, project, from, through}) {
                expect(from, through);
                selected.add(from!);
              },
            ),
            dark: dark,
            scale: 2,
          ),
        );
        final list = find.byKey(const Key('weekly-chart-day-list'));
        await tester.scrollUntilVisible(list, 250);
        final day = find.descendant(
          of: list,
          matching: find.bySemanticsLabel(RegExp('Today, Sunday.*March 8')),
        );
        await tester.scrollUntilVisible(day.hitTestable(), 180);
        await tester.pumpAndSettle();
        expect(day.hitTestable(), findsOneWidget);
        await tester.tap(day);
        expect(selected, [DateTime(2026, 3, 8)]);

        await _openMonth(tester);
        final monthDay = find
            .bySemanticsLabel(RegExp('Today, Sunday.*March 8'))
            .last;
        await tester.ensureVisible(monthDay);
        await tester.pumpAndSettle();
        expect(monthDay.hitTestable(), findsOneWidget);
        await tester.tap(monthDay);
        expect(selected, List.filled(2, DateTime(2026, 3, 8)));
        expect(tester.takeException(), isNull);
      } finally {
        handle.dispose();
      }
    });
  }

  testWidgets(
    'activity heatmap offers readable totals on a short large-text phone',
    (tester) async {
      tester.view.physicalSize = const Size(320, 540);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _wrap(
          Builder(
            builder: (context) => Center(
              child: FilledButton(
                onPressed: () => showActivityHeatmap(context, [
                  _entry('Build', 45),
                ], now: _today),
                child: const Text('Open activity'),
              ),
            ),
          ),
          scale: 2,
        ),
      );
      await tester.tap(find.text('Open activity'));
      await tester.pumpAndSettle();
      expect(find.textContaining('March 8'), findsOneWidget);
      expect(find.text('45m'), findsOneWidget);
      expect(
        find.byKey(const Key('heatmap-display-toggle')).hitTestable(),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('heatmap-display-toggle')));
      await tester.pumpAndSettle();
      expect(find.byType(Tooltip), findsNWidgets(84));
      expect(tester.takeException(), isNull);
    },
  );
}
