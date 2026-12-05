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
  entries: _entries,
  projects: const ['Grove', 'Client work'],
  weekStartsMonday: true,
  remindersEnabled: true,
  reminderHour: 20,
  reminderMinute: 30,
  themeMode: dark ? 'dark' : 'light',
  onWeekStartChanged: (_) {},
  onRemindersChanged: (_) {},
  onReminderTimeChanged: (_, _) {},
  onThemeModeChanged: (_) {},
  onBackupWorkspace: () {},
  onShareBackup: () {},
  onRestoreBackup: () {},
  onOpenLocalBackups: () {},
  onOpenGoogleDriveBackups: () {},
  onClearWorkspace: () {},
  onAddProject: (_) {},
  onRenameProject: (_, _) {},
  onDeleteProject: (_) {},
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
}

void main() {
  setUpAll(() async {
    await (FontLoader(
      'Inter',
    )..addFont(rootBundle.load('assets/fonts/Inter-Variable.ttf'))).load();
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
    'timeline_mobile',
    'timeline_mobile_dark',
    'timeline_scaled',
    'editor_mobile',
    'editor_scaled',
    'detail_mobile',
    'settings_mobile',
    'settings_mobile_dark',
    'settings_scaled',
    'focus_mobile',
    'focus_running',
    'insights_mobile',
    'insights_mobile_dark',
    'insights_scaled',
  ]) {
    testWidgets('$name golden', (tester) async {
      final scaled = name.endsWith('_scaled');
      tester.view.physicalSize = Size(
        scaled ? 320 : 360,
        name == 'home_compact' ? 640 : 720,
      );
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final workspace = name.endsWith('_running')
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
        onOpenTimeline: () {},
        onDeleteEntry: (_) {},
      );
      Widget screen = home;
      var index = 0;
      if (name.startsWith('timeline')) {
        index = 1;
        screen = TimelineScreen(
          entries: _entries,
          projects: const ['Grove', 'Client work'],
          dayLabelNow: _relativeDateNow,
          onEditEntry: (_) {},
          onDeleteEntry: (_) {},
        );
      } else if (name.startsWith('insights')) {
        index = 2;
        screen = InsightsScreen(
          entries: _entries,
          weekStartsMonday: true,
          weeklyGoalHours: 40,
          now: _date,
        );
      } else if (name.startsWith('settings')) {
        index = 3;
        screen = _settings(dark: dark);
      } else if (name.startsWith('editor')) {
        screen = WorkEntryEditor(
          projects: const ['Grove', 'Client work'],
          entry: _entries.first,
        );
      } else if (name.startsWith('focus')) {
        screen = FocusSessionPage(workspace: workspace, onLog: () {});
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
              textScaler: TextScaler.linear(scaled ? 1.3 : 1),
            ),
            child: child!,
          ),
          home: Scaffold(
            extendBody: true,
            body: screen,
            bottomNavigationBar:
                name.contains('editor') ||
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
      if (name == 'detail_mobile') {
        await tester.tap(find.text('Open detail'));
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/$name.png'),
      );
      await tester.pumpWidget(const SizedBox());
    });
  }
}
