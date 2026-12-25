import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grove/app_info.dart';
import 'package:grove/models/work_entry.dart';
import 'package:grove/screens/timeline_screen.dart';
import 'package:grove/theme/app_theme.dart';
import 'package:grove/widgets/work_entry_editor.dart';
import 'package:grove/widgets/ui/grove_sheet.dart';
import 'package:grove/screens/insights_screen.dart';
import 'package:grove/widgets/activity_heatmap.dart';
import 'package:grove/widgets/work_entry_tile.dart';
import 'package:grove/data/grove_repository.dart';
import 'package:grove/screens/workspace_controller.dart';
import 'package:grove/screens/home_screen.dart';
import 'package:grove/main.dart';

Widget _host(Widget child, {double keyboard = 0, double scale = 1}) =>
    MaterialApp(
      theme: buildAppTheme(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations: true,
          textScaler: TextScaler.linear(scale),
          viewInsets: EdgeInsets.only(bottom: keyboard),
        ),
        child: child!,
      ),
      home: Scaffold(body: child),
    );

Widget _editorButton() => Builder(
  builder: (context) => FilledButton(
    onPressed: () => showWorkEntryEditorSheet(
      context: context,
      builder: (_) => const WorkEntryEditor(projects: ['Grove']),
    ),
    child: const Text('Open'),
  ),
);

void main() {
  testWidgets('840dp shell keeps the rail and uses two content columns', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(840, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final entry = WorkEntry(
      id: 'wide',
      title: 'Responsive work',
      project: 'Grove',
      category: 'Build',
      duration: const Duration(minutes: 90),
      date: DateTime.now(),
    );
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(840, 900),
          textScaler: TextScaler.linear(1.3),
          disableAnimations: true,
        ),
        child: GroveApp(
          repository: InMemoryGroveRepository(
            snapshot: WorkspaceSnapshot(
              entries: [entry],
              projects: const ['Grove'],
              isInitialized: true,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('home-entry-wide'))).dx,
      greaterThan(400),
    );
    await tester.tap(find.byIcon(Icons.bar_chart_outlined));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('Where time went')).dx,
      greaterThan(400),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('timer project edits are not overwritten by timer ticks', (
    tester,
  ) async {
    final workspace = WorkspaceController(
      repository: InMemoryGroveRepository(),
    );
    addTearDown(workspace.dispose);
    workspace.startTimer();
    await tester.pumpWidget(
      _host(
        HomeScreen(
          workspace: workspace,
          entries: const [],
          projects: const ['Grove'],
          weekStartsMonday: true,
          onAddEntry: (_) {},
          onEditEntry: (_) {},
          onDeleteEntry: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    final project = find.widgetWithText(TextFormField, 'Project name');
    await tester.ensureVisible(project);
    await tester.pumpAndSettle();
    await tester.enterText(project, '');
    await tester.pump(const Duration(seconds: 2));
    expect(tester.widget<TextFormField>(project).controller!.text, isEmpty);
    await tester.enterText(project, 'Client A');
    await tester.pump();
    expect(workspace.timerProject, 'Client A');
    workspace.resetTimer();
    // Drain the controller's existing 700ms detail-persistence debounce.
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('entry card and detail handle long content at 320dp / 1.3x', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final entry = WorkEntry(
      id: 'long',
      title: 'A long piece of work to inspect',
      project: 'A project with a particularly long descriptive name',
      duration: const Duration(hours: 100, minutes: 30),
      date: DateTime.now(),
      category: 'Learning',
      note: 'A long note. ' * 100,
    );
    await tester.pumpWidget(
      _host(
        Builder(
          builder: (context) => ListView(
            children: [
              WorkEntryTile(
                entry: entry,
                onEdit: () {},
                onTap: () => showEntryDetailSheet(
                  context,
                  entry: entry,
                  onEdit: () {},
                  onDuplicate: () {},
                  onDelete: () {},
                ),
              ),
            ],
          ),
        ),
        scale: 1.3,
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text(entry.title));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -2000),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('month includes its final day across spring DST', (tester) async {
    final lastDay = DateTime(2025, 3, 31);
    await tester.pumpWidget(
      _host(
        InsightsScreen(
          entries: [
            WorkEntry(
              id: 'dst',
              title: 'Month end',
              project: 'Grove',
              duration: const Duration(minutes: 60),
              date: lastDay,
              category: 'Build',
            ),
          ],
          weekStartsMonday: true,
          now: lastDay,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final month = find.widgetWithText(FilledButton, 'Month');
    await tester.ensureVisible(month);
    await tester.pumpAndSettle();
    await tester.tap(month);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('month-day-2025-3-31')), findsOneWidget);
  });

  testWidgets('heatmap displays all 84 days counted by its summary', (
    tester,
  ) async {
    final today = DateTime(2026, 11, 11);
    final first = DateTime(today.year, today.month, today.day - 83);
    await tester.pumpWidget(
      _host(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showActivityHeatmap(context, [
              WorkEntry(
                id: 'first',
                title: 'Early work',
                project: 'Grove',
                category: 'Build',
                duration: const Duration(minutes: 60),
                date: first,
              ),
            ], now: today),
            child: const Text('Heatmap'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Heatmap'));
    await tester.pumpAndSettle();
    expect(find.textContaining('1 active day'), findsOneWidget);
    final days = tester.widgetList<Tooltip>(find.byType(Tooltip));
    expect(days.length, 84);
    expect(
      days.any((tooltip) => (tooltip.message ?? '').contains('Upcoming')),
      isFalse,
    );
    expect(days.first.message, contains('1h'));
  });

  test('displayed version matches pubspec', () {
    final version = RegExp(
      r'^version:\s*(\d+\.\d+\.\d+)',
      multiLine: true,
    ).firstMatch(File('pubspec.yaml').readAsStringSync())!.group(1);
    expect(kAppVersion, version);
  });

  for (final action in ['back', 'barrier', 'drag']) {
    testWidgets('dirty editor protects $action dismissal', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_host(_editorButton()));
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, 'Keep my work');
      await tester.pump();
      if (action == 'back') {
        await tester.binding.handlePopRoute();
      } else if (action == 'barrier') {
        await tester.tapAt(const Offset(5, 5));
      } else {
        await tester.dragFrom(
          tester.getTopLeft(find.byType(BottomSheet)) + const Offset(100, 16),
          const Offset(0, 650),
        );
      }
      await tester.pumpAndSettle();
      expect(find.text('Discard changes?'), findsOneWidget);
      await tester.tap(find.text('Keep editing'));
      await tester.pumpAndSettle();
      expect(find.text('Keep my work').hitTestable(), findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Discard changes'));
      await tester.pumpAndSettle();
      expect(find.byType(WorkEntryEditor), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('editor save stays above keyboard on a short phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_host(_editorButton(), keyboard: 300, scale: 1.3));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final save = find.byKey(const ValueKey('save-work'));
    expect(save.hitTestable(), findsOneWidget);
    expect(tester.getBottomRight(save).dy, lessThanOrEqualTo(268));
  });

  testWidgets('filter apply and chip removal preserve search', (tester) async {
    final today = DateTime.now();
    WorkEntry entry(String id, String title, String category) => WorkEntry(
      id: id,
      title: title,
      category: category,
      project: 'Grove',
      duration: const Duration(minutes: 30),
      date: today,
    );
    await tester.pumpWidget(
      _host(
        TimelineScreen(
          entries: [
            entry('a', 'Code review', 'Build'),
            entry('b', 'Team review', 'Meetings'),
            entry('c', 'Sprint', 'Planning'),
          ],
          projects: const ['Grove'],
          onEditEntry: (_) {},
          onDeleteEntry: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    final search = find.byKey(const ValueKey('timeline-search'));
    await tester.enterText(search, 'review');
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.tap(find.byTooltip('Filters'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(GroveSheet),
        matching: find.widgetWithText(ChoiceChip, 'Meetings'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Show 1 entry'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(search).controller!.text, 'review');
    expect(find.byKey(const ValueKey('timeline-entry-a')), findsNothing);
    expect(find.byKey(const ValueKey('timeline-entry-b')), findsOneWidget);
    tester
        .widget<InputChip>(find.widgetWithText(InputChip, 'Meetings'))
        .onDeleted!();
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(search).controller!.text, 'review');
    expect(find.byKey(const ValueKey('timeline-entry-a')), findsOneWidget);
    expect(find.byKey(const ValueKey('timeline-entry-b')), findsOneWidget);
    expect(find.byKey(const ValueKey('timeline-entry-c')), findsNothing);
  });
}
