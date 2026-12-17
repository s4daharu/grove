import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grove/data/grove_repository.dart';
import 'package:grove/models/work_entry.dart';
import 'package:grove/screens/workspace_controller.dart';
import 'package:grove/theme/app_theme.dart';
import 'package:grove/widgets/ui/category_pill.dart';
import 'package:grove/widgets/ui/segmented_pill.dart';
import 'package:grove/widgets/work_entry_editor.dart';
import 'package:grove/widgets/work_entry_tile.dart';

Widget _app(Widget child, {bool dark = false, double scale = 2}) => MaterialApp(
  theme: buildAppTheme(brightness: dark ? Brightness.dark : Brightness.light),
  builder: (context, app) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(disableAnimations: true, textScaler: TextScaler.linear(scale)),
    child: app!,
  ),
  home: Scaffold(body: SafeArea(child: child)),
);

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(320, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

class _FocusReviewWorkspace extends WorkspaceController {
  _FocusReviewWorkspace() : super(repository: InMemoryGroveRepository());

  WorkEntry? reviewed;
  @override
  Duration get timerElapsed => const Duration(minutes: 12, seconds: 48);

  @override
  List<String> get projects => const ['Grove', 'Client work'];

  @override
  Future<void> logTimer(
    Future<WorkEntry?> Function(WorkEntry entry) review,
  ) async {
    reviewed = await review(
      WorkEntry(
        id: 'focus-draft',
        title: 'Polishing checkout',
        project: 'Grove',
        duration: const Duration(minutes: 13),
        date: calendarDate(DateTime.now()),
        category: 'Build',
      ),
    );
  }
}

void main() {
  setUpAll(() async {
    await (FontLoader(
      'Inter',
    )..addFont(rootBundle.load('assets/fonts/Inter-Variable.ttf'))).load();
  });

  for (final dark in [false, true]) {
    testWidgets(
      'Focus review explains the captured timer on a narrow phone ($dark)',
      (tester) async {
        _phone(tester);
        final workspace = _FocusReviewWorkspace();
        addTearDown(workspace.dispose);
        await tester.pumpWidget(
          _app(
            Builder(
              builder: (context) => TextButton(
                onPressed: () => showLiveTimerLogReview(context, workspace),
                child: const Text('Review timer'),
              ),
            ),
            dark: dark,
          ),
        );
        await tester.tap(find.text('Review timer'));
        await tester.pumpAndSettle();

        final editor = find.byType(WorkEntryEditor);
        expect(editor, findsOneWidget);
        expect(
          find.text('From Focus · 0:12:48 rounded to 13 min').hitTestable(),
          findsOneWidget,
        );
        expect(find.text('Title'), findsOneWidget);
        expect(tester.testTextInput.isVisible, isFalse);
        expect(
          find.widgetWithText(FilledButton, 'Save entry').hitTestable(),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);

        await tester.tap(find.widgetWithText(FilledButton, 'Save entry'));
        await tester.pumpAndSettle();
        expect(workspace.reviewed?.title, 'Polishing checkout');
        expect(workspace.reviewed?.duration, const Duration(minutes: 13));
        expect(workspace.reviewed?.project, 'Grove');
        expect(workspace.reviewed?.category, 'Build');
        expect(workspace.reviewed?.date, calendarDate(DateTime.now()));
      },
    );
  }

  testWidgets(
    'large-text entry title and overflow actions have independent room',
    (tester) async {
      _phone(tester);
      var duplicated = false;
      const title = 'Fix the checkout retry';
      await tester.pumpWidget(
        _app(
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: WorkEntryTile(
              entry: WorkEntry(
                id: 'sample-entry',
                title: title,
                project: 'Client work',
                duration: const Duration(hours: 23, minutes: 45),
                date: DateTime(2026, 11, 15),
                category: 'Build',
              ),
              showDate: false,
              onDuplicate: () => duplicated = true,
            ),
          ),
        ),
      );

      final titleFinder = find.text(title);
      final duration = find.text('23h 45m');
      expect(
        tester.renderObject<RenderParagraph>(titleFinder).didExceedMaxLines,
        isFalse,
      );
      expect(
        tester.getTopLeft(duration).dy,
        greaterThan(tester.getTopLeft(titleFinder).dy),
      );
      expect(tester.takeException(), isNull);

      final menu = find.byTooltip('Entry actions');
      expect(tester.getSize(menu).height, greaterThanOrEqualTo(48));
      await tester.tap(menu);
      await tester.pumpAndSettle();
      final duplicate = find.text('Log again today');
      expect(duplicate.hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(duplicate);
      await tester.pumpAndSettle();
      expect(duplicated, isTrue);
    },
  );

  testWidgets(
    'segments use selected ink with a check and retain each large label',
    (tester) async {
      _phone(tester);
      var selected = 0;
      await tester.pumpWidget(
        _app(
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: StatefulBuilder(
              builder: (context, update) => SegmentedPill(
                options: const {0: 'System', 1: 'Light', 2: 'Dark'},
                value: selected,
                onChanged: (int value) => update(() => selected = value),
              ),
            ),
          ),
        ),
      );
      for (final label in ['System', 'Light', 'Dark']) {
        final item = find.text(label);
        expect(item.hitTestable(), findsOneWidget);
        expect(
          tester.renderObject<RenderParagraph>(item).didExceedMaxLines,
          isFalse,
        );
      }
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();
      expect(selected, 2);
      expect(
        find.descendant(
          of: find.widgetWithText(TextButton, 'Dark'),
          matching: find.byIcon(Icons.check_rounded),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'category selection has an outlined check without relying on hue',
    (tester) async {
      _phone(tester);
      await tester.pumpWidget(
        _app(CategoryPill(category: 'Planning', selected: true, onTap: () {})),
      );
      final finder = find.byType(ChoiceChip);
      final chip = tester.widget<ChoiceChip>(finder);
      final colors = Theme.of(tester.element(finder)).grove;
      expect(chip.showCheckmark, isTrue);
      expect(chip.side?.color, colors.brand);
      expect(chip.selectedColor, colors.brandSoft);
      expect(tester.takeException(), isNull);
    },
  );
}
