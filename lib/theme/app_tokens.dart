import 'package:flutter/material.dart';

IconData groveCategoryIcon(String category) => switch (category) {
  'Build' => Icons.inventory_2_outlined,
  'Meetings' => Icons.forum_outlined,
  'Planning' => Icons.event_available_outlined,
  'Learning' => Icons.auto_stories_outlined,
  _ => Icons.work_outline_rounded,
};

@immutable
class CategoryStyle {
  const CategoryStyle(this.tint, this.ink, this.solid);
  final Color tint, ink, solid;
}

abstract final class Space {
  static const s1 = 4.0,
      s2 = 8.0,
      s3 = 12.0,
      s4 = 16.0,
      s5 = 20.0,
      s6 = 24.0,
      s7 = 32.0,
      s8 = 40.0;
  static double gutter(BuildContext context) =>
      switch (MediaQuery.sizeOf(context).width) {
        < 360 => s4,
        < 390 => s5,
        _ => s6,
      };
}

abstract final class Radii {
  static const xs = 8.0,
      sm = 12.0,
      md = 16.0,
      lg = 24.0,
      xl = 28.0,
      full = 999.0;
}

abstract final class Motion {
  static const fast = Duration(milliseconds: 120);
  static const base = Duration(milliseconds: 200);
  static const slow = Duration(milliseconds: 320);
  static const chart = Duration(milliseconds: 450);
  static const curve = Curves.easeOutCubic;
  static Duration duration(BuildContext context, [Duration value = base]) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : value;
}

/// Semantic colors. Decorative solids are never used as text on a surface.
@immutable
class GroveTokens extends ThemeExtension<GroveTokens> {
  const GroveTokens({this.dark = false});
  final bool dark;
  static const light = GroveTokens();
  static const night = GroveTokens(dark: true);
  Color get canvas => Color(dark ? 0xFF191D21 : 0xFFFAF9F4);
  Color get surface => canvas;
  Color get surfaceRaised => Color(dark ? 0xFF282E34 : 0xFFFFFFFF);
  Color get surfaceSunken => Color(dark ? 0xFF171A1E : 0xFFEEEFED);

  /// A decorative divider is not a sufficient boundary for a form control.
  Color get hairline => Color(dark ? 0xFF383E43 : 0xFFD9DAD4);
  Color get outline => Color(dark ? 0xFF7C8996 : 0xFF737F88);
  Color get focusRing => Color(dark ? 0xFFAAC7DE : 0xFF2E5678);
  Color get selectionOutline => onBrandSoft;
  Color get track => Color(dark ? 0xFF3D464F : 0xFFD6DADF);

  Color get ink => Color(dark ? 0xFFF5F2EA : 0xFF212528);
  Color get inkMuted => Color(dark ? 0xFFAAB4BC : 0xFF5C6670);
  Color get inkSubtle => Color(dark ? 0xFFA3AFB9 : 0xFF626D77);
  Color get brand => Color(dark ? 0xFF9BBBD6 : 0xFF365D7B);
  Color get brandFill => brand;
  Color get onBrandFill => Color(dark ? 0xFF122434 : 0xFFFFFFFF);
  Color get brandSoft => Color(dark ? 0xFF263440 : 0xFFE8EEF0);
  Color get onBrandSoft => brand;
  Color get accent => brand;
  Color get onAccent => onBrandFill;
  Color get danger => Color(dark ? 0xFFF3ABB0 : 0xFF963F46);
  Color get onDanger => Color(dark ? 0xFF272023 : 0xFFFFFEFA);
  Color get dangerSoft => Color(dark ? 0xFF472F35 : 0xFFF6E7E6);

  // Compatibility for HeroCard and charts: the primary summary uses the
  // same flat neutral surface and text hierarchy as the rest of the app.
  Color get heroText => ink;
  Color get heroMuted => inkMuted;
  LinearGradient get heroGradient => LinearGradient(colors: [surface, surface]);
  Map<String, CategoryStyle> get categories => dark
      ? const {
          'Build': CategoryStyle(
            Color(0xFF263440),
            Color(0xFF9BBBD6),
            Color(0xFF9BBBD6),
          ),
          'Meetings': CategoryStyle(
            Color(0xFF1E2D35),
            Color(0xFF9CCBE0),
            Color(0xFF7FB3CC),
          ),
          'Planning': CategoryStyle(
            Color(0xFF392B24),
            Color(0xFFE1AB85),
            Color(0xFFE1AB85),
          ),
          'Learning': CategoryStyle(
            Color(0xFF2A2640),
            Color(0xFFC1B8F0),
            Color(0xFFA599E3),
          ),
          'Other': CategoryStyle(
            Color(0xFF232B26),
            Color(0xFFAFC0B5),
            Color(0xFF8FA398),
          ),
        }
      : const {
          'Build': CategoryStyle(
            Color(0xFFE8EEF0),
            Color(0xFF365D7B),
            Color(0xFF365D7B),
          ),
          'Meetings': CategoryStyle(
            Color(0xFFDCEBF3),
            Color(0xFF1F5670),
            Color(0xFF6FA8C4),
          ),
          'Planning': CategoryStyle(
            Color(0xFFF6E9DF),
            Color(0xFF824622),
            Color(0xFFAF6C44),
          ),
          'Learning': CategoryStyle(
            Color(0xFFE6E1F7),
            Color(0xFF473A8C),
            Color(0xFF8E7FD6),
          ),
          'Other': CategoryStyle(
            Color(0xFFE3EBE5),
            Color(0xFF3C4D44),
            Color(0xFF7C8F84),
          ),
        };
  CategoryStyle category(String name) =>
      categories[name] ?? categories['Other']!;
  CategoryStyle categoryStyle(String name) => category(name);
  static const _projects = [
    Color(0xFF2F8F75),
    Color(0xFFE58F72),
    Color(0xFF6FA8C4),
    Color(0xFFD9A92B),
    Color(0xFF8E7FD6),
    Color(0xFFC86B8F),
    Color(0xFF6FA05A),
    Color(0xFF8A7B6A),
  ];
  Color projectColor(String name) {
    var hash = 0;
    for (final unit in name.trim().toLowerCase().codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    final color = _projects[hash % _projects.length];
    if (!dark) return color;
    final hsl = HSLColor.fromColor(color);
    return hsl.withLightness((hsl.lightness + .08).clamp(0, 1)).toColor();
  }

  List<Color> get heatRamp => dark
      ? const [
          Color(0xFF303A43),
          Color(0xFF365064),
          Color(0xFF456987),
          Color(0xFF4C708E),
          Color(0xFF9BBBD6),
        ]
      : const [
          Color(0xFFDFE5E8),
          Color(0xFFCFDDE7),
          Color(0xFFAEC3D4),
          Color(0xFF87A4B9),
          Color(0xFF365D7B),
        ];
  int heatStep(int minutes) => minutes <= 0
      ? 0
      : minutes < 45
      ? 1
      : minutes < 120
      ? 2
      : minutes < 240
      ? 3
      : 4;
  Color heat(int minutes) => heatRamp[heatStep(minutes)];
  Color heatInk(int minutes) {
    final background = heat(minutes);
    final darkInk = GroveTokens.light.ink;
    final contrast =
        (background.computeLuminance() + .05) /
        (darkInk.computeLuminance() + .05);
    return contrast >= 4.5 ? darkInk : GroveTokens.night.heroText;
  }

  @override
  GroveTokens copyWith({bool? dark}) => GroveTokens(dark: dark ?? this.dark);
  @override
  GroveTokens lerp(covariant GroveTokens? other, double t) =>
      t < .5 ? this : other ?? this;
}

extension GroveTheme on ThemeData {
  GroveTokens get grove =>
      extension<GroveTokens>() ??
      (brightness == Brightness.dark ? GroveTokens.night : GroveTokens.light);
}
