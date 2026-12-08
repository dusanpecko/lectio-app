import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';
import 'app_spacing.dart';

class AppTheme {
  static final ThemeData light = ThemeData(
    brightness: Brightness.light,
    colorScheme: ColorScheme(
      brightness: Brightness.light,
      primary: AppColors.primary,
      onPrimary: AppColors.buttonText,
      secondary: AppColors.buttonBackground,
      onSecondary: AppColors.buttonText,
      error: AppColors.error,
      onError: Colors.white,
      surface: AppColors.background,
      onSurface: AppColors.textPrimary,
      surfaceContainerHighest: AppColors.card,
    ),
    useMaterial3: true,
    scaffoldBackgroundColor: AppColors.scaffoldBackground,
    textTheme: GoogleFonts.interTextTheme(),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.appBarBackground,
      foregroundColor: AppColors.appBarText,
      elevation: 0,
      centerTitle: true,
      titleTextStyle: TextStyle(
        fontWeight: FontWeight.bold,
        fontSize: 20,
        color: AppColors.appBarText,
      ),
    ),
    cardTheme: const CardThemeData(
      color: AppColors.card,
      shadowColor: AppColors.cardShadow,
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(AppRadius.lg)),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.buttonBackground,
        foregroundColor: AppColors.buttonText,
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(AppRadius.lg)),
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.primary,
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    inputDecorationTheme: const InputDecorationTheme(
      filled: true,
      fillColor: AppColors.card,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(AppRadius.lg)),
        borderSide: BorderSide(color: AppColors.primary),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(AppRadius.lg)),
        borderSide: BorderSide(color: AppColors.primary, width: 2),
      ),
      labelStyle: TextStyle(color: AppColors.primary),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: AppColors.primary,
      contentTextStyle: TextStyle(color: AppColors.buttonText),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: AppColors.primary,
    ),
    iconTheme: const IconThemeData(color: AppColors.primary),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: AppColors.primary,
      foregroundColor: Colors.white,
      elevation: 4,
      shape: StadiumBorder(),
    ),
    dividerColor: AppColors.divider,
  );

  /// Sépia = svetlá téma na teplom „papieri“ (11.3.1). Tlačidlá a lišta
  /// ostávajú v brandovej fialovej, mení sa pozadie, karty a text.
  static final ThemeData sepia = light.copyWith(
    colorScheme: light.colorScheme.copyWith(
      surface: AppColors.sepiaBackground,
      onSurface: AppColors.sepiaCardTitle,
      surfaceContainerHighest: AppColors.sepiaCard,
    ),
    scaffoldBackgroundColor: AppColors.sepiaBackground,
    canvasColor: AppColors.sepiaBackground,
    cardTheme: light.cardTheme.copyWith(
      color: AppColors.sepiaCard,
      shadowColor: AppColors.sepiaShadow.withValues(alpha: 0.10),
    ),
    dialogTheme: const DialogThemeData(backgroundColor: AppColors.sepiaCard),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.sepiaCard,
      modalBackgroundColor: AppColors.sepiaCard,
    ),
    inputDecorationTheme: light.inputDecorationTheme.copyWith(
      fillColor: AppColors.sepiaCard,
    ),
    dividerColor: AppColors.sepiaDivider,
    extensions: const [AppPaper(sepia: true)],
  );

  static final ThemeData dark = ThemeData(
    brightness: Brightness.dark,
    colorScheme: ColorScheme(
      brightness: Brightness.dark,
      primary: AppColors.darkPrimary,
      onPrimary: AppColors.darkButtonText,
      secondary: AppColors.darkButtonBackground,
      onSecondary: AppColors.darkButtonText,
      error: AppColors.darkError,
      onError: Colors.black,
      surface: AppColors.darkBackground,
      onSurface: AppColors.darkTextPrimary,
      surfaceContainerHighest: AppColors.darkCard,
    ),
    useMaterial3: true,
    scaffoldBackgroundColor: AppColors.darkScaffoldBackground,
    textTheme: GoogleFonts.interTextTheme(
      ThemeData(brightness: Brightness.dark).textTheme,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.darkAppBarBackground,
      foregroundColor: AppColors.darkAppBarText,
      elevation: 0,
      centerTitle: true,
      titleTextStyle: TextStyle(
        fontWeight: FontWeight.bold,
        fontSize: 20,
        color: AppColors.darkAppBarText,
      ),
    ),
    cardTheme: const CardThemeData(
      color: AppColors.darkCard,
      shadowColor: AppColors.darkCardShadow,
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(AppRadius.lg)),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.darkButtonBackground,
        foregroundColor: AppColors.darkButtonText,
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(AppRadius.lg)),
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.darkAccent,
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    inputDecorationTheme: const InputDecorationTheme(
      filled: true,
      fillColor: AppColors.darkInputFill,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(AppRadius.lg)),
        borderSide: BorderSide(color: AppColors.darkPrimary),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(AppRadius.lg)),
        borderSide: BorderSide(color: AppColors.darkPrimary, width: 2),
      ),
      labelStyle: TextStyle(color: Colors.white70),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: AppColors.darkPrimary,
      contentTextStyle: TextStyle(color: Colors.white),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: AppColors.darkPrimary,
    ),
    iconTheme: const IconThemeData(color: Colors.white),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: AppColors.darkPrimary,
      foregroundColor: Colors.white,
      elevation: 4,
      shape: StadiumBorder(),
    ),
    dividerColor: AppColors.darkDivider,
  );
}
