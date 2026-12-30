# Memory

## Project Overview
See @README.md for the project overview and @pubspec.yaml for dependencies. This is a Flutter/Dart project — there is no package.json; use `flutter pub get`, `flutter analyze`, and `flutter test` instead of npm commands.

## Code Style Guidelines
- Use descriptive variable names
- Follow existing patterns in the codebase
- Extract complex conditions into meaningful boolean variables

## Architecture Notes
- Design tokens live in `lib/theme/app_tokens.dart` (`Theme.of(context).grove`); typography is in `app_text.dart`. Prefer semantic tint/ink pairs, not decorative chart solids, for readable labels. Shared UI lives in `lib/widgets/ui/`.
- Phone navigation uses `GroveNavBar` in the shell's `bottomNavigationBar`: Timeline, Insights, Settings, then the Log button (key `log-work-button`) at the end. Shell tab indices are 0–2, matching the tablet rail, and Back returns to Timeline from any other tab. The Log button always logs to today; long-press it for yesterday.
- Keep Scaffold’s default `extendBody: false`. The dock and active mini player reserve their measured height below the tabs. The dock’s SafeArea consumes the larger of the visible navigation inset and system gesture inset; do not add their heights or repeat them as scroll padding. A tab’s `MediaQuery.paddingOf(context).bottom` is zero in this shell.
- `FocusSessionPage` is presentation over the existing workspace timer; mini-player body taps minimize/expand focus, never log. Logging is always an explicit action.
- `WorkspaceController` holds all workspace state (entries, projects, preferences) and coordinates persistence through the repository; `GroveApp` owns it and `AppShell` wires it to the screens.
- Bottom sheets get their drag handle from the global `bottomSheetTheme` (`showDragHandle: true`); never draw a manual handle inside sheet content — that was the source of the old double-handle bug in the entry editor.
- Micro-interactions to reuse: `AnimatedCount` (rolling totals), `AppearIn` (list entries fade/slide in on insert), and the fade-through tab switch in `_selectTab` (`app_shell.dart`).
- Every page uses the same parts: a large title, `GroveCard` for grouped content (flat, `surfaceRaised`, `Radii.lg`) and `Space.gutter` as the only page margin. There is no Today page: people log a few entries a day, so a page for one day looks empty. Grove opens on Timeline, led by a `WeekCard` (the current week's days, total, goal and timer button) that the shell passes as `lead` and that a search or filter hides. In its `WeekStrip`, a day with work scrolls to its entries, an empty one up to today opens the Log sheet for that day, and an upcoming one does nothing. `WorkEntryTile` leads with `CategoryIcon`; pass `isFirst`/`isLast` so a day's rows, which build lazily on Timeline, read as one card. Its actions stay in the detail sheet and swipes. The shell owns the Focus route because the button that opens it leaves the tree once the timer runs. The Insights comparison counts completed days only, so an unfinished today never reads as falling behind.
- Grove uses neutral surfaces with one indigo accent in light and dark mode. `live` (orange) is reserved for a running timer, as a small mark rather than a text color or large fill: it is too light for text on the light canvas. Headings and totals use the bundled Red Hat Display; everything else uses Inter. The legacy `theme.appForest` getter is a compatibility alias for the semantic accent. Use paired tokens for solid fills and labels, and never introduce tab-specific palettes or use decorative hairlines as the only control boundary.
- Everything is named **Grove**: the Dart package (`grove`), the Gradle `namespace` and `applicationId` (`com.grove.app`), the Drift database (`grove.sqlite`), preference keys (`grove.*`), notification channel ids (`grove.*`), and backup file names. The remaining `work_tracker` literals are upgrade paths, not leftovers — keep them unless a new migration replaces them: `GroveDatabase.adoptLegacyDatabase` copies `work_tracker.sqlite` to `grove.sqlite` on first launch, `DriftGroveRepository` falls back to the pre-rename `work_tracker.*` preference keys, and `NotificationService` deletes the retired notification channels on startup.
- The live focus timer is persisted through `LiveTimerStore` (SharedPreferences) and deliberately kept out of workspace snapshots/backups.
- Storage uses a normalized Drift/SQLite database (`GroveDatabase`); legacy SharedPreferences data is migrated on first access.
- `LocalBackupService` rotates the newest five JSON snapshots (one daily, plus captures before a restore or reset) in the app documents directory; Settings lists and restores them.
- Android Auto Backup rules live in `android/app/src/main/res/xml/data_extraction_rules.xml` and `backup_rules.xml`; keep the two in sync. They include the drift database and local snapshots but exclude the live-timer prefs (`files/datastore/FlutterSharedPreferences.preferences_pb`).
- The Android toolchain matches the Flutter 3.47.5 template: Gradle 9.3.1, AGP 9.1.0, Kotlin 2.4.0. `android.newDsl=false` and `android.builtInKotlin=false` are pinned in `android/gradle.properties` because AGP 9's defaults for both don't match the Flutter Gradle plugin's Kotlin integration (it uses KGP); the JVM target is set through `kotlin { compilerOptions { } }`.
- `WorkspaceSnapshot` is the interchange format for save/load and version-7 JSON backups (`WorkspaceBackup`).
- Entry forms share one `WorkEntryEditor` widget; week math and active-day counting live in `models/work_entry.dart`.
- Theme changes apply in one frame (`themeAnimationStyle: AnimationStyle.noAnimation` in `main.dart`). `GroveTokens` cannot blend between palettes, so Material's default fade shows both themes at once, which reads as a flash.
- Focus follows the app theme. Its pinned buttons are the Scaffold's bottom bar so snack bars never cover them.
- Daily local copies run unawaited. A test that deletes its backup folder must first await `LocalBackupService.debugDailyCopies`.
- Open new work through `showLogWorkSheet`, which suggests the latest entry's project and category.
- Color tiles inside a scrolling form with `Material`, not `Ink`: ink paints on the sheet and escapes the scroll clip.
- Open other entry forms through `showWorkEntryEditorSheet`, not a raw modal bottom sheet: the guarded route also protects drag dismissal. Keyboard insets sit outside the editor's height constraint so its save action stays visible.
- `ReminderScheduler` schedules the daily local notification and degrades silently when unavailable.
- Regenerate drift code after changing table definitions with `dart run build_runner build`.

## Versioning
- `pubspec.yaml` `version:` is the version source of truth.
- The displayed app version follows standard `MAJOR.MINOR.PATCH` semver. Bump it on every change; `MINOR` and `PATCH` are free counters (e.g. `1.9.9` → `1.9.10`, `1.9.99` → `1.10.0`), but keep both below 100 so the derived Android `versionCode` stays ordered.
- Android `versionCode` is derived in CI as `MAJOR * 10000 + MINOR * 100 + PATCH`; it is never tracked by hand. Android rejects lower codes, so bump at least one version component for every published update and never move the version downwards.
- Gradle reads `flutter.versionCode`/`flutter.versionName`; CI passes `--build-name`/`--build-number` from the pubspec semver, and local builds fall back to the `+BUILD` suffix. Do not hand-maintain version numbers in `android/app/build.gradle.kts`.
- `lib/app_info.dart` defines `kAppVersion`, used by the Settings brand card and About UI; update it in the same change as the pubspec bump.
- Versioning must not depend on Git history, commit counts, or checkout depth.

## Common Workflows
- Launcher artwork lives in `assets/icon/`: `icon.png` is the full legacy tile and `mark.png` is the transparent adaptive/themed mark. Regenerate with `python3 tool/generate_launcher_icons.py` (needs pillow and numpy), then validate with `python3 -m unittest discover -s tool -p 'test_generate_launcher_icons.py'`. Keep the adaptive background colors in sync with the generator.
- Validate before a release build: `flutter analyze && flutter test`.
- Debug: `flutter run`.
- Build an arm64 release APK matching CI: `flutter build apk --release --target-platform android-arm64 --build-name=<pubspec semver> --build-number=<MAJOR*10000+MINOR*100+PATCH>`. Do not use `--split-per-abi` for this release channel: Flutter adds ABI versionCode offsets that can block subsequent normal CI updates. Apply the machine's CPU/Gradle resource caps to local builds.
- Signing: copy `android/key.properties.example` to `android/key.properties` and point it at a local keystore; both files are gitignored. Without that file the release artifact is intentionally unsigned.
