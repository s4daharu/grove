import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grove/services/notification_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  AndroidFlutterLocalNotificationsPlugin.registerWith();
  const clock = MethodChannel('com.grove.app/reminder_clock');
  const notifications = MethodChannel(
    'dexterous.com/flutter/local_notifications',
  );
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  test(
    'schedules the device zone, honours exact access and serializes edits',
    () async {
      var zone = 'Asia/Kolkata';
      var exact = false;
      var rejectExact = false;
      var cancelCalls = 0;
      Completer<void>? holdSchedule;
      final scheduleEntered = Completer<void>();
      final schedules = <Map<Object?, Object?>>[];
      Object? mode(Map<Object?, Object?> row) =>
          (row['platformSpecifics'] as Map)['scheduleMode'];
      messenger.setMockMethodCallHandler(clock, (call) async {
        expect(call.method, 'getClock');
        return {'zone': zone, 'exact': exact};
      });
      messenger.setMockMethodCallHandler(notifications, (call) async {
        switch (call.method) {
          case 'initialize':
          case 'requestNotificationsPermission':
            return true;
          case 'cancel':
            cancelCalls++;
            return null;
          case 'zonedSchedule':
            final schedule = Map<Object?, Object?>.of(call.arguments as Map);
            schedules.add(schedule);
            if (holdSchedule case final pending?) {
              if (!scheduleEntered.isCompleted) scheduleEntered.complete();
              await pending.future;
            }
            if (rejectExact && mode(schedule) == 'exactAllowWhileIdle') {
              throw PlatformException(code: 'exact_alarms_not_permitted');
            }
            return null;
          default:
            return null;
        }
      });
      addTearDown(() {
        messenger.setMockMethodCallHandler(clock, null);
        messenger.setMockMethodCallHandler(notifications, null);
      });

      Future<void> schedule({
        int hour = 18,
        int minute = 30,
        bool changed = false,
      }) => NotificationService.scheduleDailyReminder(
        enabled: true,
        hour: hour,
        minute: minute,
        onlyIfChanged: changed,
      );
      await schedule();
      expect(schedules.single['timeZoneName'], 'Asia/Kolkata');
      expect(schedules.single['scheduledDateTime'], endsWith('T18:30:00'));
      expect(mode(schedules.single), 'inexactAllowWhileIdle');
      expect(
        schedules.single['id'],
        NotificationService.reminderNotificationId,
      );
      expect(cancelCalls, 0);

      await schedule(changed: true);
      expect(schedules, hasLength(1));
      zone = 'Asia/Tokyo';
      exact = true;
      await schedule(changed: true);
      expect(schedules.last['timeZoneName'], 'Asia/Tokyo');
      expect(mode(schedules.last), 'exactAllowWhileIdle');

      rejectExact = true;
      await schedule();
      expect(schedules.skip(2).map(mode), [
        'exactAllowWhileIdle',
        'inexactAllowWhileIdle',
      ]);

      holdSchedule = Completer<void>();
      final earlier = schedule(hour: 9, minute: 10);
      await scheduleEntered.future;
      final disabled = NotificationService.scheduleDailyReminder(
        enabled: false,
        hour: 9,
        minute: 10,
      );
      await Future<void>.delayed(Duration.zero);
      expect(cancelCalls, 0);
      holdSchedule.complete();
      await Future.wait([earlier, disabled]);
      expect(cancelCalls, 1);
    },
  );
}
