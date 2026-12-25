import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grove/screens/settings_screen.dart';
import 'package:grove/screens/settings_workspace_pages.dart';
import 'package:grove/theme/app_theme.dart';
import 'package:grove/widgets/ui/grove_card.dart';

void main() {
  for (final brightness in Brightness.values) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('ledger settings, $brightness at ${scale}x', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = scale > 1
            ? const Size(320, 540)
            : const Size(390, 828);
        addTearDown(tester.view.reset);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        var mode = brightness.name;
        var reminders = true;
        await tester.pumpWidget(
          MaterialApp(
            theme: buildAppTheme(brightness: brightness),
            home: Scaffold(
              body: StatefulBuilder(
                builder: (context, change) => SettingsScreen(
                  projectCount: 3,
                  weekStartsMonday: true,
                  remindersEnabled: reminders,
                  reminderHour: 18,
                  reminderMinute: 0,
                  themeMode: mode,
                  onWeekStartChanged: (_) {},
                  onRemindersChanged: (next) => change(() => reminders = next),
                  onReminderTimeChanged: (_, _) {},
                  onThemeModeChanged: (next) => change(() => mode = next),
                  onWeeklyGoalHoursChanged: (_) {},
                  onOpenProjects: () => Navigator.of(context).push<void>(
                    MaterialPageRoute(
                      builder: (_) => ProjectsPage(
                        entries: const [],
                        projects: const ['Studio', 'Home', 'Community'],
                        onAddProject: (_) {},
                        onRenameProject: (_, _) {},
                        onDeleteProject: (_) {},
                      ),
                    ),
                  ),
                  onOpenDataBackup: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        for (final label in ['Appearance', 'Work', 'Data']) {
          expect(find.text(label), findsOneWidget);
        }
        expect(find.byType(GroveCard), findsNWidgets(4));
        expect(find.text('3 projects'), findsOneWidget);
        expect(find.text('Off'), findsOneWidget);
        expect(find.text('6:00 PM'), findsOneWidget);
        expect(find.text('Monday'), findsOneWidget);
        expect(find.text('Data & backup'), findsOneWidget);
        expect(find.text('About Grove'), findsOneWidget);
        Future<void> tap(String label) async {
          final target = find.text(label);
          await Scrollable.ensureVisible(tester.element(target), alignment: .5);
          await tester.pumpAndSettle();
          await tester.tap(target.hitTestable());
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }

        if (scale == 1) {
          final light = tester.getCenter(find.text('Light'));
          final dark = tester.getCenter(find.text('Dark'));
          final system = tester.getCenter(find.text('System'));
          expect(light.dx, lessThan(dark.dx));
          expect(dark.dx, lessThan(system.dx));
          expect(light.dy, closeTo(system.dy, 2));
        }
        for (final choice in ['Light', 'Dark', 'System']) {
          final label = tester.element(find.text(choice));
          expect(
            DefaultTextStyle.of(label).style.fontFamily,
            AppText.fontFamily,
          );
          await tap(choice);
          expect(mode, choice.toLowerCase());
        }
        await tap('Daily reminder');
        expect(reminders, isFalse);
        expect(find.text('6:00 PM'), findsNothing);
        await tap('Projects');
        expect(find.text('Studio'), findsOneWidget);
        expect(
          tester.widget<Text>(find.text('Projects')).style?.fontFamily,
          'Red Hat Display',
        );
        await tester.pageBack();
        await tester.pumpAndSettle();
        await tap('About Grove');
        expect(find.text('Open-source licenses'), findsOneWidget);
      });
    }
  }
}
