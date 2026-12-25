import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grove/data/grove_repository.dart';
import 'package:grove/models/work_entry.dart';
import 'package:grove/screens/focus_session_page.dart';
import 'package:grove/screens/workspace_controller.dart';
import 'package:grove/theme/app_theme.dart';
import 'package:grove/widgets/ui/ring_progress.dart';
import 'package:grove/widgets/work_entry_editor.dart';

class _Workspace extends WorkspaceController {
  _Workspace() : super(repository: InMemoryGroveRepository());

  Duration _elapsed = const Duration(hours: 1, minutes: 11, seconds: 11);
  @override
  Duration get timerElapsed => _elapsed;
  @override
  String get timerProject => 'Studio';
  @override
  String get timerCategory => 'Planning';
  @override
  String get timerTitle => 'Write release notes';
  @override
  bool get isTimerRunning => true;

  void tick(Duration value) {
    _elapsed = value;
    notifyListeners();
  }
}

Future<void> _phone(
  WidgetTester tester,
  Brightness brightness,
  Widget page, {
  Size size = const Size(390, 828),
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
      home: page,
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    await (FontLoader('Red Hat Display')
          ..addFont(rootBundle.load('assets/fonts/RedHatDisplay-Variable.ttf')))
        .load();
    await (FontLoader(
      'Inter',
    )..addFont(rootBundle.load('assets/fonts/Inter-Variable.ttf'))).load();
  });

  testWidgets('Long sessions stay accessible on a 320dp screen at 200% text', (
    tester,
  ) async {
    final workspace = _Workspace();
    addTearDown(workspace.dispose);
    workspace.tick(const Duration(hours: 122, minutes: 31, seconds: 47));
    await _phone(
      tester,
      Brightness.dark,
      FocusSessionPage(workspace: workspace, onLog: () {}),
      size: const Size(320, 520),
      scale: 2,
    );
    expect(find.text('122:31:47'), findsOneWidget);
    for (final label in ['Pause', 'Review & log', 'Studio · Planning']) {
      final control = find.text(label);
      await tester.ensureVisible(control);
      await tester.pumpAndSettle();
      expect(control.hitTestable(), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Compact editor keeps custom project entry reachable and validates it',
    (tester) async {
      WorkEntry? saved;
      await _phone(
        tester,
        Brightness.light,
        Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async => saved = await showWorkEntryEditorSheet(
                context: context,
                builder: (_) => const WorkEntryEditor(projects: ['Grove']),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
        size: const Size(360, 760),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextFormField).first,
        'Update journal',
      );
      await tester.tap(find.text('Grove'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(CheckedPopupMenuItem<String>, 'Create project…'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save entry'));
      await tester.pumpAndSettle();
      expect(saved, isNull);
      expect(find.text('Required'), findsOneWidget);
      final field = find.widgetWithText(TextFormField, 'Project name');
      await tester.enterText(field, 'Field guide');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save entry'));
      await tester.pumpAndSettle();
      expect(saved?.project, 'Field guide');
      expect(saved?.duration, const Duration(hours: 1));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Project validation and selection survive both editor layout changes',
    (tester) async {
      WorkEntry? saved;
      await _phone(
        tester,
        Brightness.light,
        Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async => saved = await showWorkEntryEditorSheet(
                context: context,
                builder: (_) =>
                    const WorkEntryEditor(projects: ['Grove', 'New project']),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
        size: const Size(320, 1080),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, 'Write notes');
      final newButton = find.widgetWithText(ActionChip, 'New');
      await tester.ensureVisible(newButton);
      await tester.pumpAndSettle();
      await tester.tap(newButton);
      await tester.pumpAndSettle();
      final field = find.widgetWithText(TextFormField, 'Project name');
      await tester.enterText(field, '');
      await tester.pumpAndSettle();
      tester.view.physicalSize = const Size(390, 1080);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save entry'));
      await tester.pumpAndSettle();
      expect(saved, isNull);
      expect(find.text('Required'), findsOneWidget);
      await tester.enterText(field, 'Unfinished');
      tester.view.physicalSize = const Size(320, 1080);
      await tester.pumpAndSettle();
      final existing = find.widgetWithText(ChoiceChip, 'Grove');
      await tester.ensureVisible(existing);
      await tester.pumpAndSettle();
      await tester.tap(existing);
      await tester.pumpAndSettle();
      tester.view.physicalSize = const Size(390, 1080);
      await tester.pumpAndSettle();
      expect(field, findsNothing);
      await tester.tap(find.text('Grove'));
      await tester.pumpAndSettle();
      expect(find.text('Create project…'), findsOneWidget);
      await tester.tap(
        find.widgetWithText(CheckedPopupMenuItem<String>, 'New project'),
      );
      await tester.pumpAndSettle();
      expect(field, findsNothing);
      await tester.tap(find.text('Save entry'));
      await tester.pumpAndSettle();
      expect(saved?.project, 'New project');
      expect(tester.takeException(), isNull);
    },
  );

  for (final scheme in Brightness.values) {
    testWidgets('Focus uses a quiet, stable elapsed clock in $scheme', (
      tester,
    ) async {
      final workspace = _Workspace();
      addTearDown(workspace.dispose);
      await _phone(
        tester,
        scheme,
        FocusSessionPage(workspace: workspace, onLog: () {}),
      );
      expect(find.byType(RingProgress), findsNothing);
      expect(find.text('Session details'), findsOneWidget);
      expect(find.text('Elapsed time'), findsOneWidget);
      expect(
        tester.widget<Text>(find.text('Focus session')).style?.fontFamily,
        'Red Hat Display',
      );
      expect(find.text('Studio · Planning'), findsOneWidget);
      expect(find.text('Review & log').hitTestable(), findsOneWidget);
      final clock = find.text('1:11:11');
      final width = tester.getSize(clock).width;
      workspace.tick(const Duration(hours: 8, minutes: 48, seconds: 48));
      await tester.pump();
      expect(tester.getSize(find.text('8:48:48')).width, closeTo(width, 1));
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'Log form pairs choices, retains precise times and switches selections in $scheme',
      (tester) async {
        WorkEntry? result;
        final entry = WorkEntry(
          id: 'p',
          title: 'Notes',
          date: DateTime(2026, 12, 17),
          project: 'Studio',
          category: 'Planning',
          duration: const Duration(minutes: 45, seconds: 29),
        );
        await _phone(
          tester,
          scheme,
          Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async => result = await showWorkEntryEditorSheet(
                  context: context,
                  builder: (_) => WorkEntryEditor(
                    projects: const ['Studio', 'Client'],
                    entry: entry,
                  ),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        expect(
          tester.widget<Text>(find.text('Edit work')).style?.fontFamily,
          'Red Hat Display',
        );
        expect(
          tester.getTopLeft(find.text('Project')).dy,
          tester.getTopLeft(find.text('Category')).dy,
        );
        expect(
          tester.getTopLeft(find.text('Custom')).dy,
          closeTo(tester.getTopLeft(find.text('15m')).dy, 3),
        );
        await tester.tap(find.text('Studio'));
        await tester.pumpAndSettle();
        await tester.tap(
          find.widgetWithText(CheckedPopupMenuItem<String>, 'Client'),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Planning'));
        await tester.pumpAndSettle();
        await tester.tap(
          find.widgetWithText(CheckedPopupMenuItem<String>, 'Meetings'),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Save changes'));
        await tester.pumpAndSettle();
        expect(
          result?.toJson(),
          entry.copyWith(project: 'Client', category: 'Meetings').toJson(),
        );
        expect(tester.takeException(), isNull);
      },
    );
  }
}
