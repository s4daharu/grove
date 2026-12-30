import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grove/data/grove_repository.dart';
import 'package:grove/main.dart';
import 'package:grove/models/work_entry.dart';
import 'package:grove/screens/app_shell.dart';
import 'package:grove/screens/focus_session_page.dart';
import 'package:grove/screens/settings_screen.dart';
import 'package:grove/screens/timeline_screen.dart';
import 'package:grove/theme/app_theme.dart';
import 'package:grove/widgets/ui/grove_nav_bar.dart';
import 'package:grove/widgets/ui/ledger_progress.dart';
import 'package:grove/widgets/week_card.dart';
import 'package:grove/widgets/work_entry_editor.dart';
import 'package:grove/widgets/work_entry_tile.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'support/start_page.dart';

/// A Thursday, in the week of Monday December 14.
final _today = DateTime(2026, 12, 17);

WorkEntry _entry(String title, DateTime date, int minutes) => WorkEntry(
  id: title,
  title: title,
  project: 'Studio',
  category: 'Build',
  duration: Duration(minutes: minutes),
  date: date,
);

final _entries = [
  _entry('Build review', _today, 90),
  _entry('Sprint planning', _today, 45),
  _entry('Client call', DateTime(2026, 12, 15), 60),
  _entry('Release notes', DateTime(2026, 12, 9), 120),
];

Finder _day(String label, [String? value]) => find.byWidgetPredicate(
  (widget) =>
      widget is Semantics &&
      widget.properties.label == label &&
      (value == null || widget.properties.value == value),
);

Future<void> _mount(
  WidgetTester tester,
  StartPage page, {
  Brightness brightness = Brightness.light,
  Size size = const Size(390, 844),
  double scale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(brightness: brightness),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(scale),
          disableAnimations: true,
        ),
        child: child!,
      ),
      home: Scaffold(
        body: page,
        bottomNavigationBar: GroveNavBar(
          selectedIndex: 0,
          onSelect: (_) {},
          onLog: () {},
          onLogLongPress: () {},
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _openApp(WidgetTester tester, WorkspaceSnapshot snapshot) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferencesAsyncPlatform.instance =
      InMemorySharedPreferencesAsync.empty();
  addTearDown(() => SharedPreferencesAsyncPlatform.instance = null);
  await tester.pumpWidget(
    GroveApp(repository: InMemoryGroveRepository(snapshot: snapshot)),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    await (FontLoader(
      'Inter',
    )..addFont(rootBundle.load('assets/fonts/Inter-Variable.ttf'))).load();
  });

  for (final brightness in Brightness.values) {
    testWidgets('the week leads into the history in $brightness', (
      tester,
    ) async {
      await _mount(
        tester,
        StartPage(entries: _entries, now: _today, goalHours: 20),
        brightness: brightness,
      );
      expect(find.text('3h 15m this week', findRichText: true), findsOneWidget);
      expect(find.text('16h 45m to go'), findsOneWidget);
      expect(find.byType(LedgerProgress), findsOneWidget);
      expect(find.text('Start focus').hitTestable(), findsOneWidget);
      expect(
        tester.getBottomLeft(find.byType(WeekCard)).dy,
        lessThan(tester.getTopLeft(find.byType(WorkEntryTile).first).dy),
      );
      // Earlier weeks need no browsing: they are already on the page.
      expect(find.text('Release notes'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a new week still opens on earlier work', (tester) async {
    await _mount(
      tester,
      StartPage(entries: _entries, now: DateTime(2026, 12, 21), goalHours: 20),
    );
    expect(find.text('Nothing yet'), findsOneWidget);
    expect(find.text('Last week: 3h 15m'), findsOneWidget);
    expect(find.byType(WorkEntryTile), findsWidgets);
  });

  testWidgets('the goal is stated once reached and hidden when off', (
    tester,
  ) async {
    await _mount(
      tester,
      StartPage(entries: _entries, now: _today, goalHours: 2),
    );
    expect(find.text('2h goal reached'), findsOneWidget);
    expect(find.textContaining('to go'), findsNothing);

    await _mount(tester, StartPage(entries: _entries, now: _today));
    expect(find.byType(LedgerProgress), findsNothing);
    expect(find.textContaining('goal'), findsNothing);
  });

  testWidgets('days show their entries, take new work or wait', (tester) async {
    final logged = <DateTime>[];
    await _mount(
      tester,
      StartPage(
        entries: [
          for (var i = 0; i < 12; i++) _entry('Task $i', _today, 20),
          _entry('Client call', DateTime(2026, 12, 15), 60),
          for (var i = 0; i < 12; i++)
            _entry('Old task $i', DateTime(2026, 12, 9), 20),
        ],
        now: _today,
        onLogDay: logged.add,
      ),
    );
    expect(_day('Today', '4h logged'), findsOneWidget);
    expect(find.text('Client call').hitTestable(), findsNothing);

    await tester.tap(_day('Dec 15', '1h logged'));
    await tester.pumpAndSettle();
    expect(find.text('Client call').hitTestable(), findsOneWidget);
    expect(logged, isEmpty);
    // The day lands right under the pinned search, not behind it.
    final searchBottom = tester
        .getBottomLeft(find.byKey(const ValueKey('timeline-search')))
        .dy;
    final headingTop = tester.getTopLeft(find.text('Tue, Dec 15')).dy;
    expect(headingTop, inInclusiveRange(searchBottom, searchBottom + 40));

    await tester.drag(find.byType(CustomScrollView), const Offset(0, 3000));
    await tester.pumpAndSettle();
    await tester.tap(_day('Yesterday', 'Nothing logged'));
    expect(logged, [DateTime(2026, 12, 16)]);
    await tester.tap(_day('Dec 18, upcoming'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(logged, hasLength(1), reason: 'work cannot be logged ahead');
    expect(tester.takeException(), isNull);
  });

  testWidgets('a search or filter leaves only its results', (tester) async {
    await _mount(tester, StartPage(entries: _entries, now: _today));
    tester
        .state<TimelineScreenState>(find.byType(TimelineScreen))
        .applyFilter(project: 'Studio');
    await tester.pumpAndSettle();
    expect(find.byType(WeekCard), findsNothing);
    await tester.tap(find.text('Clear all'));
    await tester.pumpAndSettle();
    expect(find.byType(WeekCard), findsOneWidget);
  });

  for (final active in [false, true]) {
    testWidgets('the timer action stays in reach at 200% text ($active)', (
      tester,
    ) async {
      var started = 0;
      var reviewed = 0;
      for (final entries in [_entries, const <WorkEntry>[]]) {
        await _mount(
          tester,
          StartPage(
            entries: entries,
            now: _today,
            goalHours: 40,
            hasActiveTimer: active,
            onStartFocus: () => started++,
            onLogSession: () => reviewed++,
          ),
          size: const Size(320, 640),
          scale: 2,
        );
        final action = find.text(active ? 'Log session' : 'Start focus');
        await tester.ensureVisible(action);
        await tester.pumpAndSettle();
        await tester.tap(action);
        expect(tester.takeException(), isNull);
      }
      expect((started, reviewed), active ? (0, 2) : (2, 0));
    });
  }

  testWidgets('Start focus opens an editable session that can be finished', (
    tester,
  ) async {
    await _openApp(
      tester,
      const WorkspaceSnapshot(projects: ['Studio'], isInitialized: true),
    );
    final workspace = tester.widget<AppShell>(find.byType(AppShell)).workspace;
    await tester.tap(find.text('Start focus'));
    await tester.pumpAndSettle();
    expect(find.byType(FocusSessionPage), findsOneWidget);
    expect(workspace.isTimerRunning, isTrue);
    final title = tester.widget<EditableText>(find.byType(EditableText));
    expect(title.focusNode.hasFocus, isTrue);
    tester.testTextInput.enterText('Write notes');
    await tester.pump();
    expect(workspace.timerTitle, 'Write notes');

    // The button that opened Focus is gone from the page by now.
    await tester.tap(find.text('Finish and log'));
    await tester.pumpAndSettle();
    final form = find.byType(WorkEntryEditor);
    expect(tester.widget<WorkEntryEditor>(form).entry?.title, 'Write notes');
    Navigator.of(tester.element(form)).pop();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    workspace.resetTimer();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a running timer never counts as logged time', (tester) async {
    await _openApp(
      tester,
      WorkspaceSnapshot(
        entries: [_entry('Done', calendarDate(DateTime.now()), 60)],
        projects: const ['Studio'],
        isInitialized: true,
      ),
    );
    final workspace = tester.widget<AppShell>(find.byType(AppShell)).workspace;
    workspace.startTimer();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Log session'), findsOneWidget);
    expect(find.text('1h this week', findRichText: true), findsOneWidget);
    workspace.resetTimer();
    await tester.pumpAndSettle();
    expect(find.text('Start focus'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a theme change never shows two themes at once', (tester) async {
    await _openApp(
      tester,
      const WorkspaceSnapshot(isInitialized: true, themeMode: 'light'),
    );
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    ThemeData theme() => Theme.of(tester.element(find.byType(SettingsScreen)));
    expect(theme().scaffoldBackgroundColor, GroveTokens.light.canvas);

    tester
        .widget<AppShell>(find.byType(AppShell))
        .workspace
        .changeThemeMode('dark');
    await tester.pump();
    // A fade would leave Material's colors between the two palettes here.
    expect(theme().scaffoldBackgroundColor, GroveTokens.night.canvas);
    expect(theme().colorScheme.onSurface, GroveTokens.night.ink);
    expect(theme().grove.dark, isTrue);
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
