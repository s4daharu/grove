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
      lg = 20.0,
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
  Color get canvas => Color(dark ? 0xFF101218 : 0xFFF4F5F9);
  Color get surface => canvas;
  Color get surfaceRaised => Color(dark ? 0xFF1B1E27 : 0xFFFFFFFF);
  Color get surfaceSunken => Color(dark ? 0xFF0B0C11 : 0xFFE9EBF2);

  /// A decorative divider is not a sufficient boundary for a form control.
  Color get hairline => Color(dark ? 0xFF2D313D : 0xFFE3E5ED);
  Color get outline => Color(dark ? 0xFF82879A : 0xFF72778C);
  Color get focusRing => Color(dark ? 0xFFA3A9FF : 0xFF4348B8);
  Color get selectionOutline => onBrandSoft;
  Color get track => Color(dark ? 0xFF2F3340 : 0xFFE6E8F0);

  Color get ink => Color(dark ? 0xFFF2F3F7 : 0xFF1A1C28);
  Color get inkMuted => Color(dark ? 0xFFA9AEBD : 0xFF5A5F72);
  Color get inkSubtle => Color(dark ? 0xFFA0A5B5 : 0xFF61667A);
  Color get brand => Color(dark ? 0xFFA3A9FF : 0xFF4348B8);
  Color get brandFill => brand;
  Color get onBrandFill => Color(dark ? 0xFF101218 : 0xFFFFFFFF);
  Color get brandSoft => Color(dark ? 0xFF292D4D : 0xFFE9EAFB);
  Color get onBrandSoft => brand;
  Color get accent => brand;
  Color get onAccent => onBrandFill;

  /// Reserved for a running focus timer. Never use it for a plain action.
  Color get live => Color(dark ? 0xFFFF8A6B : 0xFFFF7F5F);
  Color get onLive => const Color(0xFF1A1C28);
  Color get danger => Color(dark ? 0xFFFFA9A9 : 0xFFA3323F);
  Color get onDanger => Color(dark ? 0xFF2B1420 : 0xFFFFFFFF);
  Color get dangerSoft => Color(dark ? 0xFF4A2636 : 0xFFF8E1E4);

  // Compatibility for HeroCard and charts: the primary summary uses the
  // same flat neutral surface and text hierarchy as the rest of the app.
  Color get heroText => ink;
  Color get heroMuted => inkMuted;
  LinearGradient get heroGradient => LinearGradient(colors: [surface, surface]);
  Map<String, CategoryStyle> get categories => dark
      ? const {
          'Build': CategoryStyle(
            Color(0xFF292D4D),
            Color(0xFFA9AFFF),
            Color(0xFF7C84F0),
          ),
          'Meetings': CategoryStyle(
            Color(0xFF17344A),
            Color(0xFF8CCBF2),
            Color(0xFF5FB4E8),
          ),
          'Planning': CategoryStyle(
            Color(0xFF40331A),
            Color(0xFFF5CB70),
            Color(0xFFF0BC48),
          ),
          'Learning': CategoryStyle(
            Color(0xFF38284E),
            Color(0xFFD2B3F5),
            Color(0xFFBE93EC),
          ),
          'Other': CategoryStyle(
            Color(0xFF2B2F48),
            Color(0xFFBDC1D6),
            Color(0xFF8F95B0),
          ),
        }
      : const {
          'Build': CategoryStyle(
            Color(0xFFE9EAFB),
            Color(0xFF4348B8),
            Color(0xFF5A60D6),
          ),
          'Meetings': CategoryStyle(
            Color(0xFFD9ECF8),
            Color(0xFF1B5A80),
            Color(0xFF4FA3D8),
          ),
          'Planning': CategoryStyle(
            Color(0xFFFAEBC8),
            Color(0xFF7A5200),
            Color(0xFFE9AE2B),
          ),
          'Learning': CategoryStyle(
            Color(0xFFEEE3F8),
            Color(0xFF6A3A9C),
            Color(0xFFA678D8),
          ),
          'Other': CategoryStyle(
            Color(0xFFE3E5EE),
            Color(0xFF4A4F6B),
            Color(0xFF8F95B0),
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
          Color(0xFF242733),
          Color(0xFF3A4080),
          Color(0xFF4A519E),
          Color(0xFF5A62B8),
          Color(0xFFA3A9FF),
        ]
      : const [
          Color(0xFFECEEF4),
          Color(0xFFC5CAEB),
          Color(0xFF9DA5DE),
          Color(0xFF7F88D0),
          Color(0xFF4348B8),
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
