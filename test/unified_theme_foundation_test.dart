import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grove/theme/app_theme.dart';

double _contrast(Color a, Color b) {
  final first = a.computeLuminance();
  final second = b.computeLuminance();
  return (math.max(first, second) + .05) / (math.min(first, second) + .05);
}

void main() {
  for (final brightness in Brightness.values) {
    final dark = brightness == Brightness.dark;
    final mode = dark ? 'dark' : 'light';

    test(
      '$mode Material surfaces and actions match the approved flat preview',
      () {
        final theme = buildAppTheme(brightness: brightness);
        final g = theme.grove;
        final scheme = theme.colorScheme;

        expect(
          theme.scaffoldBackgroundColor,
          Color(dark ? 0xFF191D21 : 0xFFFAF9F4),
        );
        expect(scheme.surface, Color(dark ? 0xFF191D21 : 0xFFFAF9F4));
        expect(g.surfaceRaised, Color(dark ? 0xFF282E34 : 0xFFFFFFFF));
        expect(scheme.primary, Color(dark ? 0xFF9BBBD6 : 0xFF365D7B));
        expect(scheme.onPrimary, Color(dark ? 0xFF122434 : 0xFFFFFFFF));
        expect(scheme.primaryContainer, Color(dark ? 0xFF263440 : 0xFFE8EEF0));
        expect(
          scheme.onPrimaryContainer,
          Color(dark ? 0xFF9BBBD6 : 0xFF365D7B),
        );
        expect(theme.bottomSheetTheme.backgroundColor, g.surface);
        expect(theme.dialogTheme.backgroundColor, g.surface);
        expect(scheme.surfaceTint, Colors.transparent);
        expect(g.heroGradient.colors, everyElement(g.surface));
        expect(theme.dividerTheme.color, g.hairline);
        expect(
          theme.filledButtonTheme.style!.backgroundColor!.resolve({}),
          scheme.primary,
        );
        expect(
          theme.filledButtonTheme.style!.foregroundColor!.resolve({}),
          scheme.onPrimary,
        );
      },
    );

    test('$mode calendar activity ramp progresses monotonically', () {
      final ramp = buildAppTheme(brightness: brightness).grove.heatRamp;
      for (var index = 1; index < ramp.length; index++) {
        final current = ramp[index].computeLuminance();
        final previous = ramp[index - 1].computeLuminance();
        expect(current, dark ? greaterThan(previous) : lessThan(previous));
      }
    });

    test('$mode input outlines distinguish fields from decorative rules', () {
      final theme = buildAppTheme(brightness: brightness);
      final g = theme.grove;
      final input = theme.inputDecorationTheme;
      final stroke = (input.enabledBorder! as OutlineInputBorder).borderSide;
      final focused = (input.focusedBorder! as OutlineInputBorder).borderSide;

      expect(stroke.color, Color(dark ? 0xFF7C8996 : 0xFF737F88));
      expect(stroke.color, isNot(g.hairline));
      expect(
        _contrast(stroke.color, input.fillColor!),
        greaterThanOrEqualTo(3),
      );
      expect(_contrast(stroke.color, g.surface), greaterThanOrEqualTo(3));
      expect(
        _contrast(focused.color, input.fillColor!),
        greaterThanOrEqualTo(3),
      );
      expect(focused.width, greaterThanOrEqualTo(2));
    });

    test('$mode primary, selected, and destructive roles remain distinct', () {
      final theme = buildAppTheme(brightness: brightness);
      final g = theme.grove;
      final scheme = theme.colorScheme;
      final segmented = theme.segmentedButtonTheme.style!;
      const selected = {WidgetState.selected};
      final selectedFill = segmented.backgroundColor!.resolve(selected)!;
      final selectedInk = segmented.foregroundColor!.resolve(selected)!;
      final selectedOutline = segmented.side!.resolve(selected)!.color;

      expect(selectedFill, scheme.primaryContainer);
      expect(selectedInk, scheme.onPrimaryContainer);
      expect(_contrast(selectedInk, selectedFill), greaterThanOrEqualTo(4.5));
      expect(_contrast(selectedOutline, selectedFill), greaterThanOrEqualTo(3));
      expect(_contrast(selectedOutline, g.surface), greaterThanOrEqualTo(3));
      expect(
        _contrast(scheme.onError, scheme.error),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrast(scheme.onErrorContainer, scheme.errorContainer),
        greaterThanOrEqualTo(4.5),
      );
      expect(scheme.error, isNot(scheme.primary));
    });
  }
}
