import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grove/models/work_entry.dart';
import 'package:grove/theme/app_theme.dart';
import 'package:grove/widgets/work_entry_editor.dart';
import 'package:grove/widgets/work_entry_tile.dart';

final _entry = WorkEntry(
  id: 'known',
  title: 'Prepare invoices',
  project: 'Client work',
  duration: const Duration(minutes: 37),
  date: DateTime(2025, 8, 2),
  category: 'Planning',
  note: 'Send a copy to Finance.',
);

Future<void> _open(
  WidgetTester tester, {
  required void Function(BuildContext) show,
  bool dark = false,
}) async {
  tester.view.physicalSize = const Size(320, 640);
  tester.view.devicePixelRatio = 1;
  tester.view.padding = const FakeViewPadding(top: 24, bottom: 36);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(
        brightness: dark ? Brightness.dark : Brightness.light,
      ),
      builder: (context, app) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations: true,
          textScaler: const TextScaler.linear(2),
        ),
        child: app!,
      ),
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => show(context),
            child: const Text('Open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
}

Future<void> _edit(
  WidgetTester tester,
  List<WorkEntry?> results, {
  bool dark = false,
  WorkEntry? entry,
}) => _open(
  tester,
  dark: dark,
  show: (context) async {
    results.add(
      await showWorkEntryEditorSheet(
        context: context,
        builder: (_) => WorkEntryEditor(
          entry: entry ?? _entry,
          projects: const ['Grove', 'Client work'],
        ),
      ),
    );
  },
);

Future<void> _tap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    await (FontLoader(
      'Inter',
    )..addFont(rootBundle.load('assets/fonts/Inter-Variable.ttf'))).load();
  });

  final hours = find.widgetWithText(TextFormField, 'Hours');
  final minutes = find.widgetWithText(TextFormField, 'Minutes');
  final save = find.widgetWithText(FilledButton, 'Save changes');
  final custom = find.byKey(const ValueKey('edit-exact-time'));
  final slider = find.byType(Slider);
  Finder choice(String label) => find.ancestor(
    of: find.text(label),
    matching: find.byWidgetPredicate(
      (w) => w is Semantics && w.properties.selected != null,
    ),
  );

  for (final dark in [false, true]) {
    testWidgets('exact keyboard entry and sticky Save at 320dp 200% ($dark)', (
      tester,
    ) async {
      final results = <WorkEntry?>[];
      await _edit(tester, results, dark: dark);
      expect(slider, findsOneWidget);
      expect(find.text('37m'), findsOneWidget);
      expect(hours, findsNothing);
      expect(minutes, findsNothing);
      expect(tester.getBottomRight(save).dy, lessThanOrEqualTo(640 - 36));
      expect(tester.getSize(custom).height, greaterThanOrEqualTo(48));
      final semantics = tester.getSemantics(custom).getSemanticsData();
      expect(semantics.label, contains('37m'));
      expect(semantics.tooltip, 'Enter exact time');
      await _tap(tester, custom);
      expect(slider, findsNothing);
      for (final field in [hours, minutes]) {
        expect(
          tester
              .widget<EditableText>(
                find.descendant(of: field, matching: find.byType(EditableText)),
              )
              .keyboardType,
          TextInputType.number,
        );
      }
      tester.view.viewInsets = const FakeViewPadding(bottom: 280);
      tester.view.padding = const FakeViewPadding(top: 24);
      await tester.pumpAndSettle();
      await tester.enterText(hours, '2');
      await tester.testTextInput.receiveAction(TextInputAction.next);
      await tester.pumpAndSettle();
      expect(minutes.hitTestable(), findsOneWidget);
      await tester.enterText(minutes, '07');
      await tester.pumpAndSettle();
      expect(tester.getBottomRight(save).dy, lessThanOrEqualTo(640 - 280));
      expect(save.hitTestable(), findsOneWidget);
      await tester.tap(save);
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expect(
        results.single!.toJson(),
        _entry
            .copyWith(duration: const Duration(hours: 2, minutes: 7))
            .toJson(),
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('presets wrap and the slider moves in quarter hours', (
    tester,
  ) async {
    final results = <WorkEntry?>[];
    await _edit(tester, results);
    for (final label in ['15m', '30m', '45m', '1h', '2h']) {
      final preset = choice(label);
      expect(tester.getTopLeft(preset).dx, greaterThanOrEqualTo(20));
      expect(tester.getBottomRight(preset).dx, lessThanOrEqualTo(300));
      expect(tester.getSize(preset).height, greaterThanOrEqualTo(48));
    }
    expect(
      tester.getTopLeft(choice('2h')).dy,
      greaterThan(tester.getTopLeft(choice('15m')).dy),
    );
    await _tap(tester, choice('45m'));
    expect(tester.widget<Slider>(slider).value, 45);
    await tester.ensureVisible(slider);
    await tester.pumpAndSettle();
    await tester.drag(slider, const Offset(400, 0));
    await tester.pumpAndSettle();
    expect(find.text('4h'), findsOneWidget);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(results.single?.duration, const Duration(hours: 4));
  });

  testWidgets('nothing in the form paints on the sheet behind Save', (
    tester,
  ) async {
    await _edit(tester, []);
    final form = find.byType(Form);
    // Ink paints on the nearest Material. Inside the form that must be one
    // the scroll view clips, or it shows through beside the save button.
    expect(find.descendant(of: form, matching: find.byType(Ink)), findsNothing);
    for (final tooltip in ['Choose project', 'Choose day']) {
      final material = find.ancestor(
        of: find.byTooltip(tooltip),
        matching: find.byType(Material),
      );
      expect(
        find.descendant(of: form, matching: material.first),
        findsOneWidget,
      );
    }
  });

  testWidgets('times off the slider stay exact until it moves', (tester) async {
    final results = <WorkEntry?>[];
    final long = _entry.copyWith(
      duration: const Duration(hours: 9, minutes: 7),
    );
    await _edit(tester, results, entry: long);
    expect(tester.widget<Slider>(slider).value, 240);
    expect(find.text('9h 7m'), findsOneWidget);
    await _tap(tester, choice('Learning'));
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(results.single?.duration, long.duration);
  });

  testWidgets('category choices wrap and save the selected value at 200%', (
    tester,
  ) async {
    final results = <WorkEntry?>[];
    await _edit(tester, results);
    expect(
      tester.getTopLeft(choice(workCategories.last)).dy,
      greaterThan(tester.getTopLeft(choice(workCategories.first)).dy),
    );
    bool? isSelected(String label) =>
        tester.widget<Semantics>(choice(label)).properties.selected;
    for (final label in workCategories) {
      await tester.ensureVisible(choice(label));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(choice(label)).dx, greaterThanOrEqualTo(20));
      expect(tester.getBottomRight(choice(label)).dx, lessThanOrEqualTo(300));
      expect(tester.getSize(choice(label)).height, greaterThanOrEqualTo(48));
      expect(choice(label).hitTestable(), findsOneWidget);
      expect(isSelected(label), label == _entry.category);
    }
    await _tap(tester, choice('Learning'));
    expect(isSelected('Learning'), isTrue);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(
      results.single!.toJson(),
      _entry.copyWith(category: 'Learning').toJson(),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('invalid custom values cannot hide, save or bypass discard', (
    tester,
  ) async {
    final results = <WorkEntry?>[];
    await _edit(tester, results);
    await _tap(tester, custom);
    await tester.enterText(minutes, '0');
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('Add some time').hitTestable(), findsWidgets);
    expect(results, isEmpty);
    await tester.enterText(minutes, '-3');
    await _tap(tester, find.text('Done'));
    expect(minutes, findsOneWidget);
    expect(slider, findsNothing);
    await tester.enterText(minutes, '72');
    await _tap(tester, find.text('Done'));
    expect(find.text('1h 12m'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Keep editing'));
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(results.single?.duration, const Duration(minutes: 72));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'editing a title preserves stored seconds including sub-minute work',
    (tester) async {
      final results = <WorkEntry?>[];
      final entry = _entry.copyWith(duration: const Duration(seconds: 27));
      await _edit(tester, results, entry: entry);
      await tester.enterText(find.byType(TextFormField).first, 'Reviewed');
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(
        results.single!.toJson(),
        entry.copyWith(title: 'Reviewed').toJson(),
      );
    },
  );

  testWidgets(
    'new log moves typing focus from title to exact time and back to the slider',
    (tester) async {
      final results = <WorkEntry?>[];
      await _open(
        tester,
        show: (context) async => results.add(
          await showWorkEntryEditorSheet(
            context: context,
            builder: (_) => WorkEntryEditor(
              initialDate: _entry.date,
              suggestedProject: _entry.project,
              suggestedCategory: _entry.category,
              projects: const ['Grove', 'Client work'],
            ),
          ),
        ),
      );
      final title = find.byType(TextFormField).first;
      expect(tester.testTextInput.isVisible, isTrue);
      await tester.enterText(title, _entry.title);
      tester.view.viewInsets = const FakeViewPadding(bottom: 280);
      tester.view.padding = const FakeViewPadding(top: 24);
      await tester.pumpAndSettle();
      await _tap(tester, custom);
      final input = tester.widget<EditableText>(
        find.descendant(of: hours, matching: find.byType(EditableText)),
      );
      expect(input.focusNode.hasFocus, isTrue);
      expect(hours.hitTestable(), findsOneWidget);
      await tester.enterText(hours, '1');
      await tester.enterText(minutes, '05');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expect(find.text('1h 5m'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('save-work')));
      await tester.pumpAndSettle();
      final entry = results.single!;
      expect(entry.title, _entry.title);
      expect(entry.category, _entry.category);
      expect(entry.project, _entry.project);
      expect(entry.date, _entry.date);
      expect(entry.duration, const Duration(minutes: 65));
    },
  );

  testWidgets('overflow or blank exact fields cannot change a precise entry', (
    tester,
  ) async {
    final results = <WorkEntry?>[];
    final entry = _entry.copyWith(
      duration: const Duration(minutes: 8, seconds: 31),
    );
    await _edit(tester, results, entry: entry);
    await _tap(tester, custom);
    final seconds = find.widgetWithText(TextFormField, 'Seconds');
    expect(tester.widget<TextFormField>(seconds).controller!.text, '31');
    for (final invalid in ['2562047789', '', '1.5']) {
      await tester.enterText(hours, invalid);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(results, isEmpty);
    }
    await tester.enterText(hours, '0');
    await _tap(tester, find.text('Done'));
    expect(find.text('8m 31s'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, 'Reviewed');
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(results.single!.duration, const Duration(minutes: 8, seconds: 31));
  });

  testWidgets(
    'detail shows date and full project once, full note, and actions',
    (tester) async {
      final entry = _entry.copyWith(
        project: 'Client work, with a long and specific project name',
        duration: const Duration(minutes: 7, seconds: 12),
        note: 'First line.\nMore detail.\n' * 10,
      );
      final actions = <String>[];
      await _open(
        tester,
        dark: true,
        show: (context) => showEntryDetailSheet(
          context,
          entry: entry,
          dayLabelNow: DateTime(2026, 8, 2),
          onEdit: () => actions.add('edit'),
          onDuplicate: () => actions.add('duplicate'),
          onDelete: () => actions.add('delete'),
        ),
      );
      expect(find.textContaining(entry.project), findsOneWidget);
      expect(find.textContaining('Aug 2'), findsOneWidget);
      expect(find.textContaining('2025'), findsOneWidget);
      expect(find.text('7m 12s'), findsOneWidget);
      for (final label in [entry.title, entry.project, entry.note.trim()]) {
        expect(
          tester
              .renderObject<RenderParagraph>(find.text(label))
              .didExceedMaxLines,
          isFalse,
        );
      }
      expect(find.text('Edit'), findsOneWidget);
      expect(find.text('Delete entry'), findsOneWidget);
      await _tap(tester, find.text('Log again'));
      expect(actions, ['duplicate']);
      expect(tester.takeException(), isNull);
    },
  );
}
