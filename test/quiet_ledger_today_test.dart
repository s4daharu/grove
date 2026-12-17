import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grove/data/grove_repository.dart';
import 'package:grove/models/work_entry.dart';
import 'package:grove/screens/home_screen.dart';
import 'package:grove/screens/workspace_controller.dart';
import 'package:grove/theme/app_theme.dart';
import 'package:grove/widgets/work_entry_tile.dart';

final _day = DateTime(2026, 12, 17);
final _entries = [
  for (final (id, title, minutes, category) in [
    ('1', 'Build review', 90, 'Build'),
    ('2', 'Sprint planning', 45, 'Planning'),
  ])
    WorkEntry(
      id: id,
      title: title,
      date: _day,
      duration: Duration(minutes: minutes),
      project: 'Studio',
      category: category,
    ),
];

Future<void> _mount(
  WidgetTester tester,
  Brightness brightness, {
  double scale = 1,
  int goal = 20,
  VoidCallback? timeline,
}) async {
  tester.view.physicalSize = scale > 1
      ? const Size(320, 640)
      : const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final workspace = WorkspaceController(repository: InMemoryGroveRepository());
  addTearDown(workspace.dispose);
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
      home: HomeScreen(
        workspace: workspace,
        entries: _entries,
        projects: const ['Studio'],
        weekStartsMonday: true,
        weeklyGoalHours: goal,
        now: _day,
        onAddEntry: (_) {},
        onEditEntry: (_) {},
        onOpenTimeline: timeline ?? () {},
        onDeleteEntry: (_) {},
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  for (final brightness in Brightness.values) {
    testWidgets(
      'Quiet Ledger places Today total and focus before connected work rows in $brightness',
      (tester) async {
        var opens = 0;
        await _mount(tester, brightness, timeline: () => opens++);
        final header = find.text('Work log');
        expect(header, findsOneWidget);
        expect(tester.widget<Text>(header).style?.fontFamily, 'Fraunces');
        expect(find.text('Start focus').hitTestable(), findsOneWidget);
        expect(find.text('2h 15m'), findsOneWidget);
        expect(find.text('2 entries'), findsOneWidget);
        final rows = tester
            .widgetList<WorkEntryTile>(find.byType(WorkEntryTile))
            .toList();
        expect(rows, hasLength(2));
        expect(rows.first.showTimelineNode, isTrue);
        expect(rows.first.isFirstInGroup, isTrue);
        expect(rows.first.isLastInGroup, isFalse);
        expect(rows.last.isLastInGroup, isTrue);
        expect(
          tester.getTopLeft(header).dy,
          lessThan(tester.getTopLeft(find.text('Quick repeat')).dy),
        );
        await tester.tap(find.text('Timeline'));
        expect(opens, 1);
        expect(tester.takeException(), isNull);
      },
    );
    testWidgets(
      'Large-text date control keeps selection through collapse and reopen in $brightness',
      (tester) async {
        await _mount(tester, brightness, scale: 2, goal: 0);
        final yesterday = find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.label == 'Yesterday',
        );
        await tester.tap(yesterday.hitTestable());
        await tester.pumpAndSettle();
        final home = tester.state<HomeScreenState>(find.byType(HomeScreen));
        expect(home.activeDisplayDay, DateTime(2026, 12, 16));
        await tester.tap(find.byTooltip('Hide week'));
        await tester.pumpAndSettle();
        expect(yesterday, findsNothing);
        expect(home.activeDisplayDay, DateTime(2026, 12, 16));
        await tester.tap(find.byTooltip('Show week'));
        await tester.pumpAndSettle();
        expect(yesterday, findsOneWidget);
        await tester.tap(find.text('Back to today'));
        await tester.pumpAndSettle();
        expect(home.activeDisplayDay, _day);
        expect(find.byType(LinearProgressIndicator), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
