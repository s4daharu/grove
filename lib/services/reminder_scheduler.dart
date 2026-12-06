import 'notification_service.dart';

/// Schedules the daily reminder notification. Kept as a thin facade over
/// [NotificationService] so existing call sites stay unchanged.
class ReminderScheduler {
  ReminderScheduler._();

  static Future<void> schedule({
    required bool enabled,
    required int hour,
    required int minute,
    bool onlyIfChanged = false,
  }) {
    return NotificationService.scheduleDailyReminder(
      enabled: enabled,
      hour: hour,
      minute: minute,
      onlyIfChanged: onlyIfChanged,
    );
  }
}
