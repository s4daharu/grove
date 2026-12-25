import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grove/theme/app_tokens.dart';

double contrast(Color a, Color b) {
  final first = a.computeLuminance();
  final second = b.computeLuminance();
  return (math.max(first, second) + .05) / (math.min(first, second) + .05);
}

void main() {
  for (final g in [GroveTokens.light, GroveTokens.night]) {
    final name = g.dark ? 'dark' : 'light';
    test('$name semantic text pairs meet WCAG AA', () {
      for (final surface in [g.canvas, g.surface, g.surfaceRaised]) {
        for (final ink in [g.ink, g.inkMuted, g.inkSubtle, g.brand, g.danger]) {
          expect(
            contrast(ink, surface),
            greaterThanOrEqualTo(4.5),
            reason:
                '$name ${ink.toARGB32().toRadixString(16)} on ${surface.toARGB32().toRadixString(16)}',
          );
        }
      }
      expect(contrast(g.onBrandFill, g.brandFill), greaterThanOrEqualTo(4.5));
      expect(contrast(g.onAccent, g.accent), greaterThanOrEqualTo(4.5));
      expect(contrast(g.onLive, g.live), greaterThanOrEqualTo(4.5));
      expect(contrast(g.brand, g.brandSoft), greaterThanOrEqualTo(4.5));
      expect(contrast(g.danger, g.dangerSoft), greaterThanOrEqualTo(4.5));
      for (final heat in g.heatRamp) {
        expect(
          math.max(
            contrast(GroveTokens.light.ink, heat),
            contrast(GroveTokens.night.heroText, heat),
          ),
          greaterThanOrEqualTo(4.5),
        );
      }
      for (final background in g.heroGradient.colors) {
        expect(contrast(g.heroText, background), greaterThanOrEqualTo(4.5));
        expect(contrast(g.heroMuted, background), greaterThanOrEqualTo(4.5));
      }
      for (final style in g.categories.values) {
        expect(contrast(style.ink, style.tint), greaterThanOrEqualTo(4.5));
        // Focus labels its blocks, and is dark in both themes.
        if (g.dark) {
          expect(contrast(g.canvas, style.solid), greaterThanOrEqualTo(4.5));
        }
      }
    });
    test('$name heat thresholds and deterministic project colors', () {
      expect([0, 1, 44, 45, 119, 120, 239, 240].map(g.heatStep), [
        0,
        1,
        1,
        2,
        2,
        3,
        3,
        4,
      ]);
      expect(g.projectColor('Grove'), g.projectColor(' grove '));
      expect(g.category('Unknown').ink, g.category('Other').ink);
    });
  }
}
