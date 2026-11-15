import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'live_timer_store.dart';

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
  static String? _launchAction;

  /// Set by the app shell to translate notification actions into controller
  /// calls while the app is running.
  static void Function(String actionId)? onAction;

  /// Initializes the plugin and captures whether the app was launched from a
  /// notification. Call once at startup; safe to await repeatedly.
  static Future<void> bootstrap() => _bootstrapFuture ??= _runBootstrap();

  static Future<void> _runBootstrap() async {
    try {
      await ensureInitialized();
      await _deleteRetiredChannels();
      final details = await _plugin.getNotificationAppLaunchDetails();
      if (details?.didNotificationLaunchApp ?? false) {
        _launchAction = details?.notificationResponse?.actionId;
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
  static Future<String?> launchedAction() async {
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
    final actionId = response.actionId;
    if (actionId != null) onAction?.call(actionId);
  }

  /// Schedules (or cancels) the daily reminder notification.
  static Future<void> scheduleDailyReminder({
    required bool enabled,
    required int hour,
    required int minute,
  }) async {
    try {
      await _plugin.cancel(id: reminderNotificationId);
      if (!enabled) return;
      // bootstrap() removes the channels retired by the rename before the
      // reminder is re-posted on the current one.
      await bootstrap();
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await android?.requestNotificationsPermission();
      await _plugin.zonedSchedule(
        id: reminderNotificationId,
        title: 'What did you work on today?',
        body: 'Take a minute to log the work you moved forward.',
        scheduledDate: _nextOccurrence(hour, minute),
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            reminderChannelId,
            'Grove reminders',
            channelDescription: 'Daily reminder to log completed work',
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );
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
  }) async {
    try {
      await ensureInitialized();
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      await android?.requestNotificationsPermission();
      await _plugin.show(
        id: liveTimerNotificationId,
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
        payload: liveTimerPayload,
      );
    } catch (error) {
      debugPrint('Live timer notification unavailable: $error');
    }
  }

  static Future<void> cancelLiveTimer() async {
    try {
      await ensureInitialized();
      await _plugin.cancel(id: liveTimerNotificationId);
    } catch (error) {
      debugPrint('Unable to clear live timer notification: $error');
    }
  }

  static tz.TZDateTime _nextOccurrence(int hour, int minute) {
    final now = tz.TZDateTime.now(tz.local);
    var scheduled = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );
    if (!scheduled.isAfter(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }
    return scheduled;
  }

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
  unawaited(_handleBackgroundAction(response));
}

Future<void> _handleBackgroundAction(NotificationResponse response) async {
  try {
    final actionId = response.actionId;
    if (actionId != NotificationService.pauseActionId &&
        actionId != NotificationService.resumeActionId) {
      return;
    }
    final state = await LiveTimerStore.togglePause();
    if (state == null) return;
    final project = state.project.trim();
    final category = state.category.trim();
    final detail = category.isEmpty ? project : '$project · $category';
    await NotificationService.showLiveTimer(
      title: state.title.trim().isEmpty ? 'Focus session' : state.title.trim(),
      detail: detail,
      elapsed: state.elapsed,
      isRunning: state.isRunning,
    );
  } catch (error) {
    debugPrint('Live timer notification action unavailable: $error');
  }
}
