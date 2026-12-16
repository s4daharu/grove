import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'live_timer_store.dart';
import 'reminder_time.dart';

/// A timer action bound to the session and revision displayed to the user.
class LiveTimerNotificationAction {
  const LiveTimerNotificationAction({
    required this.actionId,
    required this.sessionId,
    required this.revision,
  });

  final String actionId;
  final String sessionId;
  final int revision;

  static LiveTimerNotificationAction? fromResponse(
    NotificationResponse response,
  ) {
    final actionId = response.actionId;
    if (actionId != NotificationService.pauseActionId &&
        actionId != NotificationService.resumeActionId &&
        actionId != NotificationService.saveActionId) {
      return null;
    }
    final raw = response.payload;
    if (raw == null) return null;
    try {
      final data = jsonDecode(raw);
      if (data is! List ||
          data.length != 3 ||
          data[0] != NotificationService.liveTimerPayload) {
        return null;
      }
      final id = data[1];
      final revision = data[2];
      if (id is! String ||
          id.isEmpty ||
          revision is! int ||
          revision < 0 ||
          response.id !=
              NotificationService.timerNotificationId(id, revision)) {
        return null;
      }
      return LiveTimerNotificationAction(
        actionId: actionId!,
        sessionId: id,
        revision: revision,
      );
    } on FormatException {
      return null;
    }
  }
}

/// Central entry point for local notifications.
///
/// Owns the single [FlutterLocalNotificationsPlugin] instance, renders the
/// ongoing live-timer notification, and dispatches notification actions back
/// into the app. Everything degrades silently on platforms or tests where
/// notifications are unavailable.
class NotificationService {
  NotificationService._();

  static const reminderNotificationId = 1001;
  static const liveTimerNotificationId = 1002;
  static const liveTimerPayload = 'live_timer';
  static const _timerIdBase = 0x04000000;
  static const _timerIdMask = _timerIdBase - 1;

  /// flutter_local_notifications keys pending intents by notification ID and
  /// button position, replacing extras on reuse. Give each displayed timer
  /// revision its own key so stale Pause intents aren't rewritten as Resume.
  /// This range is disjoint from reminders and leaves id * 16 inside int32.
  static int timerNotificationId(String sessionId, int revision) {
    var hash = 5381;
    for (final unit in sessionId.codeUnits) {
      hash = (hash * 33 + unit) & _timerIdMask;
    }
    return _timerIdBase | ((hash + revision) & _timerIdMask);
  }

  static const reminderChannelId = 'grove.reminders';
  static const liveTimerChannelId = 'grove.timer';

  /// Channel ids used before the app was renamed to Grove. They are removed on
  /// startup so Android's notification settings do not list duplicates.
  static const _retiredChannelIds = [
    'work_tracker.reminders',
    'work_tracker.timer',
  ];

  static const pauseActionId = 'timer_pause';
  static const resumeActionId = 'timer_resume';
  static const saveActionId = 'timer_save';

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _initialized = false;
  static Future<void>? _bootstrapFuture;
  static LiveTimerNotificationAction? _launchAction;
  static Future<void>? _liveTimerQueue;

  static Future<void> _enqueueLiveTimer(Future<void> Function() work) {
    final pending = _liveTimerQueue;
    final result = pending == null
        ? Future<void>.sync(work)
        : pending.then((_) => work());
    late final Future<void> tail;
    void retire() {
      if (identical(_liveTimerQueue, tail)) _liveTimerQueue = null;
    }

    tail = result.then<void>(
      (_) => retire(),
      onError: (Object _, StackTrace _) => retire(),
    );
    _liveTimerQueue = tail;
    return result;
  }

  static const _reminderClock = MethodChannel('com.grove.app/reminder_clock');
  static Future<void> _reminderQueue = Future.value();
  static ({String zone, int hour, int minute, bool exact})? _reminderSchedule;

  /// Set by the app shell to translate notification actions into controller
  /// calls while the app is running.
  static void Function(LiveTimerNotificationAction action)? onAction;

  /// Initializes the plugin and captures whether the app was launched from a
  /// notification. Call once at startup; safe to await repeatedly.
  static Future<void> bootstrap() => _bootstrapFuture ??= _runBootstrap();

  static Future<void> _runBootstrap() async {
    try {
      await ensureInitialized();
      await _deleteRetiredChannels();
      final details = await _plugin.getNotificationAppLaunchDetails();
      if (details?.didNotificationLaunchApp ?? false) {
        final response = details?.notificationResponse;
        if (response != null) {
          _launchAction = LiveTimerNotificationAction.fromResponse(response);
        }
      }
    } catch (error) {
      debugPrint('Notification bootstrap unavailable: $error');
    }
  }

  static Future<void> _deleteRetiredChannels() async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    for (final channelId in _retiredChannelIds) {
      try {
        await android?.deleteNotificationChannel(channelId: channelId);
      } catch (error) {
        debugPrint('Unable to delete a retired notification channel: $error');
      }
    }
  }

  /// The action that launched the app, if any. Clears it once read.
  static Future<LiveTimerNotificationAction?> launchedAction() async {
    await bootstrap();
    final action = _launchAction;
    _launchAction = null;
    return action;
  }

  static Future<void> ensureInitialized() async {
    if (_initialized) return;
    tzdata.initializeTimeZones();
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@drawable/ic_notification'),
      ),
      onDidReceiveNotificationResponse: _handleMainResponse,
      onDidReceiveBackgroundNotificationResponse: notificationActionBackground,
    );
    _initialized = true;
  }

  static void _handleMainResponse(NotificationResponse response) {
    final action = LiveTimerNotificationAction.fromResponse(response);
    if (action != null) onAction?.call(action);
  }

  /// Serialize edits so a slow older schedule cannot overwrite a newer one.
  static Future<void> scheduleDailyReminder({
    required bool enabled,
    required int hour,
    required int minute,
    bool onlyIfChanged = false,
  }) {
    return _reminderQueue = _reminderQueue.then(
      (_) => _scheduleDailyReminder(
        enabled: enabled,
        hour: hour,
        minute: minute,
        onlyIfChanged: onlyIfChanged,
      ),
    );
  }

  static Future<void> _scheduleDailyReminder({
    required bool enabled,
    required int hour,
    required int minute,
    required bool onlyIfChanged,
  }) async {
    try {
      if (!enabled) {
        await _plugin.cancel(id: reminderNotificationId);
        _reminderSchedule = null;
        return;
      }
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (android == null) return;
      await bootstrap();
      final clock = await _reminderClock.invokeMapMethod<String, Object?>(
        'getClock',
      );
      final zone = clock?['zone'];
      if (zone is! String || zone.isEmpty) {
        throw StateError('Android did not report a time zone.');
      }
      final location = tz.getLocation(zone);
      final exact = clock?['exact'] == true;
      final desired = (zone: zone, hour: hour, minute: minute, exact: exact);
      if (onlyIfChanged && _reminderSchedule == desired) return;

      if (!onlyIfChanged) await android.requestNotificationsPermission();

      final scheduledDate = nextReminderOccurrence(
        now: DateTime.now(),
        location: location,
        hour: hour,
        minute: minute,
      );
      Future<void> post(bool useExact) => _plugin.zonedSchedule(
        id: reminderNotificationId,
        title: 'What did you work on today?',
        body: 'Take a minute to log the work you moved forward.',
        scheduledDate: scheduledDate,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            reminderChannelId,
            'Grove reminders',
            channelDescription: 'Daily reminder to log completed work',
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
          ),
        ),
        androidScheduleMode: useExact
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );

      // The same alarm ID replaces the previous one. Don't cancel it before
      // obtaining the current time zone and computing a valid target.
      try {
        await post(exact);
        _reminderSchedule = desired;
      } on PlatformException catch (error) {
        if (!exact || error.code != 'exact_alarms_not_permitted') rethrow;
        await post(false);
        _reminderSchedule = (
          zone: zone,
          hour: hour,
          minute: minute,
          exact: false,
        );
      }
    } catch (error) {
      debugPrint('Reminder scheduling unavailable: $error');
    }
  }

  /// Shows or refreshes the ongoing live-timer notification. While the timer
  /// runs, the notification uses a system chronometer so the elapsed time
  /// ticks without any app-side updates.
  static Future<void> showLiveTimer({
    required String title,
    required String detail,
    required Duration elapsed,
    required bool isRunning,
    String? sessionId,
    int revision = 0,
  }) => _enqueueLiveTimer(
    () => _showLiveTimer(
      title: title,
      detail: detail,
      elapsed: elapsed,
      isRunning: isRunning,
      sessionId: sessionId,
      revision: revision,
    ),
  );

  static Future<void> _showLiveTimer({
    required String title,
    required String detail,
    required Duration elapsed,
    required bool isRunning,
    required String? sessionId,
    required int revision,
    bool requestPermission = true,
  }) async {
    try {
      await ensureInitialized();
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (requestPermission) await android?.requestNotificationsPermission();
      if (sessionId == null ||
          !await _isCurrentTimer(sessionId, revision, isRunning)) {
        return;
      }
      final id = timerNotificationId(sessionId, revision);
      await _plugin.show(
        id: id,
        title: title,
        body: isRunning
            ? detail
            : 'Paused at ${_formatClock(elapsed)} · $detail',
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            liveTimerChannelId,
            'Grove timer',
            channelDescription: 'Ongoing status of the live focus timer',
            importance: Importance.low,
            priority: Priority.low,
            ongoing: true,
            autoCancel: false,
            onlyAlertOnce: true,
            silent: true,
            showWhen: isRunning,
            when: isRunning
                ? DateTime.now().subtract(elapsed).millisecondsSinceEpoch
                : null,
            usesChronometer: isRunning,
            category: AndroidNotificationCategory.stopwatch,
            actions: [
              if (isRunning)
                const AndroidNotificationAction(
                  pauseActionId,
                  'Pause',
                  cancelNotification: false,
                )
              else
                const AndroidNotificationAction(
                  resumeActionId,
                  'Resume',
                  cancelNotification: false,
                ),
              const AndroidNotificationAction(
                saveActionId,
                'Save',
                showsUserInterface: true,
                cancelNotification: false,
              ),
            ],
          ),
        ),
        payload: jsonEncode([liveTimerPayload, sessionId, revision]),
      );
      if (!await _isCurrentTimer(sessionId, revision, isRunning)) {
        await _plugin.cancel(id: id);
        return;
      }
      await _cancelObsoleteTimerNotifications(
        keepId: id,
        stillCurrent: () => _isCurrentTimer(sessionId, revision, isRunning),
      );
    } catch (error) {
      debugPrint('Live timer notification unavailable: $error');
    }
  }

  static Future<bool> _isCurrentTimer(
    String sessionId,
    int revision,
    bool running,
  ) async {
    final latest = await LiveTimerStore.read();
    return latest != null &&
        latest.sessionId == sessionId &&
        latest.revision == revision &&
        latest.isRunning == running;
  }

  static Future<void> _cancelObsoleteTimerNotifications({
    int? keepId,
    required Future<bool> Function() stillCurrent,
  }) async {
    // Query by reserved IDs too: channelId is null below Android 8.
    final active = await _plugin.getActiveNotifications();
    if (!await stillCurrent()) return;
    if (keepId != liveTimerNotificationId) {
      await _plugin.cancel(id: liveTimerNotificationId);
    }
    for (final notification in active) {
      final id = notification.id;
      if (id == null ||
          id == keepId ||
          id == liveTimerNotificationId ||
          id < _timerIdBase ||
          id > (_timerIdBase | _timerIdMask)) {
        continue;
      }
      await _plugin.cancel(id: id, tag: notification.tag);
    }
  }

  static Future<void> cancelLiveTimer() => _enqueueLiveTimer(() async {
    try {
      await ensureInitialized();
      await _cancelObsoleteTimerNotifications(
        stillCurrent: () async => await LiveTimerStore.read() == null,
      );
    } catch (error) {
      debugPrint('Unable to clear live timer notification: $error');
    }
  });

  static String _formatClock(Duration duration) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (hours > 0) return '$hours:$minutes:$seconds';
    return '$minutes:$seconds';
  }
}

/// Handles timer actions selected from the notification while the app is not
/// running: the pause/resume state is written straight to storage and the
/// notification is refreshed. Runs in a background isolate.
@pragma('vm:entry-point')
void notificationActionBackground(NotificationResponse response) {
  unawaited(handleTimerNotificationInBackground(response));
}

/// The notification entry point shares this path with the bridge tests.
@visibleForTesting
Future<void> handleTimerNotificationInBackground(
  NotificationResponse response,
) async {
  try {
    final action = LiveTimerNotificationAction.fromResponse(response);
    if (action == null || action.actionId == NotificationService.saveActionId) {
      return;
    }
    final state = await LiveTimerStore.setRunning(
      action.actionId == NotificationService.resumeActionId,
      sessionId: action.sessionId,
      revision: action.revision,
    );
    if (state == null) return;
    final project = state.project.trim();
    final category = state.category.trim();
    final detail = category.isEmpty ? project : '$project · $category';
    await NotificationService._showLiveTimer(
      title: state.title.trim().isEmpty ? 'Focus session' : state.title.trim(),
      detail: detail,
      elapsed: state.elapsed,
      isRunning: state.isRunning,
      sessionId: state.sessionId,
      revision: state.revision,
      requestPermission: false,
    );
  } catch (error) {
    debugPrint('Live timer notification action unavailable: $error');
  }
}
