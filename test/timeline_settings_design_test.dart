import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grove/models/work_entry.dart';
import 'package:grove/screens/settings_screen.dart';
import 'package:grove/screens/timeline_screen.dart';
import 'package:grove/theme/app_theme.dart';
import 'package:grove/widgets/ui/grove_sheet.dart';

void _smallPhone(WidgetTester tester) {
  tester.view.physicalSize = const Size(320, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Widget _app(Widget child) => MaterialApp(
  theme: buildAppTheme(),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(disableAnimations: true, textScaler: const TextScaler.linear(2)),
    child: child!,
  ),
  home: Scaffold(body: child),
);

final _date = DateTime(2026, 11, 15);
final _longProject = List.filled(
  4,
  'A long translated workspace label',
).join(' ');
final _entries = [
  WorkEntry(
    id: 'build',
    title: 'Build review',
    project: _longProject,
    duration: const Duration(hours: 1),
    date: _date,
    category: 'Build',
  ),
  WorkEntry(
    id: 'meeting',
    title: 'Team review',
    project: 'Grove',
    duration: const Duration(hours: 1, minutes: 5),
    date: _date,
    category: 'Meetings',
    note: 'A useful note',
  ),
];

Widget _timeline() => TimelineScreen(
  entries: _entries,
  projects: [_longProject, 'Grove'],
  dayLabelNow: DateTime(2026, 11, 18),
  onEditEntry: (_) {},
  onDeleteEntry: (_) {},
);

void main() {
  testWidgets(
    'renaming or removing the selected project clears only that filter',
    (tester) async {
      _smallPhone(tester);
      const old = 'Old project';
      const renamed = 'Renamed project';
      final build = _entries.first.copyWith(project: old);
      final other = build.copyWith(
        id: 'other',
        project: 'Grove',
        title: 'Other review',
      );
      var entries = [build, _entries.last, other];
      var projects = [old, 'Grove'];
      final queries = <(String?, String?, String?)>[];
      Future<List<WorkEntry>> query({
        DateTime? from,
        DateTime? through,
        String? project,
        String? category,
        String? search,
      }) async {
        queries.add((project, category, search));
        return entries
            .where(
              (entry) =>
                  (project == null || entry.project == project) &&
                  (category == null || entry.category == category) &&
                  (search == null ||
                      entry.title.toLowerCase().contains(search.toLowerCase())),
            )
            .toList();
      }

      Widget screen() => _app(
        TimelineScreen(
          entries: entries,
          projects: projects,
          queryEntries: query,
          onEditEntry: (_) {},
          onDeleteEntry: (_) {},
        ),
      );

      String? clipboard;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (
        request,
      ) async {
        if (request.method == 'Clipboard.setData') {
          clipboard = (request.arguments as Map)['text'] as String;
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      await tester.pumpWidget(screen());
      await tester.pumpAndSettle();
      final state = tester.state<TimelineScreenState>(
        find.byType(TimelineScreen),
      );
      final search = find.byKey(const ValueKey('timeline-search'));
      Future<void> select(String project) async {
        state.applyFilter(category: 'Build', project: project);
        await tester.enterText(search, 'review');
        await tester.pump(const Duration(milliseconds: 350));
        await tester.pumpAndSettle();
        expect(queries.last, (project, 'Build', 'review'));
      }

      await select(old);
      projects = [renamed, 'Grove'];
      entries = [build.copyWith(project: renamed), _entries.last, other];
      await tester.pumpWidget(screen());
      await tester.pumpAndSettle();
      expect(queries.last, (null, 'Build', 'review'));
      expect(find.widgetWithText(InputChip, old), findsNothing);
      expect(find.text('2 entries'), findsOneWidget);

      await select(renamed);
      projects = ['Grove'];
      entries = [_entries.last, other];
      await tester.pumpWidget(screen());
      await tester.pumpAndSettle();
      expect(queries.last, (null, 'Build', 'review'));
      expect(find.widgetWithText(InputChip, renamed), findsNothing);
      expect(find.text('1 entry'), findsOneWidget);
      expect(tester.widget<TextField>(search).controller!.text, 'review');
      await tester.tap(find.byTooltip('Export CSV'));
      await tester.pumpAndSettle();
      final copy = find.text('Copy CSV to clipboard');
      await tester.ensureVisible(copy);
      await tester.pumpAndSettle();
      await tester.tap(copy);
      await tester.pumpAndSettle();
      expect(clipboard, contains('"Other review","Grove","Build"'));
      expect(clipboard, isNot(contains('Team review')));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Timeline keeps large-text totals separate and long project menus bounded',
    (tester) async {
      _smallPhone(tester);
      await tester.pumpWidget(_app(_timeline()));
      await tester.pumpAndSettle();
      expect(find.text('2 entries'), findsOneWidget);
      expect(find.text('2h 5m total'), findsOneWidget);
      final selector = find.byType(DropdownButton<String?>);
      expect(tester.getSize(selector).width, lessThan(250));
      tester
          .state<TimelineScreenState>(find.byType(TimelineScreen))
          .applyFilter(project: _longProject);
      await tester.pumpAndSettle();
      expect(find.text('1 entry'), findsOneWidget);
      expect(find.text('1h total'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Timeline Filters shows distinct long project names at 200%', (
    tester,
  ) async {
    _smallPhone(tester);
    const prefix = 'Research and development for the shared workspace ';
    const finch = '${prefix}Finch';
    const otter = '${prefix}Otter';
    final entries = [
      _entries.first.copyWith(project: finch, title: 'Finch review'),
      _entries.last.copyWith(project: otter, title: 'Otter review'),
    ];
    await tester.pumpWidget(
      _app(
        TimelineScreen(
          entries: entries,
          projects: const [finch, otter],
          onEditEntry: (_) {},
          onDeleteEntry: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    for (final (project, expectedTotal) in [
      (finch, '1h total'),
      (otter, '1h 5m total'),
    ]) {
      await tester.tap(find.byTooltip('Filters'));
      await tester.pumpAndSettle();
      final sheet = find.byType(GroveSheet);
      for (final name in [finch, otter]) {
        final label = find.descendant(of: sheet, matching: find.text(name));
        await Scrollable.ensureVisible(tester.element(label), alignment: 1);
        await tester.pumpAndSettle();
        final paragraph = tester.renderObject<RenderParagraph>(label);
        expect(paragraph.didExceedMaxLines, isFalse, reason: name);
        final suffix = paragraph.getBoxesForSelection(
          TextSelection(baseOffset: prefix.length, extentOffset: name.length),
        );
        expect(suffix, isNotEmpty, reason: 'Project suffix must be painted');
        final viewport = tester.getRect(
          find.descendant(
            of: sheet,
            matching: find.byType(SingleChildScrollView),
          ),
        );
        final paragraphRect = tester.getRect(label);
        for (final box in suffix) {
          final painted = box.toRect().shift(
            paragraph.localToGlobal(Offset.zero),
          );
          expect(painted.top, greaterThanOrEqualTo(viewport.top));
          expect(painted.bottom, lessThanOrEqualTo(viewport.bottom));
          expect(painted.left, greaterThanOrEqualTo(viewport.left));
          expect(painted.right, lessThanOrEqualTo(viewport.right));
          expect(painted.right, lessThanOrEqualTo(paragraphRect.right + 0.5));
          expect(painted.bottom, lessThanOrEqualTo(paragraphRect.bottom + 0.5));
        }
      }
      final label = find.descendant(of: sheet, matching: find.text(project));
      await Scrollable.ensureVisible(tester.element(label), alignment: 1);
      await tester.pumpAndSettle();
      expect(label.hitTestable(), findsOneWidget);
      await tester.tap(label);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Show 1 entry'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(InputChip, project), findsOneWidget);
      expect(find.text('1 entry'), findsOneWidget);
      expect(find.text(expectedTotal), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('filtered Timeline can copy the correct CSV at 200% text', (
    tester,
  ) async {
    _smallPhone(tester);
    String? clipboard;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (
      request,
    ) async {
      if (request.method == 'Clipboard.setData') {
        clipboard = (request.arguments as Map)['text'] as String;
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await tester.pumpWidget(_app(_timeline()));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('timeline-search')),
      'review',
    );
    await tester.pump(const Duration(milliseconds: 350));
    await tester.tap(find.byTooltip('Filters'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(GroveSheet),
        matching: find.widgetWithText(ChoiceChip, 'Meetings'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Show 1 entry'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('timeline-entry-build')), findsNothing);

    await tester.tap(find.byTooltip('Export CSV'));
    await tester.pumpAndSettle();
    expect(
      find.text('Exporting 1 entry based on current filters.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    final copy = find.text('Copy CSV to clipboard');
    await tester.ensureVisible(copy);
    await tester.pumpAndSettle();
    expect(copy.hitTestable(), findsOneWidget);
    await tester.tap(copy);
    await tester.pumpAndSettle();
    expect(
      clipboard,
      contains('"Team review","Grove","Meetings",65,"A useful note"'),
    );
    expect(clipboard, isNot(contains('Build review')));
  });

  testWidgets(
    'Settings shows current values and lets narrow users choose and save',
    (tester) async {
      _smallPhone(tester);
      var weekStartsMonday = true;
      var weeklyGoal = 37;
      var reminders = true;
      var theme = 'system';
      await tester.pumpWidget(
        _app(
          StatefulBuilder(
            builder: (context, update) => SettingsScreen(
              entries: _entries,
              projects: [_longProject, 'Grove'],
              weekStartsMonday: weekStartsMonday,
              remindersEnabled: reminders,
              reminderHour: 18,
              reminderMinute: 30,
              themeMode: theme,
              weeklyGoalHours: weeklyGoal,
              onWeekStartChanged: (value) =>
                  update(() => weekStartsMonday = value),
              onRemindersChanged: (value) => update(() => reminders = value),
              onReminderTimeChanged: (_, _) {},
              onThemeModeChanged: (value) => update(() => theme = value),
              onWeeklyGoalHoursChanged: (value) =>
                  update(() => weeklyGoal = value),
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
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();
      expect(theme, 'dark');
      Future<void> tapInSettings(String label) async {
        final finder = find.text(label);
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        expect(finder.hitTestable(), findsOneWidget);
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      expect(find.text('37h'), findsOneWidget);
      await tapInSettings('Week starts on');
      await tester.tap(find.text('Sunday'));
      await tester.pumpAndSettle();
      expect(weekStartsMonday, isFalse);
      expect(find.text('Sunday'), findsOneWidget);

      await tapInSettings('Weekly goal');
      expect(
        find.descendant(
          of: find.byType(GroveSheet),
          matching: find.text('37h'),
        ),
        findsOneWidget,
      );
      final endGoal = find.text('50h');
      await tester.ensureVisible(endGoal);
      await tester.pumpAndSettle();
      await tester.tap(endGoal);
      await tester.pumpAndSettle();
      expect(weeklyGoal, 50);
      expect(find.text('50h'), findsOneWidget);

      await tapInSettings('Daily reminder');
      expect(reminders, isFalse);
      expect(find.text('Reminder time'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
