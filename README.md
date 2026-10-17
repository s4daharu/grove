# Work Tracker

Work Tracker is an Android-first Flutter app for recording the work you complete, reviewing your week, and building a clearer picture of where your time goes.

## Getting started

1. Install Flutter 3.47.5 or newer with Android tooling configured.
2. From this directory, run `flutter pub get`.
3. Start an emulator or connect an Android device.
4. Run `flutter run`.

You can log or edit work with a project, category, duration, date, and note; track work in real time with a persistent live focus stopwatch that survives restarts and mirrors itself in a notification with Pause, Resume, and Save actions; manage projects; quickly log with 1-tap smart presets; inspect work with an interactive 7-day week calendar strip; search the connected vertical timeline with a debounced query; filter by category, project, or date range; review weekly insights with a month calendar of per-day totals, an interactive animated donut chart, time-of-day distribution, and 4-week trend; track weekly hour targets with a radial goal gauge; delete entries with confirmation and undo or swipe-to-action; duplicate past tasks for today; choose the week boundary; toggle daily reminders at a custom time; pick a light, dark, or system theme; and save, share, or copy CSV summaries.

Entries, projects, and preferences are stored locally in a normalized Drift/SQLite database with indexes for date, project, category, and title queries. Existing v2/v3 SharedPreferences snapshots and legacy per-key data are migrated on first database access and then removed after a successful transaction. Settings can save or share a complete version-7 JSON workspace backup, restore a validated backup transactionally, merge entries without silently overwriting ID conflicts, or clear the workspace. The app also keeps a rotation of the newest five JSON snapshots in its documents directory — one saved the first time it opens each day, plus one taken before a restore or reset — which Settings can restore or save to a chosen file so a copy survives an uninstall. When device backup is enabled, Android includes the database and these snapshots in cloud and device-to-device backups, while the device-local live timer is excluded. Daily reminders are scheduled through local notifications when enabled.

## Checks

Run `flutter analyze` and `flutter test` before making a release build.

## Android release signing

For a distributable build, copy `android/key.properties.example` to `android/key.properties`, fill in `keyAlias`, `keyPassword`, `storeFile`, and `storePassword`, and place the referenced keystore under the ignored Android signing paths. Without that file, the release artifact is intentionally unsigned rather than silently using the debug key. The Gradle wrapper scripts and wrapper JAR are committed so a clean clone can build without relying on a local Flutter-generated wrapper.
