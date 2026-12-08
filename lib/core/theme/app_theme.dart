import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';
import 'app_typography.dart';

/// Material 3 theme and elevation presets for the QKaro Electric Queue UI.
class AppTheme {
  AppTheme._();

  /// Level 1 subtle ambient shadow for resting cards.
  static List<BoxShadow> get cardShadow => const <BoxShadow>[
        BoxShadow(
          color: Color(0x0A0F172A),
          blurRadius: 20,
          spreadRadius: -2,
          offset: Offset(0, 4),
        ),
        BoxShadow(
          color: Color(0x050F172A),
          blurRadius: 2,
          offset: Offset(0, 1),
        ),
      ];

  /// Level 2 floating shadow for sticky bottom bars and overlays.
  static List<BoxShadow> get floatingShadow => const <BoxShadow>[
        BoxShadow(
          color: Color(0x140F172A),
          blurRadius: 32,
          spreadRadius: -4,
          offset: Offset(0, 12),
        ),
      ];

  /// Level 3 forest-green glow shadow for primary pill CTA buttons.
  static List<BoxShadow> get primaryButtonGlow => const <BoxShadow>[
        BoxShadow(
          color: Color(0x4D154638),
          blurRadius: 24,
          spreadRadius: -2,
          offset: Offset(0, 8),
        ),
      ];

  /// Returns the configured light [ThemeData] for QKaro Salon.
  static ThemeData get lightTheme {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      brightness: Brightness.light,
      primary: AppColors.primary,
      onPrimary: Colors.white,
      primaryContainer: AppColors.primaryContainer,
      onPrimaryContainer: const Color(0xFFF4FAF6),
      secondary: AppColors.secondary,
      onSecondary: Colors.white,
      secondaryContainer: AppColors.secondaryContainer,
      onSecondaryContainer: AppColors.onSecondaryFixed,
      tertiary: AppColors.tertiary,
      error: AppColors.error,
      onError: Colors.white,
      errorContainer: AppColors.errorContainer,
      surface: AppColors.surface,
      onSurface: AppColors.onSurface,
      onSurfaceVariant: AppColors.onSurfaceVariant,
      outline: AppColors.outline,
      outlineVariant: AppColors.outlineVariant,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppColors.surface,
      textTheme: GoogleFonts.plusJakartaSansTextTheme().copyWith(
        headlineLarge: AppTypography.headlineLg,
        headlineMedium: AppTypography.headlineMd,
        headlineSmall: AppTypography.headlineSm,
        bodyLarge: AppTypography.bodyLg,
        bodyMedium: AppTypography.bodyMd,
        bodySmall: AppTypography.bodySm,
        labelLarge: AppTypography.labelLg,
        labelMedium: AppTypography.labelMd,
        labelSmall: AppTypography.labelSm,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: AppTypography.headlineSm,
      ),
      cardTheme: CardThemeData(
        color: AppColors.surfaceLowest,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        margin: EdgeInsets.zero,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.inverseSurface,
        contentTextStyle: AppTypography.bodyMd.copyWith(color: Colors.white),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
    );
  }
}
