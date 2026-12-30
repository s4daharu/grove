# Grove

Grove is an Android-first Flutter app for recording the work you complete, reviewing your week, and building a clearer picture of where your time goes.

## Getting started

1. Install Flutter 3.47.5 or newer with Android tooling configured.
2. From this directory, run `flutter pub get`.
3. Start an emulator or connect an Android device.
4. Run `flutter run`.

You can log or edit work with a project, category, duration, date, and note; track work in real time with a persistent live focus stopwatch that survives restarts and mirrors itself in a notification with Pause, Resume, and Save actions; manage projects; see the current week fill in day by day; search a day-by-day timeline with a debounced query; filter by category, project, or date range; review weekly insights that open with a plain comparison, then a category and project breakdown, 4-week trend, weekday patterns, and a month calendar of per-day totals; track weekly hour targets with a progress ring; delete entries with confirmation and undo or swipe-to-action; duplicate past tasks for today; choose the week boundary; toggle daily reminders at a custom time; pick a light, dark, or system theme; and save, share, or copy CSV summaries.

### Interface

- Semantic light/dark palettes, bundled Red Hat Display and Inter typography, tinted category labels, and tabular duration numerals.
- A phone dock with Timeline, Insights and Settings beside one **Log** action. Long-press it for timer and yesterday shortcuts. The live timer sits above the dock. Tablets retain a navigation rail.
- Grove opens on Timeline. A card above the entries shows the current week: each day darkens with the time logged, over the week's total, progress toward the weekly goal and **Start focus**. Tap a day to jump to its entries, or an empty past day to log work for it.
- Full-screen **Focus** mode centers the live clock above a short list of today's work, with pause/resume, a **Finish and log** action, and confirmed discard in the overflow menu. Tapping the mini player opens Focus rather than logging accidentally.
- A lazy-built Timeline with sticky day totals, one card per day, and one Filter button for category, project and date.
- The Log sheet opens ready to type and starts from your latest project and category. It has a quarter-hour time slider with presets and exact entry, category choices, project and day, and a keyboard-safe button that states what it will save. Unsaved changes are guarded.
- Settings keeps everyday preferences inline, including a weekly goal of 1–168 whole hours or Off. **Projects** and **Data & backup** open separate pages. Motion honors the system reduce-animation preference.

Entries, projects, and preferences are stored locally in a normalized Drift/SQLite database with indexes for date, project, category, and title queries. Existing v2/v3 SharedPreferences snapshots and legacy per-key data are migrated on first database access and then removed after a successful transaction. **Settings → Data & backup** can save or share a version-7 JSON workspace backup, restore a validated backup transactionally, merge entries without silently overwriting ID conflicts, or clear the workspace. Grove tries to save one daily copy when an existing workspace loads. Replacing or clearing a workspace requires a local safety copy first. Grove keeps the newest five daily and safety snapshots in total. **Local backups** lets you restore a snapshot or save a copy outside the app so it survives an uninstall. When device backup is enabled, Android includes the database and these snapshots in cloud and device-to-device backups, while the device-local live timer is excluded. Daily reminders use the phone’s local time zone. Android can delay a reminder when exact alarms are unavailable; see [reminder timing](docs/daily-reminder-timing.md).

## Optional Google Drive backups

Builds without a Google web client ID show Drive as unavailable instead of prompting for sign-in. In configured builds, open **Settings → Data & backup → Google Drive backups** to connect a Google account, upload a version-7 JSON snapshot, browse dated copies, restore/merge a copy, or delete a cloud copy. Existing local backups and exports still work when offline. Only the Google Drive `drive.appdata` scope is requested: the snapshots live in app-specific hidden storage, **not** in My Drive. They are manually initiated backups, **not** continuous cross-device sync. Grove never stores OAuth tokens in its own database; the live focus timer is excluded, as with local backups. Cloud copies remain until explicitly deleted.

**One-time Android configuration:**

1. In a Google Cloud project, enable the **Google Drive API** and configure the OAuth consent screen (add test users if the app is in Testing).
2. Register Android OAuth clients for `com.grove.app` and (if using beta builds) `com.grove.app.beta`, with SHA-1 fingerprints for **each signing certificate** used (debug, and your stable release key). Signing with a fresh CI-generated key for every build will break Google Sign-In; configure persistent release-signing secrets first.
3. Create a **Web application OAuth client** in the same Google Cloud project. Supply its client ID (not a client secret) using `--dart-define=GOOGLE_WEB_CLIENT_ID=... ` when running/building. For GitHub Actions APK releases set the `GOOGLE_WEB_CLIENT_ID` repository secret. The build workflow passes it to Flutter automatically.
4. Install a build signed with a certificate registered in Google Cloud, and test connection and backup/restore on an Android device. OAuth configuration and Google account consent cannot be completed by changing repository code alone.

If an account is signed in but the Drive scope has not been granted, the sheet asks for consent instead of treating the session as connected. The **Reconnect access** button can renew permissions after an authorization error.

Google does not display these snapshots in the Drive UI. Backups are stored privately in Grove's `appDataFolder`, and Google Drive can delete that folder if the user disconnects or removes the app's data from Drive. Keep an exported JSON copy as an additional safeguard.

## Checks

Run `flutter analyze` and `flutter test` before making a release build.

## APK builds on GitHub

Pushes to `main` build the normal ARM64 APK. Open the completed **Build Android APK** run under **Actions** and download the APK archive from **Artifacts** within 14 days. After a successful checked build, Grove publishes the verified normal ARM64 APK and its checksum under **Releases** as a prerelease. Automatic publication requires the existing Grove signing certificate; a temporary-key APK stays in **Artifacts**. To publish a stable release or choose other variants and architectures, use **Run workflow**. Automatic prereleases do not send Discord or Telegram messages.

## Android release signing

Local release builds must match CI's version numbering: pass `--build-name`
from the pubspec semver and `--build-number=MAJOR*10000+MINOR*100+PATCH`.
For example, version `0.4.2` uses build number `402`. Use
`--target-platform android-arm64` without `--split-per-abi` for the normal
arm64 release channel; ABI split offsets otherwise block later CI updates.
On this machine, apply the resource caps in `AGENTS.md` when building.

For a distributable build, copy `android/key.properties.example` to `android/key.properties`, fill in `keyAlias`, `keyPassword`, `storeFile`, and `storePassword`, and place the referenced keystore under the ignored Android signing paths. Without that file, the release artifact is intentionally unsigned rather than silently using the debug key. The Gradle wrapper scripts and wrapper JAR are committed so a clean clone can build without relying on a local Flutter-generated wrapper.
