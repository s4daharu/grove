import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grove/data/grove_repository.dart';
import 'package:grove/main.dart';
import 'package:grove/models/work_entry.dart';
import 'package:grove/screens/app_shell.dart';
import 'package:grove/services/google_drive_backup_service.dart';
import 'package:grove/widgets/ui/grove_sheet.dart';

const _project = 'Design review for the next release of Grove';

WorkEntry _entry(String id, int minutes) => WorkEntry(
  id: id,
  title: 'Review $id',
  project: _project,
  date: DateTime(2026, 10, 12),
  duration: Duration(minutes: minutes),
  category: 'Planning',
);

Future<void> _tap(WidgetTester tester, Finder target) async {
  expect(target, findsOneWidget);
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target.hitTestable());
  await tester.pumpAndSettle();
}

Future<InMemoryGroveRepository> _settings(
  WidgetTester tester, {
  bool dark = false,
}) async {
  tester.view.physicalSize = const Size(320, 640);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = 2;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final repository = InMemoryGroveRepository(
    snapshot: WorkspaceSnapshot(
      entries: [_entry('one', 45), _entry('two', 30)],
      projects: const [_project, 'Unused'],
      themeMode: dark ? 'dark' : 'light',
      weeklyGoalHours: 20,
    ),
  );
  await tester.pumpWidget(GroveApp(repository: repository));
  await tester.pumpAndSettle();
  await tester.tap(find.byIcon(Icons.settings_outlined));
  await tester.pumpAndSettle();
  return repository;
}

void main() {
  testWidgets(
    'small weekly targets persist, invalid input cannot turn the goal off',
    (tester) async {
      final repository = await _settings(tester);
      await _tap(tester, find.text('Weekly goal'));
      final input = find.byType(TextField);
      expect(input, findsOneWidget);
      for (final invalid in ['0', '169', '6.5', '-1', '0x10', '']) {
        await tester.enterText(input, invalid);
        await _tap(tester, find.widgetWithText(FilledButton, 'Save'));
        expect(find.byType(GroveSheet), findsOneWidget);
        expect(find.textContaining('whole number'), findsOneWidget);
        expect((await repository.load()).weeklyGoalHours, 20);
      }
      tester.view.viewInsets = const FakeViewPadding(bottom: 260);
      await tester.enterText(input, '6');
      await _tap(tester, find.widgetWithText(FilledButton, 'Save'));
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expect((await repository.load()).weeklyGoalHours, 6);
      expect(find.text('6h'), findsOneWidget);
      for (final hours in [1, 168]) {
        await _tap(tester, find.text('Weekly goal'));
        await tester.enterText(input, '$hours');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
        expect((await repository.load()).weeklyGoalHours, hours);
      }
      await _tap(tester, find.text('Weekly goal'));
      await _tap(tester, find.text('Off'));
      expect((await repository.load()).weeklyGoalHours, 0);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Projects stays current across rename, logging and deletion, and protects the last project',
    (tester) async {
      final repository = await _settings(tester, dark: true);
      expect(find.text('Add project'), findsNothing);
      final workspace = tester
          .widget<AppShell>(find.byType(AppShell))
          .workspace;
      await _tap(tester, find.text('Projects'));
      expect(find.text('Weekly goal'), findsNothing);
      expect(find.textContaining('2 entries  ·  1h 15m'), findsOneWidget);
      await _tap(tester, find.text(_project));
      await _tap(tester, find.text('Rename project'));
      tester.view.viewInsets = const FakeViewPadding(bottom: 290);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byType(TextField));
      await tester.pumpAndSettle();
      expect(find.byType(TextField).hitTestable(), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Renamed');
      await _tap(tester, find.widgetWithText(FilledButton, 'Save'));
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expect(
        (await repository.load()).entries!.map((e) => e.project),
        everyElement('Renamed'),
      );
      expect(find.text('Renamed'), findsOneWidget);
      expect(find.textContaining('2 entries  ·  1h 15m'), findsOneWidget);
      workspace.addEntry(_entry('three', 15).copyWith(project: 'Renamed'));
      await tester.pumpAndSettle();
      expect(find.textContaining('3 entries  ·  1h 30m'), findsOneWidget);
      await _tap(tester, find.text('Unused'));
      await _tap(tester, find.text('Delete project'));
      expect((await repository.load()).projects, ['Renamed']);
      expect(find.text('Unused'), findsNothing);
      await _tap(tester, find.text('Renamed'));
      expect(find.text('Delete project'), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Weekly goal'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Data & backup gates Drive, exports current entries, and requires reset confirmation',
    (tester) async {
      final repository = await _settings(tester);
      final workspace = tester
          .widget<AppShell>(find.byType(AppShell))
          .workspace;
      expect(find.text('Clear all workspace data'), findsNothing);
      await _tap(tester, find.text('Data & backup'));
      final drive = find.widgetWithText(ListTile, 'Google Drive backups');
      expect(drive, findsOneWidget);
      if (GoogleDriveBackupService.isConfigured) {
        expect(tester.widget<ListTile>(drive).onTap, isNotNull);
        expect(find.textContaining('manual'), findsWidgets);
      } else {
        expect(tester.widget<ListTile>(drive).onTap, isNull);
        expect(
          find.textContaining('Unavailable in this build'),
          findsOneWidget,
        );
        await _tap(tester, find.text('Google Drive backups'));
        expect(find.text('Connect Google account'), findsNothing);
      }
      workspace.addEntry(_entry('three', 15));
      await tester.pumpAndSettle();
      await _tap(tester, find.text('Export entries (CSV)'));
      expect(find.textContaining('3 entries'), findsOneWidget);
      String? csv;
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (
        request,
      ) async {
        if (request.method == 'Clipboard.setData') {
          csv = (request.arguments as Map)['text'] as String;
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      await _tap(tester, find.text('Copy CSV to clipboard'));
      expect(csv, contains('"Review three"'));
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      await _tap(tester, find.text('Clear all workspace data'));
      expect(find.text('Clear workspace?'), findsOneWidget);
      expect(find.textContaining('safety backup'), findsWidgets);
      await _tap(tester, find.text('Cancel'));
      expect((await repository.load()).entries, hasLength(3));
      expect((await repository.load()).weeklyGoalHours, 20);
      expect(tester.takeException(), isNull);
    },
  );
}
