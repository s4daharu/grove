# Daily reminder timing on Android

In Grove 0.4.12, the time picker saved local hours and minutes, but the
reminder used the Dart time-zone package’s default UTC location. On a
phone in India, choosing 18:30 therefore targeted midnight local time.
The alarm was also always inexact, so Android could deliver it later.

Grove 0.4.13 reads Android’s time-zone ID and schedules the chosen time
in that zone. Opening Grove replaces the previous schedule. Returning to
Grove after changing time zones or granting exact-alarm access rechecks
the schedule without replacing an unchanged alarm. Editing the time or
turning the reminder off is serialized so an earlier operation cannot
overwrite the latest choice.

If Android already allows exact alarms for Grove, Grove uses that
access. Otherwise it schedules an inexact alarm, which Android may
delay, especially during battery saving. The app does not grant or
request exact-alarm access automatically. Keep Grove notifications
enabled; for more precise timing, allow Grove under Android’s
**Alarms & reminders** settings if that option is available.

The regression tests check India’s time zone, the initial wall-clock
calculation over daylight-saving transitions, zone changes on return,
exact-alarm denial and ordering of schedule/cancel. Android’s notification
plugin controls recurrence after handoff. Physical delivery, reboot,
and changes while Grove is never reopened require separate device checks.
