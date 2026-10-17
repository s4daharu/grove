import 'package:flutter/material.dart';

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
  final colorScheme =
      ColorScheme.fromSeed(
        seedColor: AppColors.forest,
        brightness: brightness,
      ).copyWith(
        primary: dark ? AppColors.darkForest : AppColors.forest,
        onPrimary: dark ? AppColors.darkPaper : AppColors.white,
        primaryContainer: dark ? AppColors.darkForestLight : AppColors.forestLight,
        onPrimaryContainer: dark ? AppColors.darkForest : AppColors.forest,
        secondary: dark ? AppColors.darkCoral : AppColors.coral,
        onSecondary: dark ? AppColors.darkPaper : AppColors.ink,
        secondaryContainer: dark ? AppColors.darkForestLight : AppColors.forestLight,
        onSecondaryContainer: dark ? AppColors.darkInk : AppColors.ink,
        surface: dark ? AppColors.darkSurface : AppColors.white,
        onSurface: dark ? AppColors.darkInk : AppColors.ink,
        surfaceContainerHighest: dark ? AppColors.darkForestLight : const Color(0xFFEBEFEA),
        outline: dark ? AppColors.darkLine : AppColors.line,
      );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: dark ? AppColors.darkPaper : AppColors.paper,
    textTheme: TextTheme(
      displaySmall: TextStyle(
        color: colorScheme.onSurface,
        fontSize: 32,
        fontWeight: FontWeight.w700,
        letterSpacing: -1.1,
      ),
      headlineSmall: TextStyle(
        color: colorScheme.onSurface,
        fontSize: 24,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
      ),
      titleLarge: TextStyle(
        color: colorScheme.onSurface,
        fontSize: 18,
        fontWeight: FontWeight.w700,
      ),
      titleMedium: TextStyle(
        color: colorScheme.onSurface,
        fontSize: 15,
        fontWeight: FontWeight.w600,
      ),
      bodyLarge: TextStyle(
        color: colorScheme.onSurface,
        fontSize: 16,
        height: 1.4,
      ),
      bodyMedium: TextStyle(
        color: dark ? AppColors.darkMutedInk : AppColors.mutedInk,
        fontSize: 14,
        height: 1.35,
      ),
      labelLarge: TextStyle(
        color: colorScheme.onSurface,
        fontSize: 14,
        fontWeight: FontWeight.w700,
      ),
      labelSmall: TextStyle(
        color: dark ? AppColors.darkMutedInk : AppColors.mutedInk,
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.3,
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: colorScheme.surface,
      foregroundColor: colorScheme.onSurface,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? AppColors.darkSurface : AppColors.paper,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(14)),
        borderSide: BorderSide(color: colorScheme.outline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(14)),
        borderSide: BorderSide(color: colorScheme.outline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(14)),
        borderSide: BorderSide(color: colorScheme.primary, width: 1.5),
      ),
      errorBorder: const OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(14)),
        borderSide: BorderSide(color: Colors.redAccent),
      ),
      focusedErrorBorder: const OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(14)),
        borderSide: BorderSide(color: Colors.redAccent, width: 1.5),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: dark ? AppColors.darkForestFill : AppColors.forest,
        foregroundColor: dark ? AppColors.darkOnForestFill : AppColors.white,
        minimumSize: const Size(0, 50),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: colorScheme.primary,
        minimumSize: const Size(0, 50),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        side: BorderSide(color: colorScheme.outline),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: colorScheme.primary,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith<Color>((states) {
          if (states.contains(WidgetState.selected)) {
            return dark ? AppColors.darkForestFill : AppColors.forest;
          }
          return Colors.transparent;
        }),
        foregroundColor: WidgetStateProperty.resolveWith<Color>((states) {
          if (states.contains(WidgetState.selected)) {
            return dark ? AppColors.darkOnForestFill : AppColors.white;
          }
          return dark ? AppColors.darkInk : AppColors.ink;
        }),
        side: WidgetStatePropertyAll(
          BorderSide(color: dark ? AppColors.darkLine : AppColors.line),
        ),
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
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: dark ? AppColors.darkForestLight : AppColors.forest,
      contentTextStyle: TextStyle(
        color: dark ? AppColors.darkInk : AppColors.white,
        fontSize: 14,
      ),
      actionTextColor: dark ? AppColors.darkCoral : AppColors.coral,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
    ),
    dividerTheme: DividerThemeData(
      color: colorScheme.outline,
      thickness: 1,
      space: 1,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: colorScheme.surface,
      indicatorColor: dark
          ? AppColors.darkForestLight
          : AppColors.forestLight,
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
      indicatorColor: dark
          ? AppColors.darkForestLight
          : AppColors.forestLight,
      selectedIconTheme: IconThemeData(color: colorScheme.primary),
      unselectedIconTheme: IconThemeData(
        color: dark ? AppColors.darkMutedInk : AppColors.mutedInk,
      ),
      selectedLabelTextStyle: TextStyle(
        color: colorScheme.primary,
        fontSize: 12,
        fontWeight: FontWeight.w700,
      ),
      unselectedLabelTextStyle: TextStyle(
        color: dark ? AppColors.darkMutedInk : AppColors.mutedInk,
        fontSize: 12,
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
  Color get appMutedInk => brightness == Brightness.dark
      ? AppColors.darkMutedInk
      : AppColors.mutedInk;
  Color get appForestLight => brightness == Brightness.dark
      ? AppColors.darkForestLight
      : AppColors.forestLight;
  Color get appLine => colorScheme.outline;
  Color get appOnForest => colorScheme.onPrimary;

  /// Solid brand fill for primary buttons, the FAB, and selected states.
  /// Light mode keeps the deep forest green; dark mode uses a muted green so
  /// large filled areas stay calm on dark surfaces.
  Color get appAccentFill => brightness == Brightness.dark
      ? AppColors.darkForestFill
      : AppColors.forest;

  /// Text and icons drawn on top of [appAccentFill].
  Color get appOnAccentFill => brightness == Brightness.dark
      ? AppColors.darkOnForestFill
      : AppColors.white;
}
