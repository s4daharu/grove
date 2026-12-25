import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grove/models/work_entry.dart';
import 'package:grove/theme/app_theme.dart';
import 'package:grove/widgets/work_entry_editor.dart';

Future<void> _open(
  WidgetTester tester, {
  required Size size,
  required List<WorkEntry?> results,
  bool dark = false,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(
        brightness: dark ? Brightness.dark : Brightness.light,
      ),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations: true,
          textScaler: const TextScaler.linear(2),
        ),
        child: child!,
      ),
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: TextButton(
              onPressed: () async {
                final entry = await showWorkEntryEditorSheet(
                  context: context,
                  builder: (_) => const WorkEntryEditor(projects: ['Grove']),
                );
                results.add(entry);
              },
              child: const Text('Open editor'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open editor'));
  await tester.pumpAndSettle();
}

Finder _verticalScroll(Finder ancestor) => find
    .descendant(
      of: ancestor,
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down,
      ),
    )
    .first;

void main() {
  // The save label is a sentence, so its wrapping depends on the real font.
  setUpAll(() async {
    await (FontLoader(
      'Inter',
    )..addFont(rootBundle.load('assets/fonts/Inter-Variable.ttf'))).load();
  });

  final editor = find.byType(WorkEntryEditor);
  final title = find.byType(TextFormField).first;
  final save = find.byKey(const ValueKey('save-work'));

  for (final dark in [false, true]) {
    testWidgets('save stays reachable after a large keyboard opens ($dark)', (
      tester,
    ) async {
      final results = <WorkEntry?>[];
      await _open(
        tester,
        size: const Size(320, 400),
        results: results,
        dark: dark,
      );
      await tester.enterText(title, 'Preserved draft');
      final editable = find.descendant(
        of: title,
        matching: find.byType(EditableText),
      );
      final focus = tester.widget<EditableText>(editable).focusNode;
      expect(focus.hasFocus, isTrue);

      tester.view.viewInsets = const FakeViewPadding(bottom: 282);
      await tester.pumpAndSettle();
      expect(tester.widget<EditableText>(editable).focusNode, same(focus));
      expect(focus.hasFocus, isTrue);
      expect(
        tester.widget<EditableText>(editable).controller.text,
        'Preserved draft',
      );
      expect(tester.takeException(), isNull);

      await tester.scrollUntilVisible(
        save.hitTestable(),
        95,
        scrollable: _verticalScroll(editor),
      );
      final viewport = tester.state<ScrollableState>(_verticalScroll(editor));
      viewport.position.jumpTo(viewport.position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(tester.getBottomRight(save).dy, lessThanOrEqualTo(400 - 282));
      expect(tester.takeException(), isNull);
      await tester.tap(save);
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expect(results.single?.title, 'Preserved draft');
      expect(results.single?.duration, const Duration(hours: 1));
    });
  }

  testWidgets('invalid save reveals the first error above the sticky footer', (
    tester,
  ) async {
    final results = <WorkEntry?>[];
    await _open(tester, size: const Size(340, 620), results: results);
    final scrollable = tester.state<ScrollableState>(_verticalScroll(editor));
    scrollable.position.jumpTo(scrollable.position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(title.hitTestable(), findsNothing);
    expect(save.hitTestable(), findsOneWidget);

    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('Add a short description').hitTestable(), findsOneWidget);
    expect(results, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('discard review scrolls without losing an unsaved entry', (
    tester,
  ) async {
    final results = <WorkEntry?>[];
    await _open(tester, size: const Size(320, 380), results: results);
    await tester.enterText(title, 'Keep this draft');
    tester.view.viewInsets = const FakeViewPadding(bottom: 135);
    await tester.pumpAndSettle();

    Future<void> choose(Finder action) async {
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Discard changes?'), findsOneWidget);
      await tester.ensureVisible(action);
      await tester.pumpAndSettle();
      expect(action.hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(action);
      await tester.pumpAndSettle();
    }

    await choose(find.widgetWithText(TextButton, 'Keep editing'));
    expect(results, isEmpty);
    expect(
      tester.widget<TextFormField>(title).controller?.text,
      'Keep this draft',
    );
    await choose(find.widgetWithText(FilledButton, 'Discard changes'));
    expect(results, [null]);
    expect(editor, findsNothing);
    expect(tester.takeException(), isNull);
  });
}
