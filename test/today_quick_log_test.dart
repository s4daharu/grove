import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grove/data/grove_repository.dart';
import 'package:grove/models/work_entry.dart';
import 'package:grove/screens/app_shell.dart';
import 'package:grove/screens/home_screen.dart';
import 'package:grove/screens/workspace_controller.dart';
import 'package:grove/theme/app_theme.dart';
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
          : ListenableBuilder(
              listenable: workspace,
              builder: (context, _) =>
                  _ClockedHome(workspace, clock ?? () => _today),
            ),
    ),
  );
  await tester.pumpAndSettle();
  return workspace;
}

final _first = find.text('+ Shipped the build');

Future<void> _reveal(WidgetTester tester, Finder target) async {
  await tester.scrollUntilVisible(
    target,
    100,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    await (FontLoader(
      'Inter',
    )..addFont(rootBundle.load('assets/fonts/Inter-Variable.ttf'))).load();
  });

  testWidgets(
    'empty workspace offers real actions rather than synthetic presets',
    (tester) async {
      await _open(tester, _Store([]));
      expect(find.text('Quick repeat'), findsNothing);
      expect(find.text('Log entry').hitTestable(), findsOneWidget);
      expect(find.text('Start timer').hitTestable(), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);
    },
  );

  testWidgets('Quick repeat follows dated work, excluding future imports', (
    tester,
  ) async {
    await _open(
      tester,
      _Store([
        _entry,
        _entry.copyWith(
          id: 'y',
          title: 'Yesterday review',
          date: DateTime(2026, 6, 16),
        ),
        _entry.copyWith(
          id: 'old',
          title: 'Older review',
          date: DateTime(2025, 6, 17),
        ),
        _entry.copyWith(
          id: 'next',
          title: 'Future import',
          date: DateTime(2026, 6, 18),
        ),
      ]),
    );
    expect(
      tester.getTopLeft(find.text('Quick repeat')).dy,
      greaterThan(
        tester.getTopLeft(find.byKey(const ValueKey('home-entry-original'))).dy,
      ),
    );
    expect(find.text('Future import'), findsNothing);
    // Today lists its own work; earlier days are one tap away in the week.
    expect(find.byKey(const ValueKey('home-entry-y')), findsNothing);
    expect(find.byKey(const ValueKey('home-entry-old')), findsNothing);
    expect(find.byType(LinearProgressIndicator), findsNothing);
    await _reveal(tester, _first);
    expect(_first.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('future-only imports never become one-tap history', (
    tester,
  ) async {
    final next = _entry.copyWith(date: DateTime(2026, 6, 18));
    await _open(tester, _Store([next]));
    expect(find.text('Quick repeat'), findsNothing);
    expect(_first, findsNothing);
    expect(find.byKey(const ValueKey('home-entry-original')), findsNothing);
  });

  testWidgets(
    'idle Today uses the tap date, even when saving crosses midnight',
    (tester) async {
      var now = _today;
      final store = _Store([_entry])..hold = Completer<void>();
      await _open(tester, store, clock: () => now);
      expect(find.text('For today · Jun 17'), findsOneWidget);
      now = DateTime(2026, 6, 18, 23, 59);
      await tester.tap(_first);
      await tester.pump();
      now = DateTime(2026, 6, 19);
      store.hold!.complete();
      await tester.pumpAndSettle();
      expect((await store.load()).entries!.first.date, DateTime(2026, 6, 18));
      expect(
        find.textContaining('Logged "Shipped the build" · Yesterday · Jun 18'),
        findsOneWidget,
      );
      expect(find.text('For today · Jun 19'), findsOneWidget);
    },
  );

  testWidgets('idle Today refreshes both preset edit actions when activated', (
    tester,
  ) async {
    var now = _today;
    final store = _Store([_entry]);
    await _open(tester, store, clock: () => now);
    for (final longPress in [false, true]) {
      now = DateTime(2026, 6, now.day + 1);
      if (longPress) {
        await tester.longPress(_first);
      } else {
        await tester.tap(
          find.byTooltip('Edit before logging Shipped the build'),
        );
      }
      await tester.pumpAndSettle();
      final form = find.byType(WorkEntryEditor);
      final editor = tester.widget<WorkEntryEditor>(form);
      expect(editor.initialDate, now);
      expect(editor.entry!.date, now);
      Navigator.of(tester.element(form)).pop();
      await tester.pumpAndSettle();
      expect(find.text('For today · Jun ${now.day}'), findsOneWidget);
    }
    expect((await store.load()).entries, hasLength(1));
  });

  testWidgets('a chosen past date stays fixed across midnight', (tester) async {
    var now = _today;
    final store = _Store([_entry]);
    await _open(tester, store, clock: () => now);
    await tester.tap(
      find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.label == 'Yesterday',
      ),
    );
    await tester.pumpAndSettle();
    now = DateTime(2026, 6, 18);
    await tester.tap(_first);
    await tester.pumpAndSettle();
    expect((await store.load()).entries!.first.date, DateTime(2026, 6, 16));
    expect(find.text('For Jun 16'), findsOneWidget);
  });

  testWidgets('similar presets show exact time and category at 200%', (
    tester,
  ) async {
    final short = _entry.copyWith(duration: const Duration(seconds: 30));
    final store = _Store([
      short,
      short.copyWith(id: 'other', category: 'Meetings'),
      short.copyWith(id: 'longer', duration: const Duration(seconds: 45)),
    ]);
    await _open(tester, store, scale: 2);
    await _reveal(tester, find.text('Quick repeat'));
    expect(_first, findsNWidgets(3));
    final cards = find.byWidgetPredicate(
      (w) =>
          w is Semantics &&
          (w.properties.label?.startsWith('Log Shipped the build,') ?? false),
    );
    expect(cards, findsNWidgets(3));
    for (final (time, category) in [
      ('30s', 'Build'),
      ('30s', 'Meetings'),
      ('45s', 'Build'),
    ]) {
      final card = find.byWidgetPredicate(
        (w) =>
            w is Semantics &&
            (w.properties.label?.startsWith(
                  'Log Shipped the build, $time, Grove, $category.',
                ) ??
                false),
      );
      expect(card, findsOneWidget);
      await tester.ensureVisible(card);
      await tester.pumpAndSettle();
      for (final label in [time, category]) {
        final text = find.descendant(of: card, matching: find.text(label));
        expect(text.hitTestable(), findsOneWidget);
        expect(
          tester.renderObject<RenderParagraph>(text).didExceedMaxLines,
          isFalse,
        );
      }
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('recent work displays the saved seconds, not zero minutes', (
    tester,
  ) async {
    await _open(
      tester,
      _Store([_entry.copyWith(duration: const Duration(seconds: 30))]),
    );
    final recent = find.byKey(const ValueKey('home-entry-original'));
    await _reveal(tester, recent);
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
      await _reveal(tester, _first);
      await tester.tap(_first);
      await tester.pump();
      expect(find.text('Undo'), findsNothing);
      expect(find.textContaining('Logged "'), findsNothing);
      expect(workspace.entries.single.id, 'original');
      await tester.tap(_first);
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
    await _reveal(tester, _first);
    await tester.tap(_first);
    await tester.pumpAndSettle();
    expect(workspace.entries.single.id, 'original');
    expect(find.text('Undo'), findsNothing);
    expect(find.textContaining('could not be saved'), findsOneWidget);
    store.fail = false;
    workspace.changeWeeklyGoalHours(10);
    await tester.pumpAndSettle();
    expect((await store.load()).entries!.single.id, 'original');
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

  testWidgets(
    'both visible and long-press edit actions prefill yesterday without saving',
    (tester) async {
      final store = _Store([_entry]);
      await _open(tester, store, scale: 2);
      await tester.tap(
        find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.label == 'Yesterday',
        ),
      );
      await tester.pumpAndSettle();
      await _reveal(tester, _first);
      expect(find.text('For yesterday · Jun 16'), findsOneWidget);
      final title = tester.renderObject<RenderParagraph>(_first);
      expect(title.didExceedMaxLines, isFalse);
      final edit = find.byTooltip('Edit before logging Shipped the build');
      expect(edit.hitTestable(), findsOneWidget);
      expect(tester.getSize(edit).shortestSide, greaterThanOrEqualTo(48));
      for (final longPress in [false, true]) {
        if (longPress) {
          await tester.longPress(_first);
        } else {
          await tester.tap(edit);
        }
        await tester.pumpAndSettle();
        final form = find.byType(WorkEntryEditor);
        final editor = tester.widget<WorkEntryEditor>(form);
        expect(editor.initialDate, DateTime(2026, 6, 16));
        expect(editor.isDuplicate, isTrue);
        expect(editor.entry!.title, _entry.title);
        expect(editor.entry!.duration, _entry.duration);
        expect(editor.entry!.note, isEmpty);
        Navigator.of(tester.element(form)).pop();
        await tester.pumpAndSettle();
      }
      expect((await store.load()).entries!.single.id, 'original');
      expect(tester.takeException(), isNull);
    },
  );
}
