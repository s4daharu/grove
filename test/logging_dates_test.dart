import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grove/data/grove_repository.dart';
import 'package:grove/main.dart';
import 'package:grove/models/work_entry.dart';
import 'package:grove/widgets/work_entry_editor.dart';

const _logButton = ValueKey('log-work-button');
final _editor = find.byType(WorkEntryEditor);

Finder _day(String label) => find.byWidgetPredicate(
  (widget) => widget is Semantics && widget.properties.label == label,
);

Future<InMemoryGroveRepository> _open(
  WidgetTester tester, {
  required bool weekStartsMonday,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final repository = InMemoryGroveRepository(
    snapshot: WorkspaceSnapshot(
      entries: const [],
      projects: const ['Grove'],
      weekStartsMonday: weekStartsMonday,
      isInitialized: true,
    ),
  );
  await tester.pumpWidget(GroveApp(repository: repository));
  await tester.pumpAndSettle();
  return repository;
}

void main() {
  testWidgets('Log means today everywhere, and an empty day means that day', (
    tester,
  ) async {
    final today = calendarDate(DateTime.now());
    final yesterday = DateTime(today.year, today.month, today.day - 1);
    // A Monday starts a new Monday-first week; use Sunday-first so every
    // actual weekday still has yesterday in the current week.
    final repository = await _open(
      tester,
      weekStartsMonday: today.weekday != DateTime.monday,
    );

    Future<void> expectLogDate(DateTime expected) async {
      expect(tester.widget<WorkEntryEditor>(_editor).initialDate, expected);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
    }

    for (final tab in ['Settings', 'Insights', 'Timeline']) {
      await tester.tap(find.byTooltip(tab));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(_logButton));
      await tester.pumpAndSettle();
      await expectLogDate(today);
    }
    await tester.longPress(find.byKey(_logButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Log yesterday'));
    await tester.pumpAndSettle();
    await expectLogDate(yesterday);

    await tester.tap(_day('Yesterday'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(of: _editor, matching: find.byType(TextFormField)).first,
      'Backfilled work',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('save-work')));
    await tester.pumpAndSettle();
    final saved = (await repository.load()).entries!.single;
    expect(saved.title, 'Backfilled work');
    expect(calendarDate(saved.date), yesterday);

    // The day has work now, so it shows that instead of logging more.
    await tester.tap(_day('Yesterday'));
    await tester.pumpAndSettle();
    expect(_editor, findsNothing);
    expect(find.text('Backfilled work').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('an upcoming day cannot be logged to', (tester) async {
    final today = calendarDate(DateTime.now());
    final tomorrow = DateTime(today.year, today.month, today.day + 1);
    await _open(tester, weekStartsMonday: today.weekday != DateTime.sunday);
    final upcoming = _day('${shortDayLabel(tomorrow)}, upcoming');
    expect(tester.widget<Semantics>(upcoming).properties.onTap, isNull);
    await tester.tap(upcoming, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(_editor, findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
