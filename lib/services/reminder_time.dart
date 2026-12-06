import 'package:timezone/timezone.dart' as tz;

/// Finds the next occurrence of a reminder at the selected local wall time.
/// Advancing the calendar date (not adding 24 hours) preserves the chosen
/// time across daylight-saving changes. Skip a nonexistent local time on
/// a clock-change day when choosing the initial timestamp. The native
/// notification plugin manages subsequent daily occurrences.
tz.TZDateTime nextReminderOccurrence({
  required DateTime now,
  required tz.Location location,
  required int hour,
  required int minute,
}) {
  if (hour < 0 || hour > 23 || minute < 0 || minute > 59) {
    throw ArgumentError('Reminder time is outside the local day.');
  }
  final local = tz.TZDateTime.from(now, location);
  for (var offset = 0; offset <= 3; offset++) {
    final date = DateTime.utc(local.year, local.month, local.day + offset);
    final candidate = tz.TZDateTime(
      location,
      date.year,
      date.month,
      date.day,
      hour,
      minute,
    );
    if (candidate.hour == hour &&
        candidate.minute == minute &&
        candidate.isAfter(local)) {
      return candidate;
    }
  }
  throw StateError('No valid reminder time found in the next four dates.');
}
