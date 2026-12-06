import 'package:flutter_test/flutter_test.dart';
import 'package:grove/services/reminder_time.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

void main() {
  setUpAll(tzdata.initializeTimeZones);

  test('6:30 p.m. in India is 13:00 UTC, not 18:30 UTC', () {
    final next = nextReminderOccurrence(
      now: DateTime.utc(2026, 12, 6, 12),
      location: tz.getLocation('Asia/Kolkata'),
      hour: 18,
      minute: 30,
    );
    expect(next.toUtc(), DateTime.utc(2026, 12, 6, 13));
    expect(next.location.name, 'Asia/Kolkata');
  });

  test('at the chosen minute the next reminder is tomorrow', () {
    final next = nextReminderOccurrence(
      now: DateTime.utc(2026, 12, 6, 13),
      location: tz.getLocation('Asia/Calcutta'),
      hour: 18,
      minute: 30,
    );
    expect(next.toUtc(), DateTime.utc(2026, 12, 7, 13));
  });

  test('the next local date preserves the time across a DST change', () {
    final next = nextReminderOccurrence(
      now: DateTime.utc(2026, 3, 7, 20),
      location: tz.getLocation('America/New_York'),
      hour: 9,
      minute: 30,
    );
    expect(next.toUtc(), DateTime.utc(2026, 3, 8, 13, 30));
    expect(next.hour, 9);
  });

  test('initial timestamp skips a nonexistent local minute', () {
    final next = nextReminderOccurrence(
      now: DateTime.utc(2026, 3, 8, 5),
      location: tz.getLocation('America/New_York'),
      hour: 2,
      minute: 30,
    );
    expect(next.toUtc(), DateTime.utc(2026, 3, 9, 6, 30));
  });
}
