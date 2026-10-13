import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

abstract final class AppColors {
  static const surface = Color(0xFFFCF9F4);
  static const outline = Color(0xFF82746D);
  static const onSurface = Color(0xFF1C1C19);
  static const onSurfaceVariant = Color(0xFF50453E);
  static const surfaceContainer = Color(0xFFF0EDE9);
  static const surfaceContainerHigh = Color(0xFFEBE8E3);
  static const surfaceContainerHighest = Color(0xFFE5E2DD);
  static const surfaceContainerLow = Color(0xFFF6F3EE);
  static const surfaceContainerLowest = Color(0xFFFFFFFF);
  static const primary = Color(0xFF553722);
  static const primaryContainer = Color(0xFF6F4E37);
  static const primaryFixed = Color(0xFFFFDCC6);
  static const onPrimary = Color(0xFFFFFFFF);
  static const secondary = Color(0xFF835418);
  static const secondaryContainer = Color(0xFFFDBD77);
  static const secondaryFixed = Color(0xFFFFDCBB);
  static const onSecondaryContainer = Color(0xFF784A0D);
  static const tertiary = Color(0xFF004830);
  static const tertiaryFixed = Color(0xFFB1F0CE);
  static const onTertiary = Color(0xFFFFFFFF);
  static const error = Color(0xFFBA1A1A);
  static const errorContainer = Color(0xFFFFDAD6);
  static const onErrorContainer = Color(0xFF93000A);
  static const outlineVariant = Color(0xFFD4C3BA);
}

abstract final class AppTheme {
  static ThemeData get light => ThemeData(
    useMaterial3: true,
    fontFamily: 'BeVietnamPro',
    scaffoldBackgroundColor: AppColors.surface,
    colorScheme: const ColorScheme.light(
      primary: AppColors.primary,
      onPrimary: AppColors.onPrimary,
      primaryContainer: AppColors.primaryContainer,
      secondary: AppColors.secondary,
      secondaryContainer: AppColors.secondaryContainer,
      onSecondaryContainer: AppColors.onSecondaryContainer,
      tertiary: AppColors.tertiary,
      error: AppColors.error,
      errorContainer: AppColors.errorContainer,
      onErrorContainer: AppColors.onErrorContainer,
      surface: AppColors.surface,
      onSurface: AppColors.onSurface,
      outline: AppColors.outline,
    ),
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: AppColors.primaryContainer,
      selectionColor: Color(0x55EABDA0),
      selectionHandleColor: AppColors.primaryContainer,
    ),
    dialogTheme: const DialogThemeData(
      backgroundColor: AppColors.surfaceContainerLowest,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
    ),
    appBarTheme: const AppBarTheme(
      systemOverlayStyle: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        systemNavigationBarColor: AppColors.surface,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
    ),
  );
}
