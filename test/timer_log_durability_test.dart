import 'dart:async';
import 'dart:ffi' show DynamicLibrary;
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grove/data/grove_database.dart';
import 'package:grove/data/grove_repository.dart';
import 'package:grove/main.dart';
import 'package:grove/models/work_entry.dart';
import 'package:grove/screens/app_shell.dart';
import 'package:grove/screens/focus_session_page.dart';
import 'package:grove/screens/workspace_controller.dart';
import 'package:grove/services/live_timer_store.dart';
import 'package:grove/widgets/timer_mini_player.dart';
import 'package:grove/widgets/work_entry_editor.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:sqlite3/open.dart';

class _Repository extends InMemoryGroveRepository {
  _Repository()
    : super(
        snapshot: const WorkspaceSnapshot(
          entries: [],
          projects: ['Grove'],
          isInitialized: true,
        ),
      );

  final attempted = <WorkspaceSnapshot>[];
  Completer<void>? holdNextSave;

  @override
  Future<void> saveWorkspace(WorkspaceSnapshot snapshot) async {
    attempted.add(snapshot);
    final gate = holdNextSave;
    holdNextSave = null;
    if (gate != null) await gate.future;
    await super.saveWorkspace(snapshot);
  }
}

Future<void> _drainStoredTimer(WidgetTester tester) async {
  await tester.pump();
  expect(await LiveTimerStore.read(), isNull);
}

Future<void> _start(WidgetTester tester, _Repository repository) async {
  tester.view.physicalSize = const Size(390, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferencesAsyncPlatform.instance =
      InMemorySharedPreferencesAsync.empty();
  addTearDown(() => SharedPreferencesAsyncPlatform.instance = null);
  await tester.pumpWidget(GroveApp(repository: repository));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Start focus').hitTestable());
  await tester.pumpAndSettle();
}

Future<void> _openReview(WidgetTester tester) async {
  final focus = find.byType(FocusSessionPage);
  if (focus.evaluate().isEmpty) {
    final currentSession = find.descendant(
      of: find.byType(TimerMiniPlayer),
      matching: find.text('Live Focus Session'),
    );
    expect(currentSession.hitTestable(), findsOneWidget);
    await tester.tap(currentSession);
    await tester.pumpAndSettle();
  }
  expect(focus, findsOneWidget);
  final logSession = find.descendant(
    of: focus,
    matching: find.widgetWithText(FilledButton, 'Finish and log'),
  );
  expect(logSession.hitTestable(), findsOneWidget);
  await tester.tap(logSession);
  await tester.pumpAndSettle();
  final editor = find.byType(WorkEntryEditor);
  expect(editor, findsOneWidget);
  expect(
    tester.widget<WorkEntryEditor>(editor).entry?.id,
    startsWith('focus-timer:'),
  );
}

Future<void> _submit(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('save-work')).hitTestable());
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  if (Platform.isLinux) {
    open.overrideFor(
      OperatingSystem.linux,
      () => DynamicLibrary.open('libsqlite3.so.0'),
    );
  }

  testWidgets('closing Review & log keeps the same running session', (
    tester,
  ) async {
    final repository = _Repository();
    await _start(tester, repository);
    final workspace = tester
        .widget<AppShell>(find.byType(AppShell, skipOffstage: false))
        .workspace;
    final session = workspace.timerSessionId;
    expect(session, isNotNull);

    await _openReview(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.byType(WorkEntryEditor), findsNothing);
    expect(workspace.timerSessionId, session);
    expect(workspace.isTimerRunning, isTrue);
    expect(repository.attempted, isEmpty);
    expect((await repository.load()).entries, isEmpty);
  });

  testWidgets('timer stays active until the entry is durably saved', (
    tester,
  ) async {
    final repository = _Repository();
    await _start(tester, repository);
    await _openReview(tester);

    final gate = repository.holdNextSave = Completer<void>();
    await _submit(tester);

    expect(repository.attempted, hasLength(1));
    final workspace = tester
        .widget<AppShell>(find.byType(AppShell, skipOffstage: false))
        .workspace;
    expect(workspace.isTimerRunning, isTrue);
    expect((await repository.load()).entries, isEmpty);

    gate.complete();
    await tester.pumpAndSettle();
    expect(workspace.hasTimerActive, isFalse);
    expect((await repository.load()).entries, hasLength(1));
    await _drainStoredTimer(tester);
  });

  testWidgets('failed save keeps timer running and does not publish an entry', (
    tester,
  ) async {
    final repository = _Repository();
    await _start(tester, repository);
    await _openReview(tester);

    final gate = repository.holdNextSave = Completer<void>();
    await _submit(tester);
    gate.completeError(StateError('injected write failure'));
    await tester.pumpAndSettle();

    final workspace = tester
        .widget<AppShell>(find.byType(AppShell, skipOffstage: false))
        .workspace;
    expect(workspace.isTimerRunning, isTrue);
    expect(workspace.entries, isEmpty);
    expect((await repository.load()).entries, isEmpty);

    await _openReview(tester);
    await _submit(tester);
    expect((await repository.load()).entries, hasLength(1));
    expect(workspace.isTimerRunning, isFalse);
    await _drainStoredTimer(tester);
  });

  testWidgets('pending timer save cannot clear a replacement session', (
    tester,
  ) async {
    final repository = _Repository();
    await _start(tester, repository);
    final workspace = tester
        .widget<AppShell>(find.byType(AppShell, skipOffstage: false))
        .workspace;
    final firstId = workspace.timerSessionId;
    await _openReview(tester);

    final gate = repository.holdNextSave = Completer<void>();
    await _submit(tester);
    workspace.resetTimer();
    workspace.startTimer();
    final replacementId = workspace.timerSessionId;
    expect(replacementId, isNot(firstId));
    gate.complete();
    await tester.pumpAndSettle();

    expect(workspace.timerSessionId, replacementId);
    expect(workspace.isTimerRunning, isTrue);
    expect(
      (await repository.load()).entries!.single.id,
      'focus-timer:$firstId',
    );
    workspace.resetTimer();
    await tester.pumpAndSettle();
    await _drainStoredTimer(tester);
  });

  testWidgets('ordinary edits queued during a timer save retain both entries', (
    tester,
  ) async {
    final repository = _Repository();
    await _start(tester, repository);
    final workspace = tester
        .widget<AppShell>(find.byType(AppShell, skipOffstage: false))
        .workspace;
    await _openReview(tester);

    final gate = repository.holdNextSave = Completer<void>();
    await _submit(tester);
    workspace.addEntry(
      WorkEntry(
        id: 'ordinary-edit',
        title: 'Ordinary edit',
        project: 'Grove',
        duration: const Duration(minutes: 15),
        date: calendarDate(DateTime.now()),
        category: 'Build',
      ),
    );
    gate.complete();
    await tester.pumpAndSettle();

    expect(
      (await repository.load()).entries!.map((entry) => entry.title),
      unorderedEquals(['Focus session', 'Ordinary edit']),
    );
    await _drainStoredTimer(tester);
  });

  testWidgets('a second timer review cannot open while one is active', (
    tester,
  ) async {
    final repository = _Repository();
    await _start(tester, repository);
    await _openReview(tester);
    final workspace = tester
        .widget<AppShell>(find.byType(AppShell, skipOffstage: false))
        .workspace;
    var secondReviewOpened = false;
    await workspace.logTimer((_) async {
      secondReviewOpened = true;
      return null;
    });
    expect(secondReviewOpened, isFalse);

    await tester.tap(find.byTooltip('Close').hitTestable());
    await tester.pumpAndSettle();
    expect(workspace.isTimerRunning, isTrue);
    expect(repository.attempted, isEmpty);

    await _openReview(tester);
    await _submit(tester);
    expect((await repository.load()).entries, hasLength(1));
    await _drainStoredTimer(tester);
  });

  test(
    'reopening SQLite recognizes a timer already committed before cleanup',
    () async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      addTearDown(() => SharedPreferencesAsyncPlatform.instance = null);
      final dir = await Directory.systemTemp.createTemp('grove-timer-reopen-');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/workspace.sqlite');
      final firstDatabase = GroveDatabase(NativeDatabase(file));
      final firstRepository = DriftGroveRepository(database: firstDatabase);
      await firstRepository.saveWorkspace(
        const WorkspaceSnapshot(entries: [], projects: ['Grove']),
      );
      final firstWorkspace = WorkspaceController(repository: firstRepository);
      await firstWorkspace.load();
      firstWorkspace.startTimer();
      late LiveTimerState persisted;
      await firstWorkspace.logTimer((draft) async {
        LiveTimerState? snapshot;
        for (var attempt = 0; attempt < 50 && snapshot == null; attempt++) {
          snapshot = await LiveTimerStore.read();
          if (snapshot == null) await Future<void>.delayed(Duration.zero);
        }
        expect(snapshot, isNotNull);
        persisted = snapshot!;
        return draft.copyWith(id: 'generated-by-editor');
      });
      for (
        var attempt = 0;
        attempt < 50 && await LiveTimerStore.read() != null;
        attempt++
      ) {
        await Future<void>.delayed(Duration.zero);
      }
      expect(await LiveTimerStore.read(), isNull);
      firstWorkspace.dispose();
      await firstDatabase.close();

      // Re-create the crash window: the database commit remains, but the last
      // device-local timer snapshot did not get cleared.
      expect(await LiveTimerStore.write(persisted), isTrue);
      final reopenedDatabase = GroveDatabase(NativeDatabase(file));
      addTearDown(reopenedDatabase.close);
      final reopened = WorkspaceController(
        repository: DriftGroveRepository(database: reopenedDatabase),
      );
      addTearDown(reopened.dispose);
      await reopened.load();

      expect(reopened.entries.single.id, 'focus-timer:${persisted.sessionId}');
      expect(reopened.hasTimerActive, isFalse);
      expect(await LiveTimerStore.read(), isNull);
      var askedForDuplicateReview = false;
      await reopened.logTimer((entry) async {
        askedForDuplicateReview = true;
        return entry;
      });
      expect(askedForDuplicateReview, isFalse);
    },
  );
}
