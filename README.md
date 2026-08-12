# Work Tracker

Work Tracker is an Android-first Flutter app for recording the work you complete, reviewing your week, and building a clearer picture of where your time goes.

## Getting started

1. Install Flutter 3.41.1 or newer with Android tooling configured.
2. From this directory, run `flutter pub get`.
3. Start an emulator or connect an Android device.
4. Run `flutter run`.

On first launch, choose an empty workspace or explore sample entries. Sample entries are marked as sample data and are hidden from Insights and CSV exports by default; the Settings toggle can include them when needed. You can log or edit work with a project, category, duration, date, and note; manage projects; search the timeline with a debounced query; filter by category, project, or date range; review weekly insights with week navigation and a 4-week trend; delete entries with confirmation and undo; adjust the weekly goal and week boundary; toggle daily reminders; and copy a CSV summary from Settings.

Entries, projects, and preferences are stored locally in a normalized Drift/SQLite database with indexes for date, project, category, and title queries. Existing v2/v3 SharedPreferences snapshots and legacy per-key data are migrated on first database access and then removed after a successful transaction. Settings can save or share a complete version-5 JSON workspace backup, restore a validated backup transactionally, merge entries without silently overwriting ID conflicts, restore sample data, or clear the workspace. Backups include sample entries and preferences regardless of the Insights/CSV sample-data filter. Daily reminders are scheduled at 6:30 PM through local notifications when enabled.

## Checks

Run `flutter analyze` and `flutter test` before making a release build.

## Android release signing

For a distributable build, copy `android/key.properties.example` to `android/key.properties`, fill in `keyAlias`, `keyPassword`, `storeFile`, and `storePassword`, and place the referenced keystore under the ignored Android signing paths. Without that file, the release artifact is intentionally unsigned rather than silently using the debug key. The Gradle wrapper scripts and wrapper JAR are committed so a clean clone can build without relying on a local Flutter-generated wrapper.
