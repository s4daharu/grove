import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grove/services/live_timer_store.dart';
import 'package:grove/services/notification_service.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  AndroidFlutterLocalNotificationsPlugin.registerWith();
  const notifications = MethodChannel(
    'dexterous.com/flutter/local_notifications',
  );
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final active = <int, Map<Object?, Object?>>{};
  final posts = <int>[];
  var permissionRequests = 0;

  NotificationResponse action(String actionId, String sessionId, int revision) {
    return NotificationResponse(
      notificationResponseType:
          NotificationResponseType.selectedNotificationAction,
      id: NotificationService.timerNotificationId(sessionId, revision),
      actionId: actionId,
      payload: jsonEncode([
        NotificationService.liveTimerPayload,
        sessionId,
        revision,
      ]),
    );
  }

  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    active.clear();
    posts.clear();
    permissionRequests = 0;
    messenger.setMockMethodCallHandler(notifications, (call) async {
      switch (call.method) {
        case 'initialize':
          return true;
        case 'requestNotificationsPermission':
          permissionRequests++;
          return true;
        case 'show':
          final args = Map<Object?, Object?>.from(call.arguments as Map);
          final id = args['id'] as int;
          posts.add(id);
          active[id] = args;
          return null;
        case 'getActiveNotifications':
          return active.keys.map((id) => {'id': id}).toList();
        case 'cancel':
          active.remove((call.arguments as Map)['id']);
          return null;
      }
      return null;
    });
  });

  tearDown(() {
    SharedPreferencesAsyncPlatform.instance = null;
    messenger.setMockMethodCallHandler(notifications, null);
  });

  test(
    'notification response rejects reminder IDs, legacy payloads and malformed revisions',
    () {
      final valid = action(NotificationService.pauseActionId, 'timer-a', 2);
      expect(LiveTimerNotificationAction.fromResponse(valid)?.revision, 2);
      for (final invalid in [
        const NotificationResponse(
          notificationResponseType:
              NotificationResponseType.selectedNotificationAction,
          id: NotificationService.liveTimerNotificationId,
          actionId: NotificationService.pauseActionId,
          payload: NotificationService.liveTimerPayload,
        ),
        NotificationResponse(
          notificationResponseType: valid.notificationResponseType,
          id: NotificationService.reminderNotificationId,
          actionId: valid.actionId,
          payload: valid.payload,
        ),
        action(NotificationService.pauseActionId, 'timer-a', -1),
        action('unexpected-action', 'timer-a', 2),
      ]) {
        expect(LiveTimerNotificationAction.fromResponse(invalid), isNull);
      }
    },
  );

  test(
    'real background handler honors the displayed state and replaces only its timer notification',
    () async {
      final start = DateTime.now().subtract(const Duration(seconds: 10));
      await LiveTimerStore.write(
        LiveTimerState(
          sessionId: 'timer-a',
          startedAt: start,
          title: 'Work',
          project: 'Grove',
        ),
      );
      final runningId = NotificationService.timerNotificationId('timer-a', 0);
      final pausedId = NotificationService.timerNotificationId('timer-a', 1);
      final resumedId = NotificationService.timerNotificationId('timer-a', 2);
      expect({runningId, pausedId, resumedId}, hasLength(3));
      expect(resumedId * 16 + 15, lessThan(1 << 31));
      active[NotificationService.reminderNotificationId] = {
        'title': 'Reminder',
      };
      active[NotificationService.liveTimerNotificationId] = {
        'title': 'Legacy timer',
      };
      active[runningId] = {'title': 'Work'};

      final pause = action(NotificationService.pauseActionId, 'timer-a', 0);
      await handleTimerNotificationInBackground(pause);
      final paused = await LiveTimerStore.read();
      expect(paused?.revision, 1);
      expect(paused?.isRunning, false);
      expect(posts, [pausedId]);
      expect(
        active.keys,
        unorderedEquals([NotificationService.reminderNotificationId, pausedId]),
      );
      expect(permissionRequests, 0);

      await handleTimerNotificationInBackground(pause);
      expect(posts, [pausedId]);
      expect((await LiveTimerStore.read())?.accumulated, paused?.accumulated);
      final resume = action(NotificationService.resumeActionId, 'timer-a', 1);
      await handleTimerNotificationInBackground(resume);
      await handleTimerNotificationInBackground(pause);
      expect(posts, [pausedId, resumedId]);
      expect((await LiveTimerStore.read())?.isRunning, true);
      expect(
        active.keys,
        unorderedEquals([
          NotificationService.reminderNotificationId,
          resumedId,
        ]),
      );

      // A stale in-flight cleanup cannot clear the live replacement; an explicit
      // reset persisted before clearing still removes only the timer notification.
      await NotificationService.cancelLiveTimer();
      expect(active.containsKey(resumedId), true);
      await LiveTimerStore.write(
        const LiveTimerState(),
        expectedSessionId: 'timer-a',
      );
      await NotificationService.cancelLiveTimer();
      expect(active.keys, [NotificationService.reminderNotificationId]);
    },
  );
}
