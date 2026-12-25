import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grove/data/grove_repository.dart';
import 'package:grove/models/work_entry.dart';
import 'package:grove/screens/home_screen.dart';
import 'package:grove/screens/workspace_controller.dart';
import 'package:grove/theme/app_theme.dart';
import 'package:grove/widgets/log_work_sheet.dart';
import 'package:grove/widgets/work_entry_editor.dart';

final _today = DateTime(2026, 6, 17);
final _entry = WorkEntry(
  id: 'original',
  title: 'Shipped the build',
  project: 'Grove',
  note: 'Do not copy this note.',
  duration: const Duration(hours: 1, minutes: 15),
  date: _today,
  category: 'Build',
);

InMemoryGroveRepository _store(List<WorkEntry> entries) =>
    InMemoryGroveRepository(
      snapshot: WorkspaceSnapshot(entries: entries, projects: const ['Grove']),
    );

Future<void> _open(
  WidgetTester tester,
  InMemoryGroveRepository store, {
  bool home = false,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  tester.view.padding = const FakeViewPadding(top: 24, bottom: 24);
  addTearDown(tester.view.reset);
  final workspace = WorkspaceController(repository: store);
  addTearDown(workspace.dispose);
  await workspace.load();
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true),
        child: child!,
      ),
      home: home
          ? HomeScreen(
              workspace: workspace,
              entries: workspace.entries,
              projects: workspace.projects,
              weekStartsMonday: true,
              now: _today,
              onAddEntry: workspace.addEntry,
              onEditEntry: workspace.updateEntry,
              onDeleteEntry: workspace.removeEntry,
            )
          : Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => showLogWorkSheet(
                    context,
                    entries: workspace.entries,
                    projects: workspace.projects,
                    date: _today,
                    now: _today,
                    onAdd: workspace.addEntry,
                  ),
                  child: const Text('Open log'),
                ),
              ),
            ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _openSheet(WidgetTester tester) async {
  await tester.tap(find.text('Open log'));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    await (FontLoader(
      'Inter',
    )..addFont(rootBundle.load('assets/fonts/Inter-Variable.ttf'))).load();
  });

  testWidgets('the sheet starts typing and offers no repeats', (tester) async {
    await _open(tester, _store([_entry]));
    await _openSheet(tester);
    expect(find.text('Log again'), findsNothing);
    expect(find.text('Shipped the build'), findsNothing);
    expect(tester.testTextInput.isVisible, isTrue);
    expect(find.text('Log 1h to today'), findsOneWidget);
  });

  testWidgets('Today lists only its own work', (tester) async {
    await _open(
      tester,
      _store([
        _entry,
        _entry.copyWith(id: 'y', date: DateTime(2026, 6, 16)),
        _entry.copyWith(id: 'next', date: DateTime(2026, 6, 18)),
      ]),
      home: true,
    );
    expect(find.byKey(const ValueKey('home-entry-original')), findsOneWidget);
    expect(find.byKey(const ValueKey('home-entry-y')), findsNothing);
    expect(find.byKey(const ValueKey('home-entry-next')), findsNothing);
    expect(find.text('Quick repeat'), findsNothing);
  });

  testWidgets('new work is saved to the chosen day, project and category', (
    tester,
  ) async {
    final store = _store([_entry.copyWith(category: 'Planning')]);
    await _open(tester, store);
    await _openSheet(tester);
    await tester.enterText(find.byType(TextFormField).first, 'New idea');
    final day = find.byTooltip('Choose day');
    await tester.ensureVisible(day);
    await tester.pumpAndSettle();
    await tester.tap(day);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Yesterday').last);
    await tester.pumpAndSettle();
    expect(find.text('Log 1h to yesterday'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('save-work')));
    await tester.pumpAndSettle();
    expect(find.byType(WorkEntryEditor), findsNothing);
    final added = (await store.load()).entries!.first;
    expect(added.title, 'New idea');
    expect(added.date, DateTime(2026, 6, 16));
    expect(added.project, 'Grove');
    expect(added.category, 'Planning');
  });

  testWidgets('Today displays the saved seconds, not zero minutes', (
    tester,
  ) async {
    await _open(
      tester,
      _store([_entry.copyWith(duration: const Duration(seconds: 30))]),
      home: true,
    );
    final recent = find.byKey(const ValueKey('home-entry-original'));
    expect(
      find.descendant(of: recent, matching: find.text('30s')),
      findsOneWidget,
    );
  });
}
