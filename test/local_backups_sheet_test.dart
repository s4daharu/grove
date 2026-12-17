import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:grove/services/local_backup_service.dart';
import 'package:grove/widgets/local_backups_sheet.dart';

void main() {
  final recentBackup = LocalBackup(
    fileName: 'backup-2026-10-16.json',
    savedAt: DateTime(2026, 10, 16, 9, 5),
    entryCount: 4,
    projectCount: 2,
    byteSize: 2048,
  );
  final olderBackup = LocalBackup(
    fileName: 'backup-2026-10-15.json',
    savedAt: DateTime(2026, 10, 15, 18, 30),
    entryCount: 1,
    projectCount: 1,
    byteSize: 512,
  );

  /// Pumps a host screen whose button opens the sheet with [backups].
  Future<void> pumpSheetHost(
    WidgetTester tester,
    List<LocalBackup> backups,
    void Function(LocalBackupSelection?) onResult,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async {
                  onResult(await showLocalBackupsSheet(context, backups));
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('restores the tapped local backup', (tester) async {
    LocalBackupSelection? selection;
    await pumpSheetHost(
      tester,
      [recentBackup, olderBackup],
      (value) => selection = value,
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.textContaining('4 entries · 2 projects'), findsOneWidget);

    await tester.tap(find.textContaining('4 entries · 2 projects'));
    await tester.pumpAndSettle();

    expect(selection?.action, LocalBackupAction.restore);
    expect(selection?.backup.fileName, 'backup-2026-10-16.json');
  });

  testWidgets('saves a copy of a local backup', (tester) async {
    LocalBackupSelection? selection;
    await pumpSheetHost(
      tester,
      [olderBackup, recentBackup],
      (value) => selection = value,
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.tap(
      find.descendant(
        of: find.ancestor(
          of: find.textContaining('1 entry · 1 project'),
          matching: find.byType(ListTile),
        ),
        matching: find.byIcon(Icons.save_alt_rounded),
      ),
    );
    await tester.pumpAndSettle();

    expect(selection?.action, LocalBackupAction.export);
    expect(selection?.backup.fileName, 'backup-2026-10-15.json');
  });

  testWidgets('explains when no local backups exist yet', (tester) async {
    await pumpSheetHost(tester, const [], (_) {});

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('No local backups yet'), findsOneWidget);
  });

  testWidgets(
    'narrow large-text users can reach the last snapshot and save it',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      LocalBackupSelection? selection;
      await pumpSheetHost(tester, [
        recentBackup,
        olderBackup,
      ], (value) => selection = value);
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      final save = find.byTooltip('Save a copy').last;
      await tester.ensureVisible(save);
      await tester.pumpAndSettle();
      await tester.tap(save.hitTestable());
      await tester.pumpAndSettle();
      expect(selection?.action, LocalBackupAction.export);
      expect(selection?.backup.fileName, 'backup-2026-10-15.json');
      expect(tester.takeException(), isNull);
    },
  );
}
