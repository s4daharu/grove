import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:work_tracker/services/local_backup_service.dart';
import 'package:work_tracker/widgets/local_backups_sheet.dart';

void main() {
  testWidgets('returns the tapped local backup', (tester) async {
    LocalBackup? selected;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async {
                  selected = await showLocalBackupsSheet(context, [
                    LocalBackup(
                      fileName: 'backup-2026-10-16.json',
                      savedAt: DateTime(2026, 10, 16, 9, 5),
                      entryCount: 4,
                      projectCount: 2,
                      byteSize: 2048,
                    ),
                    LocalBackup(
                      fileName: 'backup-2026-10-15.json',
                      savedAt: DateTime(2026, 10, 15, 18, 30),
                      entryCount: 1,
                      projectCount: 1,
                      byteSize: 512,
                    ),
                  ]);
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('Local backups'), findsOneWidget);
    expect(find.textContaining('4 entries · 2 projects'), findsOneWidget);
    expect(find.textContaining('1 entry · 1 project'), findsOneWidget);

    await tester.tap(find.textContaining('4 entries · 2 projects'));
    await tester.pumpAndSettle();

    expect(selected?.fileName, 'backup-2026-10-16.json');
  });

  testWidgets('explains when no local backups exist yet', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => showLocalBackupsSheet(context, const []),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('No local backups yet'), findsOneWidget);
  });
}
