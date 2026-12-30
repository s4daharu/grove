# UI overhaul

This implements the mobile-first “quiet instrument” direction without changing
repositories, services, the controller API, database schema, or backup format.

## Implementation choices

- Version is **0.4.2+1**, not the plan's 0.4.0: the starting checkout was
  already 0.4.0, and the post-install audit adds fixes after 0.4.1.
  `lib/app_info.dart` owns the displayed version.
- On short phones (under 740 dp high), recent entries precede quick log.
  This meets the first-entry-visible requirement including the navigation dock.
- Timeline uses cached day groups and lazy `SliverList.builder`s inside
  `SliverMainAxisGroup`s. This preserves genuinely sticky day headings without
  eagerly constructing entry cards.
- Explicit deletion and swipe deletion both retain confirmation and Undo.
- The optional backup-status read is omitted; no service reads were added.
- The light danger tint uses 10% rather than the draft's 12%: the expanded
  contrast test measured the draft ink-on-tint pair at 4.48:1.
- Existing widget names/imports remain valid; entry cards are restyled in
  `WorkEntryTile` rather than replacing its public API.
- Compact Insights chart and calendar labels use shared text tokens. Some
  retained controls still use local dimensions; the plan does not claim that
  every numeric layout constant has been removed.

## Automated coverage

- WCAG AA semantic text/category/hero/fill pairs and calendar heat-label contrast.
- Deterministic project colors and heat thresholds.
- Dock tab mapping, Log action and long-press shortcut.
- First entry visible at 360 × 640 including the dock.
- 320 dp / 1.3× text in both themes, including expanded timer controls.
- Two-column Home and Insights, and lazy construction with 5,000 Timeline entries.
- Editor discard guard and duration stepper.
- Back, barrier and drag dismissal all respect the editor discard guard;
  save remains reachable above the keyboard on short phones.
- Filter sheets and removable filter chips preserve search text.
- Timer project edits survive live ticks; long titles/projects/durations and
  notes are covered at 320 dp / 1.3× text.
- Calendar grid/weekly navigation uses calendar dates across DST; the heatmap
  displays exactly the same 84-day range counted by its summary.
- The shared UI kit is exercised in both themes at 320 dp / 1.3× text;
  selected chip rows reveal the current selection without moving the parent.
- Mini-player tap opens Focus without logging; Focus pause/resume/log.
- Existing entry, search/filter, calendar, persistence, notification-action,
  project, and backup regression tests.
- Existing goldens plus mobile Home/empty/dark/scaled, Timeline light/dark,
  editor, detail sheet, Settings, Focus and Insights snapshots.
- Final visual review corrected clipped numeric editor fields, disabled-looking
  passive category labels, and tonal actions inheriting solid-button colors.

## Floating dock follow-up (0.4.4)

The phone shell now extends its body beneath the dock. All four screen
viewports keep their bottom edge open and apply the shell-provided bottom
inset as trailing scroll padding instead of a fixed SafeArea. This removes the
solid reserved strip around the pill while keeping final content reachable.
The inset also accounts for the mini player; tablets retain the rail layout.
Validation: clean analysis and **113 passing tests**, including dock/viewport
geometry on all four tabs at 320/360 dp with 0/24 dp system insets and the
mini player visible. Mobile goldens now exercise the extended-body layout.
The signed arm64 0.4.4 APK (versionCode 404) was verified, archived, and
installed in place on the Samsung SM-S938B. The floating dock was visually
checked over existing entries; AndroidRuntime/Flutter error logs were empty.

## Insights follow-up (0.4.5)

- Weekly bars and month cells announce the full date and duration, and only
  advertise a Timeline action when that date can be opened. At larger system
  text sizes, readable rows replace the dense charts and calendar cells.
- The 84-day activity sheet scrolls on short screens and offers day totals as
  an alternative to the heatmap. Its range is the same in either view.
- Breakdown selection follows the category or project through refresh and
  sorting. Timeline drill-down includes the last calendar day of the selected
  week across daylight-saving transitions, and outdated Insights reads are
  ignored if the query source is removed.
- No repository, database, timer, or backup-format changes.
- Timeline and entry-detail snapshots pin the reference date for labels like
  “Yesterday,” so they no longer drift with the day the tests run.

Local validation on Flutter 3.47.5: clean analysis, 119 passing Flutter
tests in UTC and America/New_York, and three launcher-icon tests. The DST
drill-down, reordered breakdown, and obsolete-query regressions reproduce
on the previous version. The Android debug bundle and ARM64 Dart release
compile succeeded. Full APK packaging requires the configured NDK; it was
unavailable in the local environment. On-device checks are still pending.

## Timer and logging accessibility (0.4.6)

- The mini player exposes separate controls to open Focus and pause or resume
  the timer. The timer state and elapsed time are available to screen readers;
  the decorative progress bar is not announced as a completion percentage.
- At large text sizes the elapsed time moves below the session details.
  The discard confirmation scrolls on short screens, keeps the safer choice
  first, and resets the timer only after explicit confirmation.
- The floating Log button exposes a named screen-reader action for its options.
  Long-press and normal tap still open separate flows. Focus action captions
  no longer duplicate their accessible button labels.
- Logging, timer persistence, workspace data, and backup formats are unchanged.

Local validation on Flutter 3.47.5: 122 passing Flutter tests, clean analysis,
three launcher-icon tests, and a successful Android ARM64 Dart release compile.
The short-screen discard overflow reproduces on 0.4.5. The new widget tests
cover opening Focus, independent pause/resume, cancel versus discard, and the
named Log action. Physical Android and TalkBack checks are still separate.

## Entry editor keyboard and validation (0.4.7)

- Save stays fixed when the form has room. When the keyboard leaves very
  little height, Save scrolls with the form instead of crowding out the fields.
  Changing between those layouts preserves the draft and input focus.
- Saving an invalid entry scrolls to the first field that needs correction.
- Entry and Focus discard prompts share a scrollable review with the keep
  choice first. Cancel preserves the draft or session, and discarding still
  requires explicit confirmation.
- Regression tests exercise a 320 dp keyboard viewport at 2× text in both
  themes. They reproduce the old overflow and hidden validation on 0.4.6.

Local validation on Flutter 3.47.5: clean analysis, 126 Flutter tests, and
three launcher-icon tests. The only snapshot changes are the displayed version.
No APK workflow was run for this change; physical keyboard and TalkBack checks
remain open.

## Backup recovery safeguards (0.4.8)

- Resetting or replacing an existing workspace now requires a completed local
  recovery copy. If backup storage is unavailable, Grove leaves the current data
  untouched and shows why the operation stopped. A fresh install can still
  restore without an existing workspace to protect.
- Local snapshots are written to a temporary file and renamed after writing.
  Rapid safety captures get distinct names, and an unreadable snapshot no
  longer hides the other recovery copies.
- Backup format, merge behavior, and Google Drive permissions are unchanged.

Local validation on Flutter 3.47.5: clean analysis, 133 Flutter tests, and
three launcher-icon tests. The previous version reproduced a reset that removed
entries after the safety copy failed. No APK workflow was started.

## Repeatable backup merges (0.4.9)

- Merging the same backup again reuses unchanged copies previously created for
  ID conflicts. Grove skips a merge that would add no entries or projects.
- A conflict copy never takes another entry's original backup ID. Edits to an
  earlier copy and independently identified entries are preserved, even if
  some of their content matches. Existing project names and preferences win.
- The backup format, replacement flow and safety-copy requirement are unchanged.

Local validation on Flutter 3.47.5: 140 Flutter tests, three launcher-icon
tests, and clean analysis. The Restore-screen test reproduces a third entry
after merging the same file twice on 0.4.8, and confirms two entries and no
second write on 0.4.9. No APK workflow was started.

## Week blocks on Today (0.4.19)

- Indigo palette and Red Hat Display replace the paper palette and Fraunces
  across the app. Orange (`live`) only ever marks a running timer.
- One chart replaces Today's date strip and goal meter. Six hours fill its
  height; a longer day rescales the week. The live timer adds a block to today
  but never counts toward a logged total.
- Today lists only the selected day. Earlier days are reached from the chart
  or Timeline, instead of a mixed list of recent entries.
- Entry rows on Today have no overflow menu. Edit, Log again and Delete are in
  the detail sheet, and Edit and Delete remain as swipes.
- Phones open Settings from Today, which leaves room for a wider Log button.

## Log sheet (0.4.20)

- Recent work moved here from Today's Quick repeat. A tap logs it to the
  chosen day with Undo; a hold (or the matching accessibility action) fills the
  form. A typed draft is never dropped without asking.
- The keyboard opens at once only when there is no recent work to show.
- The slider covers 15 minutes to 4 hours in quarter hours. Any other time is
  entered exactly by tapping the total, and stays exact until the slider moves.
- The save button states the time and day. Editing keeps "Save changes".
- The same form serves edits, Log again and the Focus review.

## Focus (0.4.21)

- Focus is dark in both themes. The clock and this session's block are orange
  while running and neutral when paused; "Running" or "Paused" says so too.
- This session sits above the work logged today, each block as tall as its
  time. Up to four entries show; beyond that, three and a combined block.
- The day total includes the live session, unlike totals on Today and Insights.
- The title is edited in place. Project and category open a sheet.
- Pause and "Finish and log" stay pinned. With little height or large text they
  follow the clock instead. Finishing still opens the Log form for review.

## Timeline (0.4.22)

- Each day has a bar of its time by category. Bars share one scale, so a longer
  bar is a longer day: six hours fill the width, a longer day rescales the list,
  and past twelve hours a bar is simply full.
- One Filter button replaces the category and project menus. Active filters
  show as removable chips with the matching count and total; that summary is
  hidden otherwise, because each day already states its total.
- Rows match Today: a block sized by time, with actions in the detail sheet and
  swipes. The connecting line and overflow menu are gone.
- The day name and total stay pinned while scrolling; the bar does not.

## Log sheet without recent work (0.4.23)

- The Log again section is removed, with its one-tap save and Undo. The sheet
  opens ready to type. To repeat work, open an entry and choose Log again.

## Insights (0.4.24)

- The screen opens with its conclusion, such as "2h 20m ahead of last week", and
  the figures behind it. The comparison counts completed days only; today's time
  is added as "with today". With nothing to compare, it states the week's total.
- The chart stacks each day by category or project, whichever the breakdown
  below uses, in the same colors. Six hours fill it unless a longer day rescales
  the week. The breakdown bars replace the ring chart.
- Goal, total, average and busiest day follow as "The week in numbers", then the
  four-week trend and the weekday pattern.
- The month calendar and the last 12 weeks open as sheets from two buttons.
- The Settings layout is not redesigned yet.

## One mobile system (0.4.25)

This replaces the week blocks (0.4.19), the dark-only Focus page (0.4.21) and
the Timeline day bars (0.4.22). Each screen had grown its own layout.

- Every page shares one title style, one page margin and one flat card.
  Surfaces are neutral, with indigo as the only accent.
- Settings is back in the dock, with Log in the center. Back returns to Today
  from any other tab.
- Today is a day strip, one summary card and the day's entries. The title names
  the chosen day. The summary has the day's total, Start focus and the week
  against its goal. The weekly chart stays on Insights.
- Entry rows lead with a category icon, and a day's rows form one card on both
  Today and Timeline.
- Insights sections and Settings groups are cards, and Insights has a title.
- Focus follows the app theme and lists today's work instead of drawing blocks.
  Orange marks a running timer with a dot or icon, not a full bar.
- Start focus opens Focus with the title ready to type. Today browses earlier
  weeks by swipe or arrow and never moves past the current one.
- The Log sheet is tighter, so Add a note shows on a 360 × 720 screen.

## Follow-up (0.4.26)

- Insights puts this week and last week side by side, then says which days both
  cover and how much of today is left out. This replaces the 0.4.24 sentence.
- A day without work is one row. Phones point to the dock's Log button instead
  of repeating it; tablets keep a Log entry button.
- Tablets use the phone's Start focus button and running timer card. The card
  also edits the title, category and project in place, so starting a session
  there does not leave Today.

## Timeline as the start page (0.4.27)

This replaces the Today page from 0.4.25 and its 0.4.26 follow-up.

- Today is gone. Most days hold only a few entries, so a page for one day
  looked empty. Grove opens on Timeline, which always shows recent work.
- A week card leads the entries with the current week's days, total, goal and
  timer button. Day tiles use the Insights calendar tints. Earlier weeks need
  no browsing controls because they are further down the same page.
- The dock is Timeline, Insights and Settings, with Log at the end.
- Tablets show the same mini player as phones on every tab. Session title,
  category and project are edited in Focus, not in a card on the page.
- Theme changes apply in one frame. The old fade showed both themes at once.

## Remaining release acceptance

Golden fixtures contain synthetic data, not device exports. Run the Insights
regressions with `TZ=America/New_York` to exercise a DST transition.

Automated widget tests do not establish real-device frame timings or TalkBack
usability. Before publishing:

- Review TalkBack focus order, announcements, and touch targets on Android.
- Check gesture and three-button navigation, keyboard/sheet dismissal and
  system text scaling on physical 320 / 360 / 412 dp phones.
- Profile cold start and long-list scrolling on a mid-range device.
- Exercise real notification launches and Google account consent.
- Google Drive OAuth requires registering the replacement signing certificate
  in Google Cloud and configuring the Web client ID; GitHub signing secrets
  alone cannot configure Google authorization.

## Signing and installation

A signed arm64 release of 0.4.1 was installed and launched successfully on
the connected Samsung SM-S938B. Its Android versionCode is 401, matching CI.
The audited 0.4.2 release (versionCode 402) was then signature-verified,
archived outside the build tree, and installed in place with `adb install -r`.
Launch was visually checked with the existing workspace still present;
the app's AndroidRuntime/Flutter error log was empty.
The signing key and credentials are stored outside the repository with
owner-only permissions; all four GitHub release-signing secrets were updated.
No private signing material belongs in this repository.

Use `--target-platform android-arm64` without `--split-per-abi` when matching
CI APKs: Flutter's ABI split versionCode offset would otherwise prevent a normal
CI build from updating the installed app. Always pass the semver-derived
`--build-number` used by CI.

## Unified flat design (0.4.16)

A single palette now spans Today, Timeline, Insights, Settings, Focus and
the entry interface: warm paper in light mode, charcoal in dark mode, and
a muted blue action and selection accent. The dock and timer use the same
visual vocabulary across tabs, including the existing tablet rail. Text,
form fields and information panels remain opaque; there is no backdrop blur.

The redesign preserves existing timer, entry, reminder and backup behavior.
Tests should keep dialog and sheet states under the same visual review as
the top-level screens, including dark mode, narrow widths and large text.
