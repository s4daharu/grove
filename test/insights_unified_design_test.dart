import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grove/models/work_entry.dart';
import 'package:grove/screens/insights_screen.dart';
import 'package:grove/theme/app_theme.dart';

final _now = DateTime(2026, 11, 12, 12);
const _longProject =
    'An unusually long project name that must stay readable in Insights';

WorkEntry _entry(int day, int minutes, {String project = 'Grove'}) => WorkEntry(
  id: '$day-$minutes',
  title: 'A work session',
  project: project,
  category: 'Build',
  date: DateTime(2026, 11, day),
  duration: Duration(minutes: minutes),
);

Future<void> _mount(
  WidgetTester tester, {
  required List<WorkEntry> entries,
  Brightness brightness = Brightness.light,
  double width = 390,
  double scale = 1,
  bool monday = true,
  int goal = 0,
  void Function({
    String? category,
    String? project,
    DateTime? from,
    DateTime? through,
  })?
  onFilter,
}) async {
  tester.view.physicalSize = Size(width, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(brightness: brightness),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations: true,
          textScaler: TextScaler.linear(scale),
        ),
        child: child!,
      ),
      home: Scaffold(
        body: InsightsScreen(
          entries: entries,
          weekStartsMonday: monday,
          weeklyGoalHours: goal,
          now: _now,
          onOpenTimelineFiltered: onFilter,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  for (final brightness in Brightness.values) {
    testWidgets('weekly progress uses the shared accent ($brightness)', (
      tester,
    ) async {
      await _mount(
        tester,
        brightness: brightness,
        entries: [_entry(9, 30), _entry(12, 210)],
        goal: 40,
      );
      final progress = tester.widget<LinearProgressIndicator>(
        find.byWidgetPredicate(
          (widget) =>
              widget is LinearProgressIndicator &&
              widget.semanticsLabel == 'Weekly goal progress',
        ),
      );
      final tokens = Theme.of(tester.element(find.text('THIS WEEK'))).grove;
      expect(progress.value, .1);
      expect(progress.color, tokens.brand);
      expect(find.text('10% of 40h goal'), findsOneWidget);
      expect(find.text('4h'), findsWidgets);
    });
  }

  testWidgets('daily rhythm shows readable days and a real hours scale', (
    tester,
  ) async {
    final selected = <(DateTime?, DateTime?)>[];
    final handle = tester.ensureSemantics();
    try {
      await _mount(
        tester,
        monday: false,
        entries: [_entry(8, 180), _entry(9, 90), _entry(14, 200)],
        onFilter: ({category, project, from, through}) =>
            selected.add((from, through)),
      );

      final plot = find.byKey(const Key('weekly-chart-plot'));
      expect(find.text('Hours logged'), findsOneWidget);
      final sunday = find.descendant(of: plot, matching: find.text('Sun'));
      final monday = find.descendant(of: plot, matching: find.text('Mon'));
      expect(
        tester.getCenter(sunday).dx,
        lessThan(tester.getCenter(monday).dx),
      );
      for (final tick in ['0h', '1h', '2h', '3h']) {
        expect(
          find.descendant(of: plot, matching: find.text(tick)),
          findsWidgets,
        );
      }
      final loggedSunday = find.descendant(
        of: plot,
        matching: find.bySemanticsLabel(RegExp(r'Sunday.*November 8')),
      );
      expect(tester.getSemantics(loggedSunday).value, '3h');
      final loggedMonday = find.descendant(
        of: plot,
        matching: find.bySemanticsLabel(RegExp(r'Monday.*November 9')),
      );
      Size barSize(Finder day) => tester.getSize(
        find.descendant(of: day, matching: find.byType(AnimatedContainer)),
      );
      expect(barSize(loggedSunday).height, 2 * barSize(loggedMonday).height);
      await tester.tap(loggedSunday);
      expect(selected, [(DateTime(2026, 11, 8), DateTime(2026, 11, 8))]);
      final laterSaturday = find.descendant(
        of: plot,
        matching: find.bySemanticsLabel(RegExp(r'Saturday.*November 14')),
      );
      expect(tester.getSemantics(laterSaturday).value, 'Upcoming');
    } finally {
      handle.dispose();
    }
  });

  testWidgets('a long project stays readable and filters the selected week', (
    tester,
  ) async {
    final selected = <(String?, DateTime?, DateTime?)>[];
    await _mount(
      tester,
      width: 320,
      scale: 2,
      entries: [
        _entry(9, 121, project: _longProject),
        _entry(12, 60),
      ],
      onFilter: ({category, project, from, through}) =>
          selected.add((project, from, through)),
    );
    await tester.scrollUntilVisible(find.text('Project').hitTestable(), 170);
    await tester.tap(find.text('Project').hitTestable());
    await tester.pumpAndSettle();
    final label = find.text(_longProject).hitTestable();
    await tester.scrollUntilVisible(label, 140);
    final title = tester.widget<Text>(label);
    expect(title.maxLines, isNull);
    expect(title.overflow, isNot(TextOverflow.ellipsis));
    await tester.tap(label);
    expect(selected, [
      (_longProject, DateTime(2026, 11, 9), DateTime(2026, 11, 15)),
    ]);
    expect(tester.takeException(), isNull);
  });
}
