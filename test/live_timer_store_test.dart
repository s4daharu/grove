import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:grove/services/live_timer_store.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:shared_preferences_platform_interface/types.dart';

final class _BlockingTimerPreferences extends InMemorySharedPreferencesAsync {
  _BlockingTimerPreferences() : super.empty();

  final entered = Completer<void>();
  final release = Completer<void>();

  @override
  Future<bool> setString(
    String key,
    String value,
    SharedPreferencesOptions options,
  ) async {
    if (value.contains('"id":"timer-1"') && value.contains('"revision":5')) {
      if (!entered.isCompleted) entered.complete();
      await release.future;
    }
    return super.setString(key, value, options);
  }
}

void main() {
  final start = DateTime.utc(2026, 12, 16, 10);
  final activeTimer = LiveTimerState(
    sessionId: 'timer-1',
    revision: 4,
    startedAt: start,
    accumulated: const Duration(seconds: 10),
    title: 'Write notes',
    project: 'Grove',
    category: 'Build',
  );

  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });
  tearDown(() => SharedPreferencesAsyncPlatform.instance = null);

  test(
    'pause and resume are explicit, revised, and ignore duplicate deliveries',
    () async {
      await LiveTimerStore.write(activeTimer);
      final paused = await LiveTimerStore.setRunning(
        false,
        sessionId: 'timer-1',
        revision: 4,
        at: start.add(const Duration(seconds: 5)),
      );
      expect(paused?.isRunning, false);
      expect(paused?.elapsed, const Duration(seconds: 15));
      expect(paused?.revision, 5);
      expect(
        await LiveTimerStore.setRunning(
          false,
          sessionId: 'timer-1',
          revision: 4,
          at: start.add(const Duration(seconds: 9)),
        ),
        isNull,
      );
      expect(
        await LiveTimerStore.setRunning(
          false,
          sessionId: 'timer-1',
          revision: 5,
        ),
        isNull,
      );
      final restartedAt = start.add(const Duration(seconds: 20));
      final resumed = await LiveTimerStore.setRunning(
        true,
        sessionId: 'timer-1',
        revision: 5,
        at: restartedAt,
      );
      expect(
        resumed?.startedAt?.millisecondsSinceEpoch,
        restartedAt.millisecondsSinceEpoch,
      );
      expect(resumed?.accumulated, const Duration(seconds: 15));
      expect(resumed?.title, 'Write notes');
      expect(resumed?.project, 'Grove');
      expect(resumed?.category, 'Build');
      expect(resumed?.revision, 6);
      expect(
        await LiveTimerStore.setRunning(
          false,
          sessionId: 'timer-1',
          revision: 4,
        ),
        isNull,
      );
      expect(
        await LiveTimerStore.setRunning(
          true,
          sessionId: 'timer-1',
          revision: 5,
        ),
        isNull,
      );
      expect((await LiveTimerStore.read())?.isRunning, true);
    },
  );

  test(
    'commands and conditional cleanup cannot change another session',
    () async {
      await LiveTimerStore.write(activeTimer);
      expect(
        await LiveTimerStore.setRunning(false, sessionId: 'old', revision: 4),
        isNull,
      );
      expect(
        await LiveTimerStore.write(
          const LiveTimerState(),
          expectedSessionId: 'old',
        ),
        false,
      );
      expect((await LiveTimerStore.read())?.sessionId, 'timer-1');
      expect(
        await LiveTimerStore.write(
          const LiveTimerState(),
          expectedSessionId: 'timer-1',
        ),
        true,
      );
      expect(
        await LiveTimerStore.setRunning(
          true,
          sessionId: 'timer-1',
          revision: 4,
        ),
        isNull,
      );
      expect(await LiveTimerStore.read(), isNull);
    },
  );

  test(
    'same-isolate duplicate delivery serializes its revision check and write',
    () async {
      await LiveTimerStore.write(activeTimer);
      final results = await Future.wait([
        LiveTimerStore.setRunning(
          false,
          sessionId: 'timer-1',
          revision: 4,
          at: start,
        ),
        LiveTimerStore.setRunning(
          false,
          sessionId: 'timer-1',
          revision: 4,
          at: start.add(const Duration(seconds: 5)),
        ),
      ]);
      expect(results.whereType<LiveTimerState>(), hasLength(1));
      expect(
        (await LiveTimerStore.read())?.accumulated,
        const Duration(seconds: 10),
      );
      expect(
        await LiveTimerStore.write(
          activeTimer.withDetails(title: 'Stale edits'),
        ),
        false,
      );
      expect((await LiveTimerStore.read())?.title, 'Write notes');
    },
  );

  test(
    'reads old timers and a cleared snapshot cannot resurrect legacy keys',
    () async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.withData({
            LiveTimerStore.startedAtKey: start.millisecondsSinceEpoch,
            LiveTimerStore.accumulatedKey: 2500,
            LiveTimerStore.titleKey: 'Old Timer',
          });
      final restored = await LiveTimerStore.read();
      expect(restored?.isRunning, true);
      expect(restored?.accumulated, const Duration(milliseconds: 2500));
      expect(restored?.title, 'Old Timer');
      expect(restored?.sessionId, isNull);
      await LiveTimerStore.write(const LiveTimerState());
      expect(await LiveTimerStore.read(), isNull);
    },
  );

  test(
    'upgrades an identified v2 timer without losing its background action',
    () async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.withData({
            'liveTimer.state.v2':
                '{"id":"timer-1","revision":4,"startedAt":1,"accumulated":100}',
          });
      final action = await LiveTimerStore.setRunning(
        false,
        sessionId: 'timer-1',
        revision: 4,
        at: DateTime.fromMillisecondsSinceEpoch(2001),
      );
      expect(action?.accumulated, const Duration(milliseconds: 2100));
      expect((await LiveTimerSnapshotStore().read())?.revision, 5);
      expect(
        await LiveTimerStore.write(action!, expectedSessionId: 'timer-1'),
        true,
      );
      expect((await LiveTimerSnapshotStore().read())?.revision, 5);
      expect(
        await LiveTimerStore.write(
          const LiveTimerState(),
          expectedSessionId: 'timer-1',
        ),
        true,
      );
      expect(await LiveTimerSnapshotStore().read(), isNull);
    },
  );

  for (final startReplacement in [false, true]) {
    final target = startReplacement ? 'replacement' : 'cleared';
    test(
      'a validated late background pause cannot change a $target active session',
      () async {
        final backend = _BlockingTimerPreferences();
        SharedPreferencesAsyncPlatform.instance = backend;
        final foreground = LiveTimerSnapshotStore();
        final background = LiveTimerSnapshotStore();
        await foreground.write(activeTimer);
        final notification = background.setRunning(
          false,
          sessionId: 'timer-1',
          revision: 4,
          at: start.add(const Duration(seconds: 3)),
        );
        try {
          // Pause has validated the displayed session and is awaiting its
          // preference write. Foreground proceeds through its independent queue.
          await backend.entered.future.timeout(const Duration(seconds: 2));
          expect(
            await foreground.write(
              const LiveTimerState(),
              expectedSessionId: 'timer-1',
            ),
            true,
          );
          if (startReplacement) {
            expect(
              await foreground.write(
                LiveTimerState(
                  sessionId: 'timer-2',
                  revision: 1,
                  startedAt: start,
                  title: 'Replacement',
                ),
              ),
              true,
            );
          }
        } finally {
          backend.release.complete();
        }
        final staleResult = await notification;
        final restored = await LiveTimerSnapshotStore().read();
        if (startReplacement) {
          expect(restored?.sessionId, 'timer-2');
          expect(restored?.title, 'Replacement');
          expect(restored?.isRunning, true);
          expect(restored?.revision, 1);
        } else {
          expect(restored, isNull);
        }
        expect(staleResult, isNull);
      },
    );
  }
}
