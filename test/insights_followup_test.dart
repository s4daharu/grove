import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grove/models/work_entry.dart';
import 'package:grove/screens/insights_screen.dart';
import 'package:grove/theme/app_theme.dart';
import 'package:grove/widgets/activity_heatmap.dart';
import 'package:grove/widgets/donut_chart.dart';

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

void main() {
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

  testWidgets(
    'selected donut identity survives reordered totals, not the old index',
    (tester) async {
      Widget insights(List<WorkEntry> entries) => _wrap(
        InsightsScreen(entries: entries, weekStartsMonday: true, now: _today),
      );
      await tester.pumpWidget(
        insights([_entry('Build', 75), _entry('Learning', 20)]),
      );
      await tester.scrollUntilVisible(find.byType(DonutChart), 220);
      await tester.pumpAndSettle();
      DonutChart chart() => tester.widget<DonutChart>(find.byType(DonutChart));
      expect(chart().segments.first.label, 'Build');
      chart().onSegmentSelected!.call(0);
      await tester.pumpAndSettle();
      await tester.pumpWidget(
        insights([_entry('Build', 75), _entry('Learning', 90)]),
      );
      await tester.pumpAndSettle();
      expect(chart().segments.first.label, 'Learning');
      expect(chart().segments[chart().selectedIndex!].label, 'Build');
      await tester.pumpWidget(insights([_entry('Learning', 90)]));
      await tester.pumpAndSettle();
      expect(chart().selectedIndex, isNull);
    },
  );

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
    await tester.scrollUntilVisible(find.byType(DonutChart), 220);
    await tester.pumpAndSettle();
    final chart = tester.widget<DonutChart>(find.byType(DonutChart));
    expect(chart.totalMinutes, 35);
    expect(chart.segments.single.label, 'Build');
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

        final monthDay = find
            .bySemanticsLabel(RegExp('Today, Sunday.*March 8'))
            .last;
        await tester.scrollUntilVisible(monthDay.hitTestable(), 240);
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
