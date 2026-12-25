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
  final inverse = dark ? GroveTokens.light : GroveTokens.night;
  const fixedTint = GroveTokens.light;
  const fixedBlue = GroveTokens.night;
  // Supply the Material roles directly so menus, fields and sheets cannot
  // pick up a second, generated palette under the app's shared tokens.
  final colorScheme = ColorScheme(
    brightness: brightness,
    primary: g.brandFill,
    onPrimary: g.onBrandFill,
    primaryContainer: g.brandSoft,
    onPrimaryContainer: g.onBrandSoft,
    primaryFixed: fixedTint.brandSoft,
    primaryFixedDim: fixedBlue.brandFill,
    onPrimaryFixed: fixedTint.ink,
    onPrimaryFixedVariant: fixedBlue.onBrandFill,
    secondary: g.accent,
    onSecondary: g.onAccent,
    secondaryContainer: g.brandSoft,
    onSecondaryContainer: g.onBrandSoft,
    secondaryFixed: fixedTint.brandSoft,
    secondaryFixedDim: fixedBlue.brandFill,
    onSecondaryFixed: fixedTint.ink,
    onSecondaryFixedVariant: fixedBlue.onBrandFill,
    tertiary: g.accent,
    onTertiary: g.onAccent,
    tertiaryContainer: g.brandSoft,
    onTertiaryContainer: g.onBrandSoft,
    tertiaryFixed: fixedTint.brandSoft,
    tertiaryFixedDim: fixedBlue.brandFill,
    onTertiaryFixed: fixedTint.ink,
    onTertiaryFixedVariant: fixedBlue.onBrandFill,
    error: g.danger,
    onError: g.onDanger,
    errorContainer: g.dangerSoft,
    onErrorContainer: g.danger,
    surface: g.surface,
    onSurface: g.ink,
    surfaceDim: g.surfaceSunken,
    surfaceBright: g.surfaceRaised,
    surfaceContainerLowest: g.surfaceSunken,
    surfaceContainerLow: g.canvas,
    surfaceContainer: g.surface,
    surfaceContainerHigh: g.surfaceRaised,
    surfaceContainerHighest: g.surfaceRaised,
    onSurfaceVariant: g.inkMuted,
    outline: g.outline,
    outlineVariant: g.hairline,
    shadow: Colors.black,
    scrim: Colors.black,
    inverseSurface: g.ink,
    onInverseSurface: g.canvas,
    inversePrimary: inverse.brand,
    surfaceTint: Colors.transparent,
  );

  return ThemeData(
    useMaterial3: true,
    fontFamily: AppText.fontFamily,
    extensions: [g],
    brightness: brightness,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: g.canvas,
    textTheme: TextTheme(
      displaySmall: AppText.ledgerHeading.copyWith(color: g.ink),
      headlineSmall: AppText.ledgerSection.copyWith(color: g.ink),
      titleLarge: AppText.title2.copyWith(color: g.ink),
      titleMedium: AppText.title3.copyWith(color: g.ink),
      bodyLarge: AppText.body.copyWith(color: g.ink),
      bodyMedium: AppText.caption.copyWith(color: g.inkMuted),
      bodySmall: AppText.caption.copyWith(color: g.inkSubtle),
      labelLarge: AppText.label.copyWith(color: g.ink),
      labelMedium: AppText.label.copyWith(color: g.ink),
      labelSmall: AppText.eyebrow.copyWith(color: g.inkSubtle),
    ),
    appBarTheme: AppBarTheme(
      titleTextStyle: AppText.ledgerSection.copyWith(color: g.ink),
      backgroundColor: colorScheme.surface,
      foregroundColor: colorScheme.onSurface,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: g.surfaceRaised,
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
        borderRadius: const BorderRadius.all(Radius.circular(Radii.sm)),
        borderSide: BorderSide(color: g.focusRing, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: const BorderRadius.all(Radius.circular(Radii.sm)),
        borderSide: BorderSide(color: g.danger),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: const BorderRadius.all(Radius.circular(Radii.sm)),
        borderSide: BorderSide(color: g.danger, width: 2),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: g.brandFill,
        foregroundColor: g.onBrandFill,
        minimumSize: const Size(0, 50),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.sm),
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: g.ink,
        minimumSize: const Size(0, 50),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        side: BorderSide(color: colorScheme.outline),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.sm),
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
            return g.brandSoft;
          }
          return Colors.transparent;
        }),
        foregroundColor: WidgetStateProperty.resolveWith<Color>((states) {
          if (states.contains(WidgetState.selected)) {
            return g.onBrandSoft;
          }
          return g.ink;
        }),
        side: WidgetStateProperty.resolveWith<BorderSide>((states) {
          return BorderSide(
            color: states.contains(WidgetState.selected)
                ? g.selectionOutline
                : g.outline,
          );
        }),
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
      backgroundColor: colorScheme.inverseSurface,
      contentTextStyle: TextStyle(
        color: colorScheme.onInverseSurface,
        fontSize: 14,
      ),
      actionTextColor: colorScheme.inversePrimary,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.sm),
      ),
      insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
    ),
    dividerTheme: DividerThemeData(color: g.hairline, thickness: 1, space: 1),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: colorScheme.surface,
      indicatorColor: g.brandSoft,
      indicatorShape: StadiumBorder(
        side: BorderSide(color: g.selectionOutline),
      ),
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
      indicatorShape: StadiumBorder(
        side: BorderSide(color: g.selectionOutline),
      ),
      selectedIconTheme: IconThemeData(color: g.onBrandSoft),
      unselectedIconTheme: IconThemeData(color: g.inkMuted),
      selectedLabelTextStyle: TextStyle(
        color: g.onBrandSoft,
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
  Color get appLine => grove.hairline;
  Color get appOnForest => colorScheme.onPrimary;

  /// Solid blue fill for primary buttons and the FAB.
  /// Selected states use the separate tint and its matching ink.
  Color get appAccentFill => grove.brandFill;

  /// Text and icons drawn on top of [appAccentFill].
  Color get appOnAccentFill => grove.onBrandFill;
}
