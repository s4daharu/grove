import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grove/data/grove_repository.dart';
import 'package:grove/main.dart';
import 'package:grove/models/work_entry.dart';
import 'package:grove/screens/home_screen.dart';
import 'package:grove/screens/workspace_controller.dart';
import 'package:grove/theme/app_theme.dart';
import 'package:grove/widgets/work_entry_editor.dart';

const _logButton = ValueKey('log-work-button');
final _home = find.byType(HomeScreen);
final _editor = find.byType(WorkEntryEditor);

Finder _day(String label) => find.byWidgetPredicate(
  (widget) => widget is Semantics && widget.properties.label == label,
);

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _selectDay(WidgetTester tester, String label) async {
  await tester.tap(_day(label));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('global Log uses Today selection only on Today', (tester) async {
    _phone(tester);
    final today = calendarDate(DateTime.now());
    final yesterday = DateTime(today.year, today.month, today.day - 1);
    await tester.pumpWidget(
      GroveApp(
        repository: InMemoryGroveRepository(
          snapshot: WorkspaceSnapshot(
            entries: const [],
            projects: const ['Grove'],
            // A Monday starts a new Monday-first week; use Sunday-first so
            // every actual weekday still has yesterday in the current strip.
            weekStartsMonday: today.weekday != DateTime.monday,
            isInitialized: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _selectDay(tester, 'Yesterday');
    expect(tester.state<HomeScreenState>(_home).activeDisplayDay, yesterday);

    Future<void> expectLogDate(DateTime expected) async {
      await tester.tap(find.byKey(_logButton));
      await tester.pumpAndSettle();
      expect(tester.widget<WorkEntryEditor>(_editor).initialDate, expected);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
    }

    await expectLogDate(yesterday);
    await tester.tap(find.byIcon(Icons.format_list_bulleted_outlined));
    await tester.pumpAndSettle();
    await expectLogDate(today);
    await tester.tap(find.byIcon(Icons.home_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await expectLogDate(today);
    await tester.longPress(find.byKey(_logButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Log yesterday'));
    await tester.pumpAndSettle();
    expect(tester.widget<WorkEntryEditor>(_editor).initialDate, yesterday);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.home_outlined));
    await tester.pumpAndSettle();
    expect(tester.state<HomeScreenState>(_home).activeDisplayDay, yesterday);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Home Log cannot accidentally save to an upcoming date', (
    tester,
  ) async {
    _phone(tester);
    final today = calendarDate(DateTime.now());
    final tomorrow = DateTime(today.year, today.month, today.day + 1);
    await tester.pumpWidget(
      GroveApp(
        repository: InMemoryGroveRepository(
          snapshot: WorkspaceSnapshot(
            entries: const [],
            projects: const ['Grove'],
            weekStartsMonday: today.weekday != DateTime.sunday,
            isInitialized: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _selectDay(tester, '${shortDayLabel(tomorrow)}, upcoming');
    expect(tester.state<HomeScreenState>(_home).activeDisplayDay, tomorrow);
    await tester.tap(find.byKey(_logButton));
    await tester.pumpAndSettle();
    expect(_editor, findsNothing);
    expect(
      find.text('Choose today or a past day to log work.'),
      findsOneWidget,
    );
    expect(tester.state<HomeScreenState>(_home).activeDisplayDay, tomorrow);
    await tester.longPress(find.byKey(_logButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Log yesterday'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<WorkEntryEditor>(_editor).initialDate,
      DateTime(today.year, today.month, today.day - 1),
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('upcoming days are viewable, not valid days to log to', (
    tester,
  ) async {
    // Tablets keep a Log entry button on an empty day; phones use the dock.
    _phone(tester);
    tester.view.physicalSize = const Size(800, 1000);
    final today = DateTime(2026, 6, 17);
    final upcoming = DateTime(2026, 6, 18);
    final upcomingEmpty = DateTime(2026, 6, 19);
    final yesterday = DateTime(2026, 6, 16);
    final futureEntry = WorkEntry(
      id: 'future',
      title: 'Existing future entry',
      project: 'Grove',
      duration: const Duration(hours: 1),
      date: upcoming,
      category: 'Build',
    );
    final previous = futureEntry.copyWith(
      id: 'history',
      title: 'Previous entry',
      date: today,
    );
    final workspace = WorkspaceController(
      repository: InMemoryGroveRepository(
        snapshot: WorkspaceSnapshot(
          entries: [futureEntry, previous],
          projects: const ['Grove'],
        ),
      ),
    );
    addTearDown(workspace.dispose);
    await workspace.load();
    final added = <WorkEntry>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: HomeScreen(
          workspace: workspace,
          entries: workspace.entries,
          projects: const ['Grove'],
          weekStartsMonday: true,
          now: today,
          onAddEntry: added.add,
          onEditEntry: (_) {},
          onDeleteEntry: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _selectDay(tester, 'Jun 18, upcoming');
    expect(tester.state<HomeScreenState>(_home).activeDisplayDay, upcoming);
    expect(find.text(futureEntry.title), findsOneWidget);
    expect(added, isEmpty);

    await _selectDay(tester, 'Jun 19, upcoming');
    expect(
      tester.state<HomeScreenState>(_home).activeDisplayDay,
      upcomingEmpty,
    );
    expect(find.text('Log entry'), findsNothing);
    expect(added, isEmpty);

    expect(workspace.entries.map((e) => e.id), ['future', 'history']);
    await _selectDay(tester, 'Yesterday');
    final logEntry = find.text('Log entry');
    await tester.ensureVisible(logEntry);
    await tester.pumpAndSettle();
    await tester.tap(logEntry);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(of: _editor, matching: find.byType(TextFormField)).first,
      'Previous entry',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('save-work')));
    await tester.pumpAndSettle();
    expect(added.single.title, 'Previous entry');
    expect(added.single.date, yesterday);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
