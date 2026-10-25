import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:work_tracker/data/work_tracker_repository.dart';
import 'package:work_tracker/models/work_entry.dart';
import 'package:work_tracker/screens/home_screen.dart';
import 'package:work_tracker/screens/insights_screen.dart';
import 'package:work_tracker/screens/settings_screen.dart';
import 'package:work_tracker/screens/workspace_controller.dart';
import 'package:work_tracker/theme/app_theme.dart';

Future<void> _loadTestFonts() async {
  final flutterRoot = Platform.environment['FLUTTER_ROOT'];
  if (flutterRoot == null) return;
  final fontsDir = Directory('$flutterRoot/bin/cache/artifacts/material_fonts');
  if (!fontsDir.existsSync()) return;

  Future<void> load(String name, String family) async {
    final file = File('${fontsDir.path}/$name');
    if (!file.existsSync()) return;
    final loader = FontLoader(family)
      ..addFont(
        Future.value(ByteData.view(file.readAsBytesSync().buffer)),
      );
    await loader.load();
  }

  await load('Roboto-Regular.ttf', 'Roboto');
  await load('Roboto-Medium.ttf', 'Roboto');
  await load('Roboto-Bold.ttf', 'Roboto');
  final iconsFile = File('${fontsDir.path}/MaterialIcons-Regular.otf');
  if (iconsFile.existsSync()) {
    final loader = FontLoader('MaterialIcons')
      ..addFont(
        Future.value(ByteData.view(iconsFile.readAsBytesSync().buffer)),
      );
    await loader.load();
  }
}

final _testReferenceDate = DateTime(2026, 8, 14, 10, 0);

List<WorkEntry> _goldenEntries() {
  final now = _testReferenceDate;
  DateTime at(int daysAgo, int hour, int minute) =>
      DateTime(now.year, now.month, now.day - daysAgo, hour, minute);
  return [
    WorkEntry(
      id: 'golden-1',
      title: 'Polished onboarding flow',
      project: 'Grove',
      duration: const Duration(hours: 2, minutes: 15),
      date: at(0, 10, 30),
      category: 'Build',
      note: 'Simplified the first-run experience.',
    ),
    WorkEntry(
      id: 'golden-2',
      title: 'Sprint planning',
      project: 'Product team',
      duration: const Duration(hours: 1),
      date: at(0, 9, 0),
      category: 'Planning',
    ),
    WorkEntry(
      id: 'golden-3',
      title: 'Design critique',
      project: 'Product team',
      duration: const Duration(minutes: 45),
      date: at(2, 11, 15),
      category: 'Meetings',
    ),
  ];
}

Widget _wrap(Widget child, {Brightness brightness = Brightness.light}) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: buildAppTheme(),
    darkTheme: buildAppTheme(brightness: Brightness.dark),
    themeMode: brightness == Brightness.dark
        ? ThemeMode.dark
        : ThemeMode.light,
    home: Scaffold(body: child),
  );
}

void main() {
  setUpAll(_loadTestFonts);

  testWidgets('home screen golden', (tester) async {
    tester.view.physicalSize = const Size(800, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final entries = _goldenEntries();
    await tester.pumpWidget(
      _wrap(
        HomeScreen(
          workspace: WorkspaceController(
            repository: InMemoryWorkTrackerRepository(),
          ),
          entries: entries,
          projects: const ['Grove', 'Product team'],
          weekStartsMonday: true,
          now: _testReferenceDate,
          onAddEntry: (_) {},
          onEditEntry: (_) {},
          onOpenTimeline: () {},
          onDeleteEntry: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(HomeScreen),
      matchesGoldenFile('goldens/home_screen.png'),
    );
  });

  testWidgets('insights screen golden', (tester) async {
    tester.view.physicalSize = const Size(800, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _wrap(
        InsightsScreen(
          entries: _goldenEntries(),
          weekStartsMonday: true,
          now: _testReferenceDate,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(InsightsScreen),
      matchesGoldenFile('goldens/insights_screen.png'),
    );
  });

  testWidgets('home screen dark golden', (tester) async {
    tester.view.physicalSize = const Size(800, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final entries = _goldenEntries();
    await tester.pumpWidget(
      _wrap(
        HomeScreen(
          workspace: WorkspaceController(
            repository: InMemoryWorkTrackerRepository(),
          ),
          entries: entries,
          projects: const ['Grove', 'Product team'],
          weekStartsMonday: true,
          now: _testReferenceDate,
          onAddEntry: (_) {},
          onEditEntry: (_) {},
          onOpenTimeline: () {},
          onDeleteEntry: (_) {},
        ),
        brightness: Brightness.dark,
      ),
    );
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(HomeScreen),
      matchesGoldenFile('goldens/home_screen_dark.png'),
    );
  });

  testWidgets('settings screen dark golden', (tester) async {
    tester.view.physicalSize = const Size(800, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _wrap(
        SettingsScreen(
          entries: _goldenEntries(),
          projects: const ['Grove', 'Product team'],
          weekStartsMonday: true,
          remindersEnabled: true,
          reminderHour: 18,
          reminderMinute: 30,
          themeMode: 'dark',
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
        ),
        brightness: Brightness.dark,
      ),
    );
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(SettingsScreen),
      matchesGoldenFile('goldens/settings_screen_dark.png'),
    );
  });
}
