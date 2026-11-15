import 'package:flutter/material.dart';
import 'app_tokens.dart';
import 'app_text.dart';

export 'app_tokens.dart';
export 'app_text.dart';

@Deprecated('Use Theme.of(context).grove semantic tokens.')
abstract final class AppColors {
  static const ink = Color(0xFF17211F);
  static const mutedInk = Color(0xFF68736E);
  static const forest = Color(0xFF0B3B36);
  static const forestLight = Color(0xFFD7E9DD);
  static const paper = Color(0xFFF6F7F2);
  static const white = Color(0xFFFFFFFF);
  static const line = Color(0xFFE0E5DF);
  static const coral = Color(0xFFF2B19B);
  static const yellow = Color(0xFFF6D98B);
  static const lavender = Color(0xFFD9D2F3);
  static const blue = Color(0xFFB7D9E8);
  static const danger = Color(0xFFB54747);

  // Dark palette — graphite surfaces with a whisper of green, a soft sage
  // accent for text/icons, and deep muted green for solid fills.
  static const darkInk = Color(0xFFE5EAE6);
  static const darkMutedInk = Color(0xFF9AA79F);
  static const darkForest = Color(0xFF8AC5A5);
  static const darkForestLight = Color(0xFF212C26);
  static const darkForestFill = Color(0xFF2F6A53);
  static const darkOnForestFill = Color(0xFFEAF2EC);
  static const darkPaper = Color(0xFF101412);
  static const darkSurface = Color(0xFF171C1A);
  static const darkLine = Color(0xFF303B35);
  static const darkCoral = Color(0xFFE8A98F);
}

ThemeData buildAppTheme({Brightness brightness = Brightness.light}) {
  final dark = brightness == Brightness.dark;
  final g = dark ? GroveTokens.night : GroveTokens.light;
  final colorScheme =
      ColorScheme.fromSeed(
        seedColor: GroveTokens.light.brand,
        brightness: brightness,
      ).copyWith(
        primary: g.brand,
        onPrimary: dark ? g.canvas : g.onBrandFill,
        primaryContainer: g.brandSoft,
        onPrimaryContainer: g.brand,
        secondary: g.accent,
        onSecondary: g.onAccent,
        secondaryContainer: g.brandSoft,
        onSecondaryContainer: g.ink,
        surface: g.surface,
        onSurface: g.ink,
        onSurfaceVariant: g.inkMuted,
        surfaceContainerHighest: g.surfaceSunken,
        outline: g.hairline,
        error: g.danger,
        onError: dark ? g.canvas : g.surface,
      );

  return ThemeData(
    useMaterial3: true,
    fontFamily: 'Inter',
    extensions: [g],
    brightness: brightness,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: g.canvas,
    textTheme: TextTheme(
      displaySmall: AppText.title1.copyWith(color: g.ink),
      headlineSmall: AppText.title2.copyWith(color: g.ink),
      titleLarge: AppText.title2.copyWith(color: g.ink),
      titleMedium: AppText.title3.copyWith(color: g.ink),
      bodyLarge: AppText.body.copyWith(color: g.ink),
      bodyMedium: AppText.caption.copyWith(color: g.inkMuted),
      bodySmall: AppText.caption.copyWith(color: g.inkSubtle),
      labelLarge: AppText.label.copyWith(color: g.ink),
      labelMedium: AppText.label.copyWith(color: g.ink),
      labelSmall: AppText.eyebrow.copyWith(color: g.inkSubtle),
    ).apply(fontFamily: 'Inter'),
    appBarTheme: AppBarTheme(
      backgroundColor: colorScheme.surface,
      foregroundColor: colorScheme.onSurface,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: g.surfaceSunken,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(Radii.sm)),
        borderSide: BorderSide(color: colorScheme.outline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(Radii.sm)),
        borderSide: BorderSide(color: colorScheme.outline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(Radii.sm)),
        borderSide: BorderSide(color: colorScheme.primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: const BorderRadius.all(Radius.circular(Radii.sm)),
        borderSide: BorderSide(color: g.danger),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: const BorderRadius.all(Radius.circular(Radii.sm)),
        borderSide: BorderSide(color: g.danger, width: 1.5),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: g.brandFill,
        foregroundColor: g.onBrandFill,
        minimumSize: const Size(0, 50),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.md),
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: colorScheme.primary,
        minimumSize: const Size(0, 50),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        side: BorderSide(color: colorScheme.outline),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.md),
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        foregroundColor: colorScheme.primary,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith<Color>((states) {
          if (states.contains(WidgetState.selected)) {
            return g.brandFill;
          }
          return Colors.transparent;
        }),
        foregroundColor: WidgetStateProperty.resolveWith<Color>((states) {
          if (states.contains(WidgetState.selected)) {
            return g.onBrandFill;
          }
          return g.ink;
        }),
        side: WidgetStatePropertyAll(BorderSide(color: g.hairline)),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: colorScheme.surface,
      modalBackgroundColor: colorScheme.surface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: colorScheme.outline,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      clipBehavior: Clip.antiAlias,
      constraints: BoxConstraints(maxWidth: 780),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: colorScheme.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.xl),
      ),
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: dark ? g.ink : const Color(0xFF17211F),
      contentTextStyle: TextStyle(
        color: dark ? g.canvas : g.surface,
        fontSize: 14,
      ),
      actionTextColor: dark ? g.brandFill : g.accent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.md),
      ),
      insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
    ),
    dividerTheme: DividerThemeData(
      color: colorScheme.outline,
      thickness: 1,
      space: 1,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: colorScheme.surface,
      indicatorColor: g.brandSoft,
      height: 72,
      labelTextStyle: WidgetStatePropertyAll(
        TextStyle(
          color: colorScheme.onSurface,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: colorScheme.surface,
      indicatorColor: g.brandSoft,
      selectedIconTheme: IconThemeData(color: colorScheme.primary),
      unselectedIconTheme: IconThemeData(color: g.inkMuted),
      selectedLabelTextStyle: TextStyle(
        color: colorScheme.primary,
        fontSize: 13,
        fontWeight: FontWeight.w700,
      ),
      unselectedLabelTextStyle: TextStyle(
        color: g.inkMuted,
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}

ThemeMode themeModeFromName(String name) {
  switch (name) {
    case 'light':
      return ThemeMode.light;
    case 'dark':
      return ThemeMode.dark;
    default:
      return ThemeMode.system;
  }
}

/// Theme-aware brand colors for widgets that hardcode [AppColors].
/// Use these instead of AppColors directly so dark mode renders correctly.
extension AppThemeColors on ThemeData {
  Color get appSurface => colorScheme.surface;
  Color get appPaper => scaffoldBackgroundColor;
  Color get appForest => colorScheme.primary;
  Color get appInk => colorScheme.onSurface;
  Color get appMutedInk => grove.inkMuted;
  Color get appForestLight => grove.brandSoft;
  Color get appLine => colorScheme.outline;
  Color get appOnForest => colorScheme.onPrimary;

  /// Solid brand fill for primary buttons, the FAB, and selected states.
  /// Light mode keeps the deep forest green; dark mode uses a muted green so
  /// large filled areas stay calm on dark surfaces.
  Color get appAccentFill => grove.brandFill;

  /// Text and icons drawn on top of [appAccentFill].
  Color get appOnAccentFill => grove.onBrandFill;
}
