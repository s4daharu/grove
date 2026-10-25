# Grove

Grove is an Android-first Flutter app for recording the work you complete, reviewing your week, and building a clearer picture of where your time goes.

## Getting started

1. Install Flutter 3.47.5 or newer with Android tooling configured.
2. From this directory, run `flutter pub get`.
3. Start an emulator or connect an Android device.
4. Run `flutter run`.

You can log or edit work with a project, category, duration, date, and note; track work in real time with a persistent live focus stopwatch that survives restarts and mirrors itself in a notification with Pause, Resume, and Save actions; manage projects; quickly log with 1-tap smart presets; inspect work with an interactive 7-day week calendar strip; search the connected vertical timeline with a debounced query; filter by category, project, or date range; review weekly insights with a month calendar of per-day totals, an interactive animated donut chart, time-of-day distribution, and 4-week trend; track weekly hour targets with a radial goal gauge; delete entries with confirmation and undo or swipe-to-action; duplicate past tasks for today; choose the week boundary; toggle daily reminders at a custom time; pick a light, dark, or system theme; and save, share, or copy CSV summaries.

Entries, projects, and preferences are stored locally in a normalized Drift/SQLite database with indexes for date, project, category, and title queries. Existing v2/v3 SharedPreferences snapshots and legacy per-key data are migrated on first database access and then removed after a successful transaction. Settings can save or share a complete version-7 JSON workspace backup, restore a validated backup transactionally, merge entries without silently overwriting ID conflicts, or clear the workspace. The app also keeps a rotation of the newest five JSON snapshots in its documents directory — one saved the first time it opens each day, plus one taken before a restore or reset — which Settings can restore or save to a chosen file so a copy survives an uninstall. When device backup is enabled, Android includes the database and these snapshots in cloud and device-to-device backups, while the device-local live timer is excluded. Daily reminders are scheduled through local notifications when enabled.

## Optional Google Drive backups

In **Settings → Data → Google Drive backups**, connect a Google account, upload a version-7 JSON snapshot, browse dated copies, restore/merge a copy, or delete a cloud copy. Existing local backups and exports still work when offline. Only the Google Drive `drive.appdata` scope is requested: the snapshots live in app-specific hidden storage, **not** in My Drive. They are manually initiated backups, **not** continuous cross-device sync. Grove never stores OAuth tokens in its own database; the live focus timer is excluded, as with local backups. Cloud copies remain until explicitly deleted.

**One-time Android configuration:**

1. In a Google Cloud project, enable the **Google Drive API** and configure the OAuth consent screen (add test users if the app is in Testing).
2. Register Android OAuth clients for `com.grove.app` and (if using beta builds) `com.grove.app.beta`, with SHA-1 fingerprints for **each signing certificate** used (debug, and your stable release key). Signing with a fresh CI-generated key for every build will break Google Sign-In; configure persistent release-signing secrets first.
3. Create a **Web application OAuth client** in the same Google Cloud project. Supply its client ID (not a client secret) using `--dart-define=GOOGLE_WEB_CLIENT_ID=... ` when running/building. For GitHub Actions APK releases set the `GOOGLE_WEB_CLIENT_ID` repository secret. The build workflow passes it to Flutter automatically.
4. Install a build signed with a certificate registered in Google Cloud, and test connection and backup/restore on an Android device. OAuth configuration and Google account consent cannot be completed by changing repository code alone.

If an account is signed in but the Drive scope has not been granted, the sheet asks for consent instead of treating the session as connected. The **Reconnect access** button can renew permissions after an authorization error.

Google does not display these snapshots in the Drive UI. Backups are stored privately in Grove's `appDataFolder`, and Google Drive can delete that folder if the user disconnects or removes the app's data from Drive. Keep an exported JSON copy as an additional safeguard.

## Checks

Run `flutter analyze` and `flutter test` before making a release build.

## Android release signing

For a distributable build, copy `android/key.properties.example` to `android/key.properties`, fill in `keyAlias`, `keyPassword`, `storeFile`, and `storePassword`, and place the referenced keystore under the ignored Android signing paths. Without that file, the release artifact is intentionally unsigned rather than silently using the debug key. The Gradle wrapper scripts and wrapper JAR are committed so a clean clone can build without relying on a local Flutter-generated wrapper.
