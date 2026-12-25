import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grove/data/grove_repository.dart';
import 'package:grove/models/recent_work.dart';
import 'package:grove/models/work_entry.dart';
import 'package:grove/screens/app_shell.dart';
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

class _Store extends InMemoryGroveRepository {
  _Store(List<WorkEntry> entries)
    : super(
        snapshot: WorkspaceSnapshot(
          entries: entries,
          projects: const ['Grove'],
        ),
      );
  Completer<void>? hold;
  bool fail = false;

  @override
  Future<void> saveWorkspace(WorkspaceSnapshot snapshot) async {
    await hold?.future;
    if (fail) throw StateError('Disk full');
    await super.saveWorkspace(snapshot);
  }
}

// Advance the clock without scheduling a build, as on an idle phone.
class _ClockedHome extends HomeScreen {
  _ClockedHome(WorkspaceController workspace, this.readNow)
    : super(
        workspace: workspace,
        entries: workspace.entries,
        projects: workspace.projects,
        weekStartsMonday: true,
        onAddEntry: workspace.addEntry,
        onEditEntry: workspace.updateEntry,
        onDeleteEntry: workspace.removeEntry,
      );

  final DateTime Function() readNow;

  @override
  DateTime get now => readNow();
}

Future<WorkspaceController> _open(
  WidgetTester tester,
  _Store store, {
  double scale = 1,
  bool appShell = false,
  bool home = false,
  DateTime? date,
  DateTime Function()? clock,
}) async {
  tester.view.physicalSize = scale > 1
      ? const Size(320, 640)
      : const Size(390, 844);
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
        data: MediaQuery.of(context).copyWith(
          disableAnimations: true,
          textScaler: TextScaler.linear(scale),
        ),
        child: child!,
      ),
      home: appShell
          ? AppShell(workspace: workspace)
          : home
          ? ListenableBuilder(
              listenable: workspace,
              builder: (context, _) =>
                  _ClockedHome(workspace, clock ?? () => _today),
            )
          : Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => showLogWorkSheet(
                    context,
                    workspace: workspace,
                    entries: workspace.entries,
                    projects: workspace.projects,
                    date: date ?? _today,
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
  return workspace;
}

Finder _tile(String start) => find.byWidgetPredicate(
  (w) => w is Semantics && (w.properties.label?.startsWith(start) ?? false),
);
final _first = _tile('Log Shipped the build,');
final _editor = find.byType(WorkEntryEditor);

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

  testWidgets('an empty workspace starts typing, with no made-up history', (
    tester,
  ) async {
    await _open(tester, _Store([]));
    await _openSheet(tester);
    expect(find.text('Log again'), findsNothing);
    expect(tester.testTextInput.isVisible, isTrue);
    expect(find.text('Log 1h to today'), findsOneWidget);
  });

  test('recent work ranks by use, then recency, and skips the future', () {
    WorkEntry work(String title, int day) => _entry.copyWith(
      id: '$title$day',
      title: title,
      date: DateTime(2026, 6, day),
    );
    final recent = recentWork(
      [
        work('Old', 1),
        work('Twice', 2),
        work('Twice', 3),
        work('New', 16),
        work('Later', 18),
        work('Third', 10),
        work('Fourth', 5),
      ],
      day: DateTime(2026, 6, 16),
      today: _today,
    );
    expect(recent.map((e) => e.title), ['Twice', 'New', 'Third', 'Fourth']);
    expect(recent.every((e) => e.date == DateTime(2026, 6, 16)), isTrue);
    expect(recent.every((e) => e.note.isEmpty && e.id.isEmpty), isTrue);
  });

  testWidgets('Today lists its own work and leaves repeats to the sheet', (
    tester,
  ) async {
    await _open(
      tester,
      _Store([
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

  testWidgets('one tap logs recent work to the day the sheet is for', (
    tester,
  ) async {
    final store = _Store([_entry]);
    await _open(tester, store, date: DateTime(2026, 6, 16));
    await _openSheet(tester);
    expect(find.text('Log 1h to yesterday'), findsOneWidget);
    await tester.tap(_first);
    await tester.pumpAndSettle();
    expect(_editor, findsNothing);
    expect(
      find.text('Logged "Shipped the build" to yesterday'),
      findsOneWidget,
    );
    final added = (await store.load()).entries!.first;
    expect(added.date, DateTime(2026, 6, 16));
    expect(added.duration, _entry.duration);
    expect(added.note, isEmpty);
  });

  testWidgets('changing the day moves both the button and recent work', (
    tester,
  ) async {
    final store = _Store([_entry]);
    await _open(tester, store);
    await _openSheet(tester);
    final day = find.byTooltip('Choose day');
    await tester.ensureVisible(day);
    await tester.pumpAndSettle();
    await tester.tap(day);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Yesterday').last);
    await tester.pumpAndSettle();
    expect(find.text('Log 1h to yesterday'), findsOneWidget);
    await tester.ensureVisible(_first);
    await tester.pumpAndSettle();
    await tester.tap(_first);
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsNothing);
    expect((await store.load()).entries!.first.date, DateTime(2026, 6, 16));
  });

  testWidgets('logging recent work never drops a typed draft unasked', (
    tester,
  ) async {
    final store = _Store([_entry]);
    await _open(tester, store);
    await _openSheet(tester);
    await tester.enterText(find.byType(TextFormField).first, 'New idea');
    await tester.pumpAndSettle();
    await tester.ensureVisible(_first);
    await tester.pumpAndSettle();
    await tester.tap(_first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();
    expect(find.text('New idea'), findsOneWidget);
    expect((await store.load()).entries, hasLength(1));
    await tester.tap(_first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Discard changes'));
    await tester.pumpAndSettle();
    expect(_editor, findsNothing);
    expect((await store.load()).entries!.map((e) => e.title), [
      'Shipped the build',
      'Shipped the build',
    ]);
  });

  testWidgets('holding recent work fills the form, seconds included', (
    tester,
  ) async {
    final store = _Store([
      _entry.copyWith(
        category: 'Planning',
        duration: const Duration(minutes: 8, seconds: 31),
      ),
    ]);
    await _open(tester, store);
    await _openSheet(tester);
    await tester.longPress(_first);
    await tester.pumpAndSettle();
    expect((await store.load()).entries, hasLength(1));
    expect(find.text('Log 8m 31s to today'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('save-work')));
    await tester.pumpAndSettle();
    final added = (await store.load()).entries!.first;
    expect(added.title, _entry.title);
    expect(added.category, 'Planning');
    expect(added.duration, const Duration(minutes: 8, seconds: 31));
    expect(added.note, isEmpty);
  });

  testWidgets('similar recent work stays distinguishable at 200%', (
    tester,
  ) async {
    final short = _entry.copyWith(duration: const Duration(seconds: 30));
    await _open(
      tester,
      _Store([
        short,
        short.copyWith(id: 'other', category: 'Meetings'),
        short.copyWith(id: 'longer', duration: const Duration(seconds: 45)),
      ]),
      scale: 2,
    );
    await _openSheet(tester);
    for (final (time, category) in [
      ('30s', 'Build'),
      ('30s', 'Meetings'),
      ('45s', 'Build'),
    ]) {
      final tile = _tile(
        'Log Shipped the build, $time, Grove, $category, to today',
      );
      expect(tile, findsOneWidget);
      await tester.ensureVisible(tile);
      await tester.pumpAndSettle();
      expect(tile.hitTestable(), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('recent work displays the saved seconds, not zero minutes', (
    tester,
  ) async {
    await _open(
      tester,
      _Store([_entry.copyWith(duration: const Duration(seconds: 30))]),
      home: true,
    );
    final recent = find.byKey(const ValueKey('home-entry-original'));
    expect(
      find.descendant(of: recent, matching: find.text('30s')),
      findsOneWidget,
    );
  });

  testWidgets(
    'a project renamed during Quick log stays renamed after save and Undo',
    (tester) async {
      final store = _Store([_entry])..hold = Completer<void>();
      final workspace = await _open(tester, store);
      await _openSheet(tester);
      await tester.tap(_first);
      await tester.pump();
      expect(workspace.renameProject('Grove', 'Work'), isTrue);
      store.hold!.complete();
      await tester.pumpAndSettle();
      final snapshot = await store.load();
      expect(snapshot.projects, ['Work']);
      expect(snapshot.entries!.map((e) => e.project), ['Work', 'Work']);
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect((await store.load()).entries!.single.id, 'original');
      expect(workspace.projects, ['Work']);
    },
  );

  testWidgets('an old Undo cannot erase an edit using the same ID', (
    tester,
  ) async {
    final store = _Store([_entry]);
    final workspace = await _open(tester, store);
    await _openSheet(tester);
    await tester.tap(_first);
    await tester.pumpAndSettle();
    final inserted = workspace.entries.first;
    workspace.updateEntry(inserted.copyWith(title: 'Revised work'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    final persisted = (await store.load()).entries!;
    expect(persisted, hasLength(2));
    expect(persisted.first.title, 'Revised work');
    expect(persisted.first.id, inserted.id);
  });

  testWidgets(
    'pending add is neither acknowledged nor repeated, then Undo removes only that ID',
    (tester) async {
      final store = _Store([_entry])..hold = Completer<void>();
      final workspace = await _open(tester, store, appShell: true);
      await tester.tap(find.byKey(const ValueKey('log-work-button')));
      await tester.pumpAndSettle();
      await tester.tap(_first);
      await tester.pump();
      expect(find.text('Undo'), findsNothing);
      expect(find.textContaining('Logged "'), findsNothing);
      expect(workspace.entries.single.id, 'original');
      // A second tap while the sheet closes must not log twice.
      await tester.tap(_first, warnIfMissed: false);
      await tester.pump();
      workspace.addEntry(
        _entry.copyWith(id: 'concurrent', title: 'Other change'),
      );
      store.hold!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Undo').hitTestable(), findsOneWidget);
      expect(workspace.entries, hasLength(3));
      final added = workspace.entries.singleWhere(
        (e) => !['original', 'concurrent'].contains(e.id),
      );
      expect(added.note, isEmpty);
      expect(added.duration, const Duration(minutes: 75));
      expect(
        (await store.load()).entries!.map((e) => e.id),
        contains(added.id),
      );
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Removed "'), findsNothing);
      expect(find.text('Undo'), findsNothing);
      expect(
        (await store.load()).entries!.map((e) => e.id),
        unorderedEquals(['original', 'concurrent']),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('failed Quick log leaves no ghost in a later save; retry works', (
    tester,
  ) async {
    final store = _Store([_entry])..fail = true;
    final workspace = await _open(tester, store);
    await _openSheet(tester);
    await tester.tap(_first);
    await tester.pumpAndSettle();
    expect(workspace.entries.single.id, 'original');
    expect(find.text('Undo'), findsNothing);
    expect(find.textContaining('could not be logged'), findsOneWidget);
    store.fail = false;
    workspace.changeWeeklyGoalHours(10);
    await tester.pumpAndSettle();
    expect((await store.load()).entries!.single.id, 'original');
    await _openSheet(tester);
    await tester.tap(_first);
    await tester.pumpAndSettle();
    expect(find.text('Undo').hitTestable(), findsOneWidget);
    expect((await store.load()).entries, hasLength(2));
    store.fail = true;
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(workspace.entries, hasLength(2));
    expect((await store.load()).entries, hasLength(2));
    expect(find.textContaining('could not be undone'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
