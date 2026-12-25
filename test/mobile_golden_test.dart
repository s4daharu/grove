import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grove/data/grove_repository.dart';
import 'package:grove/models/work_entry.dart';
import 'package:grove/screens/home_screen.dart';
import 'package:grove/screens/insights_screen.dart';
import 'package:grove/screens/settings_screen.dart';
import 'package:grove/screens/timeline_screen.dart';
import 'package:grove/screens/focus_session_page.dart';
import 'package:grove/screens/workspace_controller.dart';
import 'package:grove/theme/app_theme.dart';
import 'package:grove/widgets/work_entry_editor.dart';
import 'package:grove/widgets/work_entry_tile.dart';
import 'package:grove/widgets/ui/grove_nav_bar.dart';

final _date = DateTime(2026, 11, 15);
final _relativeDateNow = DateTime(2026, 11, 16);
final _entries = [
  WorkEntry(
    id: 'one',
    title: 'Shipped the build',
    project: 'Grove',
    duration: const Duration(minutes: 90),
    date: _date,
    category: 'Build',
    note: 'Simplified the checkout flow.',
  ),
  WorkEntry(
    id: 'two',
    title: 'Sprint planning',
    project: 'Client work',
    duration: const Duration(minutes: 45),
    date: _date,
    category: 'Planning',
  ),
];

SettingsScreen _settings({bool dark = false}) => SettingsScreen(
  displayVersion: '0.4.9',
  projectCount: 2,
  weekStartsMonday: true,
  remindersEnabled: true,
  reminderHour: 20,
  reminderMinute: 30,
  themeMode: dark ? 'dark' : 'light',
  onWeekStartChanged: (_) {},
  onRemindersChanged: (_) {},
  onReminderTimeChanged: (_, _) {},
  onThemeModeChanged: (_) {},
  onOpenProjects: () {},
  onOpenDataBackup: () {},
);

class _RunningWorkspace extends WorkspaceController {
  _RunningWorkspace() : super(repository: InMemoryGroveRepository());
  @override
  bool get isTimerRunning => true;
  @override
  bool get hasTimerActive => true;
  @override
  Duration get timerElapsed => const Duration(minutes: 12, seconds: 48);
  @override
  String get timerTitle => 'Polishing checkout';
  @override
  String get timerProject => 'Grove';
  @override
  List<String> get projects => const ['Grove', 'Client work'];
  @override
  List<WorkEntry> get entries => _entries;
}

HomeScreen _tabletHome(
  WorkspaceController workspace, {
  List<WorkEntry> entries = const [],
}) => HomeScreen(
  workspace: workspace,
  entries: entries,
  projects: const ['Grove', 'Client work'],
  weekStartsMonday: true,
  weeklyGoalHours: 40,
  now: _date,
  onAddEntry: (_) {},
  onEditEntry: (_) {},
  onDeleteEntry: (_) {},
);

void main() {
  for (final name in [
    'tablet_running',
    'tablet_running_dark',
    'tablet_empty',
  ]) {
    testWidgets('$name golden', (tester) async {
      tester.view.physicalSize = const Size(800, 820);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final running = name.contains('running');
      final workspace = running
          ? _RunningWorkspace()
          : WorkspaceController(repository: InMemoryGroveRepository());
      addTearDown(workspace.dispose);
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(
            brightness: name.endsWith('_dark')
                ? Brightness.dark
                : Brightness.light,
          ),
          home: Scaffold(
            body: _tabletHome(
              workspace,
              entries: running ? _entries : const [],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(HomeScreen),
        matchesGoldenFile('goldens/$name.png'),
      );
    });
  }

  testWidgets('the tablet timer card fits narrow columns at 200% text', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final workspace = _RunningWorkspace();
    addTearDown(workspace.dispose);
    for (final size in const [Size(600, 960), Size(860, 700)]) {
      tester.view.physicalSize = size;
      for (final entries in [_entries, const <WorkEntry>[]]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: buildAppTheme(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: Scaffold(body: _tabletHome(workspace, entries: entries)),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '$size');
      }
    }
  });

  setUpAll(() async {
    await (FontLoader(
      'Inter',
    )..addFont(rootBundle.load('assets/fonts/Inter-Variable.ttf'))).load();
    await (FontLoader('Red Hat Display')
          ..addFont(rootBundle.load('assets/fonts/RedHatDisplay-Variable.ttf')))
        .load();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });
  for (final name in [
    'home_mobile',
    'home_mobile_dark',
    'home_empty',
    'home_empty_dark',
    'home_scaled',
    'home_compact',
    'home_running',
    'home_running_dark',
    'timeline_mobile',
    'timeline_mobile_dark',
    'timeline_scaled',
    'log_mobile',
    'log_mobile_dark',
    'log_scaled',
    'editor_mobile',
    'editor_mobile_dark',
    'editor_scaled',
    'detail_mobile',
    'detail_mobile_dark',
    'settings_mobile',
    'settings_mobile_dark',
    'settings_scaled',
    'focus_mobile',
    'focus_running',
    'focus_mobile_dark',
    'focus_running_dark',
    'focus_large_text',
    'focus_running_large_text',
    'insights_mobile',
    'insights_mobile_dark',
    'insights_scaled',
  ]) {
    final largeText = name.endsWith('_large_text');
    testWidgets('$name ${largeText ? 'layout' : 'golden'}', (tester) async {
      final scaled = name.endsWith('_scaled');
      tester.view.physicalSize = Size(
        scaled || largeText ? 320 : 360,
        name == 'home_compact' || largeText ? 640 : 720,
      );
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      if (largeText) {
        tester.view.padding = const FakeViewPadding(top: 28, bottom: 24);
      }
      final workspace = name.contains('_running')
          ? _RunningWorkspace()
          : WorkspaceController(repository: InMemoryGroveRepository());
      addTearDown(workspace.dispose);
      final dark = name.endsWith('_dark');
      final home = HomeScreen(
        workspace: workspace,
        entries: name.contains('empty') ? const [] : _entries,
        projects: const ['Grove', 'Client work'],
        weekStartsMonday: true,
        weeklyGoalHours: 40,
        now: _date,
        onAddEntry: (_) {},
        onEditEntry: (_) {},
        onDeleteEntry: (_) {},
      );
      Widget screen = home;
      var index = 0;
      if (name.startsWith('timeline')) {
        index = 1;
        screen = TimelineScreen(
          entries: [
            ..._entries,
            for (final (id, title, category, daysAgo, minutes) in [
              ('three', 'Checkout review call', 'Meetings', 1, 120),
              ('four', 'Checkout fixes', 'Build', 1, 150),
              ('five', 'Invoices', 'Other', 1, 30),
              ('six', 'Timeline search', 'Build', 2, 255),
              ('seven', 'Flutter course', 'Learning', 2, 75),
            ])
              _entries.last.copyWith(
                id: id,
                title: title,
                category: category,
                date: DateTime(_date.year, _date.month, _date.day - daysAgo),
                duration: Duration(minutes: minutes),
              ),
          ],
          projects: const ['Grove', 'Client work'],
          dayLabelNow: _relativeDateNow,
          onEditEntry: (_) {},
          onDeleteEntry: (_) {},
        );
      } else if (name.startsWith('insights')) {
        index = 2;
        screen = InsightsScreen(
          entries: [
            ..._entries,
            _entries.first.copyWith(
              id: 'this-friday',
              date: DateTime(2026, 11, 13),
              duration: const Duration(hours: 7),
            ),
            _entries.first.copyWith(
              id: 'last-friday',
              date: DateTime(2026, 11, 6),
              duration: const Duration(hours: 8, minutes: 20),
            ),
          ],
          weekStartsMonday: true,
          weeklyGoalHours: 40,
          now: _date,
        );
      } else if (name.startsWith('settings')) {
        index = 3;
        screen = _settings(dark: dark);
      } else if (name.startsWith('log')) {
        final day = calendarDate(_relativeDateNow);
        screen = WorkEntryEditor(
          projects: const ['Grove', 'Client work'],
          suggestedProject: _entries.first.project,
          suggestedCategory: _entries.first.category,
          initialDate: day,
          now: day,
        );
      } else if (name.startsWith('editor')) {
        screen = WorkEntryEditor(
          projects: const ['Grove', 'Client work'],
          entry: _entries.first,
        );
      } else if (name.startsWith('focus')) {
        screen = FocusSessionPage(
          workspace: workspace,
          onLog: () {},
          now: _date,
        );
      } else if (name.startsWith('detail')) {
        screen = Builder(
          builder: (context) => TextButton(
            onPressed: () => showEntryDetailSheet(
              context,
              entry: _entries.first,
              dayLabelNow: _relativeDateNow,
              onEdit: () {},
              onDuplicate: () {},
              onDelete: () {},
            ),
            child: const Text('Open detail'),
          ),
        );
      }
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(
            brightness: dark ? Brightness.dark : Brightness.light,
          ),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              disableAnimations: true,
              textScaler: TextScaler.linear(largeText ? 2 : (scaled ? 1.3 : 1)),
            ),
            child: child!,
          ),
          home: Scaffold(
            body: screen,
            bottomNavigationBar:
                name.contains('editor') ||
                    name.startsWith('log_') ||
                    name.contains('detail') ||
                    name.contains('focus')
                ? null
                : GroveNavBar(
                    selectedIndex: index,
                    onSelect: (_) {},
                    onLog: () {},
                    onLogLongPress: () {},
                  ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      if (name.startsWith('detail')) {
        await tester.tap(find.text('Open detail'));
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
      if (!largeText) {
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/$name.png'),
        );
      }
      await tester.pumpWidget(const SizedBox());
    });
  }
}
