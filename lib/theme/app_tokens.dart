import 'package:flutter/material.dart';

IconData groveCategoryIcon(String category) => switch (category) {
  'Build' => Icons.code_rounded,
  'Meetings' => Icons.forum_outlined,
  'Planning' => Icons.route_rounded,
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
      MediaQuery.sizeOf(context).width < 360 ? s4 : s5;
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
  Color get canvas => Color(dark ? 0xFF0E1210 : 0xFFF4F6F1);
  Color get surface => Color(dark ? 0xFF161B18 : 0xFFFFFFFF);
  Color get surfaceRaised => Color(dark ? 0xFF1C2220 : 0xFFFFFFFF);
  Color get surfaceSunken => Color(dark ? 0xFF0B0F0D : 0xFFEDF1EA);
  Color get hairline => Color(dark ? 0xFF2A332E : 0xFFE3E8E1);
  Color get ink => Color(dark ? 0xFFE8EDE9 : 0xFF121B18);
  Color get inkMuted => Color(dark ? 0xFF9AA79F : 0xFF5E6B65);
  Color get inkSubtle => Color(dark ? 0xFF87948C : 0xFF64716A);
  Color get brand => Color(dark ? 0xFF8AC5A5 : 0xFF0B3B36);
  Color get brandFill => Color(dark ? 0xFF2F6A53 : 0xFF0B3B36);
  Color get onBrandFill => Color(dark ? 0xFFEAF2EC : 0xFFFFFFFF);
  Color get brandSoft => Color(dark ? 0xFF212C26 : 0xFFD7E9DD);
  Color get accent => Color(dark ? 0xFFE8A98F : 0xFFF2B19B);
  Color get onAccent => Color(dark ? 0xFF101412 : 0xFF3A1608);
  Color get danger => Color(dark ? 0xFFF08A82 : 0xFFB54747);
  // The draft's 12% light tint yields 4.48:1; 10% keeps error copy AA.
  Color get dangerSoft =>
      Color.alphaBlend(danger.withValues(alpha: dark ? .16 : .10), surface);
  Color get heroText => Color(dark ? 0xFFF1F6F2 : 0xFFFFFFFF);
  Color get heroMuted => Color(dark ? 0xFFB5CFC2 : 0xFFBFD8CB);
  LinearGradient get heroGradient => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: dark
        ? const [Color(0xFF1F4D3F), Color(0xFF17372D)]
        : const [Color(0xFF0F4A42), Color(0xFF0B3B36), Color(0xFF072B27)],
  );
  Map<String, CategoryStyle> get categories => dark
      ? const {
          'Build': CategoryStyle(
            Color(0xFF3A2620),
            Color(0xFFF2B19B),
            Color(0xFFE8A98F),
          ),
          'Meetings': CategoryStyle(
            Color(0xFF1E2D35),
            Color(0xFF9CCBE0),
            Color(0xFF7FB3CC),
          ),
          'Planning': CategoryStyle(
            Color(0xFF342D18),
            Color(0xFFE9C867),
            Color(0xFFD9B94A),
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
            Color(0xFFFBE3DA),
            Color(0xFF8A3B22),
            Color(0xFFE58F72),
          ),
          'Meetings': CategoryStyle(
            Color(0xFFDCEBF3),
            Color(0xFF1F5670),
            Color(0xFF6FA8C4),
          ),
          'Planning': CategoryStyle(
            Color(0xFFFAEFC9),
            Color(0xFF6E5410),
            Color(0xFFD9A92B),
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
          Color(0xFF1A211E),
          Color(0xFF1F3A30),
          Color(0xFF2A5645),
          Color(0xFF3A7A62),
          Color(0xFF8AC5A5),
        ]
      : const [
          Color(0xFFEDF1EA),
          Color(0xFFCFE5D8),
          Color(0xFF9DCDB2),
          Color(0xFF4F9C7C),
          Color(0xFF0B3B36),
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
