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
}

ThemeData buildAppTheme() {
  final colorScheme =
      ColorScheme.fromSeed(
        seedColor: AppColors.forest,
        brightness: Brightness.light,
      ).copyWith(
        primary: AppColors.forest,
        onPrimary: AppColors.white,
        secondary: AppColors.coral,
        onSecondary: AppColors.ink,
        surface: AppColors.white,
        onSurface: AppColors.ink,
      );

  return ThemeData(
    useMaterial3: true,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: AppColors.paper,
    textTheme: const TextTheme(
      displaySmall: TextStyle(
        color: AppColors.ink,
        fontSize: 32,
        fontWeight: FontWeight.w700,
        letterSpacing: -1.1,
      ),
      headlineSmall: TextStyle(
        color: AppColors.ink,
        fontSize: 24,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
      ),
      titleLarge: TextStyle(
        color: AppColors.ink,
        fontSize: 18,
        fontWeight: FontWeight.w700,
      ),
      titleMedium: TextStyle(
        color: AppColors.ink,
        fontSize: 15,
        fontWeight: FontWeight.w600,
      ),
      bodyLarge: TextStyle(color: AppColors.ink, fontSize: 16, height: 1.4),
      bodyMedium: TextStyle(
        color: AppColors.mutedInk,
        fontSize: 14,
        height: 1.35,
      ),
      labelLarge: TextStyle(
        color: AppColors.ink,
        fontSize: 14,
        fontWeight: FontWeight.w700,
      ),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.paper,
      foregroundColor: AppColors.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.paper,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(14)),
        borderSide: BorderSide(color: AppColors.line),
      ),
      enabledBorder: const OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(14)),
        borderSide: BorderSide(color: AppColors.line),
      ),
      focusedBorder: const OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(14)),
        borderSide: BorderSide(color: AppColors.forest, width: 1.5),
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
    navigationBarTheme: const NavigationBarThemeData(
      backgroundColor: AppColors.white,
      indicatorColor: AppColors.forestLight,
      height: 72,
      labelTextStyle: WidgetStatePropertyAll(
        TextStyle(
          color: AppColors.ink,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    navigationRailTheme: const NavigationRailThemeData(
      backgroundColor: AppColors.white,
      indicatorColor: AppColors.forestLight,
      selectedIconTheme: IconThemeData(color: AppColors.forest),
      unselectedIconTheme: IconThemeData(color: AppColors.mutedInk),
      selectedLabelTextStyle: TextStyle(
        color: AppColors.forest,
        fontSize: 12,
        fontWeight: FontWeight.w700,
      ),
      unselectedLabelTextStyle: TextStyle(
        color: AppColors.mutedInk,
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}
