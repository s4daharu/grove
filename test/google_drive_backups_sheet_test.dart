import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:grove/data/grove_repository.dart';
import 'package:grove/services/google_drive_backup_service.dart';
import 'package:grove/widgets/google_drive_backups_sheet.dart';

class FakeDriveBackupStore implements DriveBackupStore {
  @override
  String? email;
  final saved = <DriveBackup>[];
  var uploads = 0;
  var connects = 0;
  var failNextListing = false;

  @override
  Future<String?> restoreSession() async => email;

  @override
  Future<String> connect() async {
    connects++;
    email = 'tester@example.com';
    return email!;
  }

  @override
  Future<void> disconnect() async {
    email = null;
  }

  @override
  Future<List<DriveBackup>> list() async {
    if (failNextListing) {
      failNextListing = false;
      throw const DriveBackupException('Google authorization expired.');
    }
    return List.of(saved);
  }

  @override
  Future<void> upload(WorkspaceSnapshot snapshot) async {
    uploads++;
  }

  @override
  Future<WorkspaceSnapshot> download(DriveBackup backup) async =>
      const WorkspaceSnapshot(entries: [], projects: []);

  @override
  Future<void> delete(DriveBackup backup) async {
    saved.remove(backup);
  }
}

void main() {
  late FakeDriveBackupStore store;
  DriveBackup? selected;

  setUp(() {
    store = FakeDriveBackupStore();
    selected = null;
  });

  Future<void> showSheet(
    WidgetTester tester, {
    Size size = const Size(800, 1200),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(builder: (context) => Center(
          child: FilledButton(
            onPressed: () async {
              selected = await showGoogleDriveBackupsSheet(
                context,
                store: store,
                onUpload: () async {
                  await store.upload(const WorkspaceSnapshot(
                    entries: [], projects: []));
                  store.saved.add(DriveBackup(
                    id: 'a123',
                    name: 'grove-backup-new.json',
                    savedAt: DateTime(2026, 10, 26, 9),
                    size: 1024,
                  ));
                },
              );
            },
            child: const Text('open'),
          ),
        )),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('connect, upload, and choose a backup to restore', (tester) async {
    await showSheet(tester);
    expect(find.text('Connect Google account'), findsOneWidget);
    await tester.tap(find.text('Connect Google account'));
    await tester.pumpAndSettle();
    expect(find.text('tester@example.com'), findsOneWidget);
    await tester.tap(find.text('Back up now'));
    await tester.pumpAndSettle();
    expect(store.saved.length, 1);
    expect(find.textContaining('Tap to restore or merge'), findsOneWidget);
    await tester.tap(find.textContaining('Tap to restore or merge'));
    await tester.pumpAndSettle();
    expect(selected?.id, 'a123');
  });

  testWidgets('can reconnect access after listing permission expires',
      (tester) async {
    store.email = 'tester@example.com';
    store.failNextListing = true;
    await showSheet(tester);
    expect(find.text('Google authorization expired.'), findsOneWidget);
    expect(find.text('Reconnect access'), findsOneWidget);
    await tester.tap(find.text('Reconnect access'));
    await tester.pumpAndSettle();
    expect(store.connects, 1);
    expect(find.text('Google authorization expired.'), findsNothing);
    expect(find.text('Google Drive connected'), findsOneWidget);
  });

  testWidgets('deleting a backup requires confirmation', (tester) async {
    store.email = 'tester@example.com';
    final old = DriveBackup(
      id: 'old',
      name: 'grove-backup-old.json',
      savedAt: DateTime(2026, 10, 25, 10),
      size: 200,
    );
    store.saved.add(old);
    await showSheet(tester);
    await tester.tap(find.byTooltip('Delete backup'));
    await tester.pumpAndSettle();
    expect(store.saved, contains(old));
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(store.saved, contains(old));
    await tester.tap(find.byTooltip('Delete backup'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete backup').last);
    await tester.pumpAndSettle();
    expect(store.saved, isEmpty);
    expect(selected, isNull);
  });

  testWidgets('an unconfigured build never prompts for a Google account',
      (tester) async {
    final unconfiguredStore = GoogleDriveBackupService();
    addTearDown(unconfiguredStore.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: FilledButton(
              onPressed: () => showGoogleDriveBackupsSheet(
                context,
                store: unconfiguredStore,
                onUpload: () async {},
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Connect Google account'), findsNothing);
    expect(find.text('Reconnect access'), findsNothing);
  }, skip: GoogleDriveBackupService.isConfigured);

  testWidgets('connected Drive actions remain reachable at 320dp and 200% text',
      (tester) async {
    store.email = 'small-screen-tester@example.com';
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await showSheet(tester, size: const Size(320, 640));
    await tester.scrollUntilVisible(
      find.text('Disconnect'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Disconnect').hitTestable());
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Connect Google account'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Connect Google account').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
