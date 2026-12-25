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
    await (FontLoader('Red Hat Display')
          ..addFont(rootBundle.load('assets/fonts/RedHatDisplay-Variable.ttf')))
        .load();
    await (FontLoader(
      'Inter',
    )..addFont(rootBundle.load('assets/fonts/Inter-Variable.ttf'))).load();
  });

  test('Red Hat Display is packaged offline with its license', () async {
    final manifest =
        jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
    final font = manifest.singleWhere(
      (family) => family['family'] == 'Red Hat Display',
    );
    const asset = 'assets/fonts/RedHatDisplay-Variable.ttf';
    final faces = font['fonts'] as List;
    expect(faces.map((face) => face['asset']), everyElement(asset));
    expect(faces.map((face) => face['weight']), containsAll([700, 800]));
    expect((await rootBundle.load(asset)).lengthInBytes, greaterThan(0));
    expect(
      await rootBundle.loadString('assets/fonts/RedHatDisplay-OFL.txt'),
      contains('Red Hat Project Authors'),
    );
  });

  for (final brightness in Brightness.values) {
    final dark = brightness == Brightness.dark;
    final theme = buildAppTheme(brightness: brightness);
    final tokens = theme.grove;
    test('Grove colors and type in $brightness', () {
      expect(tokens.canvas, Color(dark ? 0xFF12142A : 0xFFEEF0F8));
      expect(tokens.ink, Color(dark ? 0xFFF1F2FB : 0xFF1B1E3F));
      expect(tokens.inkMuted, Color(dark ? 0xFFA9AECF : 0xFF565B7D));
      expect(tokens.hairline, Color(dark ? 0xFF343960 : 0xFFD5D8EA));
      expect(tokens.brand, Color(dark ? 0xFF9AA1FF : 0xFF343A94));
      expect(tokens.brandSoft, Color(dark ? 0xFF2C3060 : 0xFFDFE2F3));
      expect(theme.textTheme.displaySmall!.fontFamily, 'Red Hat Display');
      expect(theme.textTheme.headlineSmall!.fontFamily, 'Red Hat Display');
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
        expect(chrome.color, tokens.surfaceRaised);
        expect(chrome.elevation, 0);
        expect((chrome.shape! as Border).top.color, tokens.hairline);
        expect(
          tester.widget<Text>(find.text('Timeline')).style!.fontWeight,
          FontWeight.bold,
        );
        expect(find.text('Settings'), findsNothing);
        await tester.tap(find.text('Insights'));
        expect(selected, 2);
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
    for (final label in ['Today', 'Timeline', 'Insights', 'Log']) {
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
        'Red Hat Display',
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
