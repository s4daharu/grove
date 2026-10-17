import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Schedules a daily reminder. Safe to call in tests and on platforms
/// without notification support; failures degrade silently.
class ReminderScheduler {
  ReminderScheduler._();

  static const _notificationId = 1001;
  static bool _initialized = false;

  static Future<void> schedule({
    required bool enabled,
    required int hour,
    required int minute,
  }) async {
    try {
      final plugin = FlutterLocalNotificationsPlugin();
      await plugin.cancel(id: _notificationId);
      if (!enabled) return;
      final android = plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await android?.requestNotificationsPermission();
      if (!_initialized) {
        tzdata.initializeTimeZones();
        await plugin.initialize(
          settings: const InitializationSettings(
            android: AndroidInitializationSettings('@drawable/ic_notification'),
          ),
        );
        _initialized = true;
      }
      await plugin.zonedSchedule(
        id: _notificationId,
        title: 'What did you work on today?',
        body: 'Take a minute to log the work you moved forward.',
        scheduledDate: _nextOccurrence(hour, minute),
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'work_tracker.reminders',
            'Work Tracker reminders',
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

  static tz.TZDateTime _nextOccurrence(int hour, int minute) {
    final now = tz.TZDateTime.now(tz.local);
    var scheduled = tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
    if (!scheduled.isAfter(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }
    return scheduled;
  }
}
