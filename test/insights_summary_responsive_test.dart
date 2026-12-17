import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grove/models/work_entry.dart';
import 'package:grove/screens/insights_screen.dart';
import 'package:grove/theme/app_theme.dart';
import 'package:grove/widgets/animated_count.dart';

void main() {
  setUpAll(() async {
    await (FontLoader(
      'Inter',
    )..addFont(rootBundle.load('assets/fonts/Inter-Variable.ttf'))).load();
    await (FontLoader('Fraunces')
          ..addFont(rootBundle.load('assets/fonts/Fraunces-Regular.ttf'))
          ..addFont(rootBundle.load('assets/fonts/Fraunces-Italic.ttf')))
        .load();
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('weekly duration uses the available width at $scale× text', (
      tester,
    ) async {
      tester.view.physicalSize = Size(scale == 1 ? 360 : 320, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final now = DateTime(2026, 11, 12, 12);
      const durationText = '2h 15m';
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(scale),
              disableAnimations: true,
            ),
            child: child!,
          ),
          home: Scaffold(
            body: InsightsScreen(
              entries: [
                WorkEntry(
                  id: 'build',
                  title: 'Testing the reader',
                  project: 'Grove',
                  category: 'Build',
                  duration: const Duration(hours: 2, minutes: 15),
                  date: now,
                ),
              ],
              weekStartsMonday: true,
              weeklyGoalHours: 40,
              now: now,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final duration = find.descendant(
        of: find.byType(AnimatedCount),
        matching: find.text(durationText),
      );
      expect(duration, findsOneWidget);
      if (scale == 1) {
        final paragraph = tester.renderObject<RenderParagraph>(
          find.descendant(of: duration, matching: find.byType(RichText)),
        );
        final painter = TextPainter(
          text: paragraph.text,
          textDirection: paragraph.textDirection,
          textScaler: paragraph.textScaler,
        )..layout(maxWidth: paragraph.size.width);
        addTearDown(painter.dispose);
        expect(painter.computeLineMetrics(), hasLength(1));
      }
      expect(find.text('6% of 40h goal'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
