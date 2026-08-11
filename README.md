# Work Tracker

Work Tracker is an Android-first Flutter app for recording the work you complete, reviewing your week, and building a clearer picture of where your time goes.

## Getting started

1. Install Flutter 3.41.1 or newer with Android tooling configured.
2. From this directory, run `flutter pub get`.
3. Start an emulator or connect an Android device.
4. Run `flutter run`.

The app opens with sample entries so the dashboard can be explored immediately. You can log or edit work with a project, category, duration, date, and note; start, pause, resume, adjust, discard, and finish a persisted live timer; manage projects; search the timeline; filter by category or date range; review weekly insights; delete entries with undo; adjust the weekly goal and week boundary; toggle reminders; and copy a CSV summary from Settings.

Entries, projects, preferences, and an active timer session are stored locally on the device. Authentication, reminder scheduling, and sync can be added as the product direction becomes clearer.

## Checks

Run `flutter analyze` and `flutter test` before making a release build.
