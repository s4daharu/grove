# Memory

## Project Overview
See @README.md for the project overview and @pubspec.yaml for dependencies. This is a Flutter/Dart project — there is no package.json; use `flutter pub get`, `flutter analyze`, and `flutter test` instead of npm commands.

## Code Style Guidelines
- Use descriptive variable names
- Follow existing patterns in the codebase
- Extract complex conditions into meaningful boolean variables

## Architecture Notes
- `WorkspaceController` holds all workspace state (entries, projects, preferences) and coordinates persistence through the repository; `WorkTrackerApp` owns it and `AppShell` wires it to the screens.
- Storage uses a normalized Drift/SQLite database (`WorkTrackerDatabase`); legacy SharedPreferences data is migrated on first access.
- `WorkspaceSnapshot` is the interchange format for save/load and version-7 JSON backups (`WorkspaceBackup`).
- Entry forms share one `WorkEntryEditor` widget; week math and active-day counting live in `models/work_entry.dart`.
- `ReminderScheduler` schedules the daily local notification and degrades silently when unavailable.
- Regenerate drift code after changing table definitions with `dart run build_runner build`.

## Common Workflows
- Regenerate the Android launcher icons after replacing `assets/icon/icon.png`: `python3 tool/generate_launcher_icons.py` (needs pillow and numpy).
- Validate before a release build: `flutter analyze && flutter test`.
- Debug: `flutter run`.
- Build a release APK: `flutter build apk --release --split-per-abi`.
- Signing: copy `android/key.properties.example` to `android/key.properties` and point it at a local keystore; both files are gitignored. Without that file the release artifact is intentionally unsigned.
