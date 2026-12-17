import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grove/theme/app_theme.dart';
import 'package:grove/widgets/ui/grove_nav_bar.dart';
import 'package:grove/widgets/ui/grove_sliver_header.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await (FontLoader(
      'Fraunces',
    )..addFont(rootBundle.load('assets/fonts/Fraunces-Regular.ttf'))).load();
    await (FontLoader(
      'Inter',
    )..addFont(rootBundle.load('assets/fonts/Inter-Variable.ttf'))).load();
  });

  test(
    'Fraunces is packaged offline with both faces and its license',
    () async {
      final manifest =
          jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
      final fonts = manifest.where((family) => family['family'] == 'Fraunces');
      expect(fonts, hasLength(1));
      final faces = fonts.single['fonts'] as List;
      expect(
        faces.map((f) => f['asset']),
        unorderedEquals([
          'assets/fonts/Fraunces-Regular.ttf',
          'assets/fonts/Fraunces-Italic.ttf',
        ]),
      );
      for (final face in faces) {
        expect(
          face['style'] ?? 'normal',
          face['asset'].endsWith('Italic.ttf') ? 'italic' : 'normal',
        );
        expect(
          (await rootBundle.load(face['asset'])).lengthInBytes,
          greaterThan(0),
        );
      }
      expect(
        await rootBundle.loadString('assets/fonts/Fraunces-OFL.txt'),
        contains('Fraunces Project Authors'),
      );
    },
  );

  for (final brightness in Brightness.values) {
    final dark = brightness == Brightness.dark;
    final theme = buildAppTheme(brightness: brightness);
    final tokens = theme.grove;
    test('Quiet Ledger colors and type in $brightness', () {
      expect(tokens.canvas, Color(dark ? 0xFF191D21 : 0xFFFAF9F4));
      expect(tokens.ink, Color(dark ? 0xFFF5F2EA : 0xFF212528));
      expect(tokens.inkMuted, Color(dark ? 0xFFAAB4BC : 0xFF5C6670));
      expect(tokens.hairline, Color(dark ? 0xFF383E43 : 0xFFD9DAD4));
      expect(tokens.brand, Color(dark ? 0xFF9BBBD6 : 0xFF365D7B));
      expect(tokens.brandSoft, Color(dark ? 0xFF263440 : 0xFFE8EEF0));
      expect(theme.textTheme.displaySmall!.fontFamily, 'Fraunces');
      expect(theme.textTheme.headlineSmall!.fontFamily, 'Fraunces');
      expect(theme.textTheme.bodyLarge!.fontFamily, 'Inter');
      expect(theme.textTheme.labelLarge!.fontFamily, 'Inter');
    });

    testWidgets(
      'flat navigation retains tap and secondary actions in $brightness',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        var selected = -1;
        var logged = 0;
        var more = 0;
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Scaffold(
              bottomNavigationBar: GroveNavBar(
                selectedIndex: 1,
                onSelect: (i) => selected = i,
                onLog: () => logged++,
                onLogLongPress: () => more++,
              ),
            ),
          ),
        );
        final chrome = tester.widget<Material>(
          find
              .descendant(
                of: find.byType(GroveNavBar),
                matching: find.byType(Material),
              )
              .first,
        );
        expect(chrome.color, tokens.canvas);
        expect(chrome.elevation, 0);
        expect((chrome.shape! as Border).top.color, tokens.hairline);
        expect(
          tester.widget<Text>(find.text('Timeline')).style!.fontWeight,
          FontWeight.bold,
        );
        await tester.tap(find.text('Settings'));
        expect(selected, 3);
        await tester.tap(find.byKey(const ValueKey('log-work-button')));
        await tester.longPress(find.byKey(const ValueKey('log-work-button')));
        expect(logged, 1);
        expect(more, 1);
      },
    );
  }

  testWidgets('360dp raised text keeps full dock labels at 150%', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(360, 780),
            textScaler: TextScaler.linear(1.5),
          ),
          child: Scaffold(
            bottomNavigationBar: GroveNavBar(
              selectedIndex: 1,
              onSelect: (_) {},
              onLog: () {},
              onLogLongPress: () {},
            ),
          ),
        ),
      ),
    );
    for (final label in ['Today', 'Timeline', 'Log', 'Insights', 'Settings']) {
      expect(
        tester
            .renderObject<RenderParagraph>(find.text(label))
            .didExceedMaxLines,
        isFalse,
        reason: label,
      );
    }
  });
  for (final width in [320.0, 390.0]) {
    testWidgets('header leaves Export tappable at $width and 200%', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      var tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: MediaQuery(
            data: MediaQueryData(
              size: Size(width, 640),
              textScaler: const TextScaler.linear(2),
            ),
            child: Scaffold(
              body: CustomScrollView(
                slivers: [
                  GroveSliverHeader(
                    title: 'Timeline',
                    actions: [
                      IconButton(
                        onPressed: () => tapped = true,
                        icon: const Icon(Icons.download_outlined),
                      ),
                    ],
                  ),
                  const SliverToBoxAdapter(child: SizedBox(height: 900)),
                ],
              ),
            ),
          ),
        ),
      );
      expect(find.text('Grove'), findsOneWidget);
      expect(
        tester
            .renderObject<RenderParagraph>(find.text('Timeline'))
            .didExceedMaxLines,
        isFalse,
      );
      expect(
        tester.widget<Text>(find.text('Timeline')).style?.fontFamily,
        'Fraunces',
      );
      expect(
        tester.getBottomLeft(find.text('Grove')).dy,
        lessThanOrEqualTo(tester.getTopLeft(find.text('Timeline')).dy),
      );
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -240));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.download_outlined));
      expect(tapped, isTrue);
      expect(tester.takeException(), isNull);
    });
  }
}
