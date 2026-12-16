import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:grove/data/grove_repository.dart';
import 'package:grove/models/work_entry.dart';
import 'package:grove/screens/workspace_controller.dart';
import 'package:grove/services/live_timer_store.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:shared_preferences_platform_interface/types.dart';

final class _Repository extends InMemoryGroveRepository {
  _Repository()
    : super(
        snapshot: WorkspaceSnapshot(
          entries: [
            WorkEntry(
              id: 'existing-work',
              title: 'Existing work',
              project: 'Grove',
              duration: const Duration(minutes: 10),
              date: DateTime(2026, 11, 15),
              category: 'Build',
            ),
          ],
          projects: const ['Grove'],
          isInitialized: true,
        ),
      );

  bool failLoad = false;
  Completer<void>? holdNextLoad;
  final attemptedSaves = <WorkspaceSnapshot>[];

  @override
  Future<WorkspaceSnapshot> load() async {
    final gate = holdNextLoad;
    holdNextLoad = null;
    if (gate != null) await gate.future;
    if (failLoad) throw const FileSystemException('Cannot read workspace');
    return super.load();
  }

  @override
  Future<void> saveWorkspace(WorkspaceSnapshot snapshot) async {
    attemptedSaves.add(snapshot);
    await super.saveWorkspace(snapshot);
  }
}

final class _HeldTimerWrite extends InMemorySharedPreferencesAsync {
  _HeldTimerWrite() : super.empty();

  Completer<void>? holdNextWrite;
  final writeEntered = Completer<void>();

  @override
  Future<bool> setString(
    String key,
    String value,
    SharedPreferencesOptions options,
  ) async {
    final gate = holdNextWrite;
    holdNextWrite = null;
    if (gate != null) {
      writeEntered.complete();
      await gate.future;
    }
    return super.setString(key, value, options);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const timeout = Duration(seconds: 5);
  late _Repository repository;
  late WorkspaceController workspace;
  late _HeldTimerWrite preferences;

  setUp(() async {
    preferences = _HeldTimerWrite();
    SharedPreferencesAsyncPlatform.instance = preferences;
    repository = _Repository();
    workspace = WorkspaceController(repository: repository);
    await LiveTimerStore.write(
      const LiveTimerState(
        sessionId: 'session-awaiting-log',
        accumulated: Duration(minutes: 15),
        title: 'Pending session',
      ),
    );
  });

  tearDown(() {
    workspace.dispose();
    SharedPreferencesAsyncPlatform.instance = null;
  });

  test(
    'a failed load and pending retry cannot open or save a timer review',
    () async {
      repository.failLoad = true;
      await workspace.load();
      expect(workspace.loadError, isNotNull);
      expect(workspace.hasTimerActive, isTrue);
      var reviews = 0;
      Future<WorkEntry?> review(WorkEntry draft) async {
        reviews++;
        return draft;
      }

      await workspace.logTimer(review);
      expect(reviews, 0);
      expect(repository.attemptedSaves, isEmpty);
      expect(workspace.timerTitle, 'Pending session');

      repository.failLoad = false;
      final loadGate = repository.holdNextLoad = Completer<void>();
      final loaded = Completer<void>();
      void onChange() {
        if (!workspace.isLoading && !loaded.isCompleted) loaded.complete();
      }

      workspace.addListener(onChange);
      addTearDown(() => workspace.removeListener(onChange));
      workspace.retryLoad();
      try {
        expect(workspace.isLoading, isTrue);
        await workspace.logTimer(review);
        expect(reviews, 0);
        expect(repository.attemptedSaves, isEmpty);
      } finally {
        loadGate.complete();
        await loaded.future.timeout(timeout);
      }

      expect(workspace.loadError, isNull);
      await workspace.logTimer(review);
      expect(reviews, 1);
      expect(repository.attemptedSaves, hasLength(1));
      expect((await repository.load()).entries!.map((entry) => entry.title), [
        'Pending session',
        'Existing work',
      ]);
      expect(workspace.hasTimerActive, isFalse);
    },
  );

  test(
    'a load failure during review keeps the timer and prevents a write',
    () async {
      await workspace.load();
      await workspace.logTimer((draft) async {
        repository.failLoad = true;
        await workspace.load();
        expect(workspace.loadError, isNotNull);
        return draft;
      });

      expect(repository.attemptedSaves, isEmpty);
      expect(workspace.hasTimerActive, isTrue);
      expect(workspace.timerTitle, 'Pending session');
      expect((await LiveTimerStore.read())?.sessionId, 'session-awaiting-log');
    },
  );

  test(
    'workspace validity is rechecked after persisting the live timer',
    () async {
      await workspace.load();
      final hold = preferences.holdNextWrite = Completer<void>();
      final saving = workspace.logTimer((draft) async => draft);
      try {
        await preferences.writeEntered.future.timeout(timeout);
        repository.failLoad = true;
        await workspace.load().timeout(timeout);
        expect(workspace.loadError, isNotNull);
      } finally {
        hold.complete();
        await saving.timeout(timeout);
      }

      expect(repository.attemptedSaves, isEmpty);
      expect(workspace.hasTimerActive, isTrue);
      expect((await LiveTimerStore.read())?.sessionId, 'session-awaiting-log');
    },
  );
}
