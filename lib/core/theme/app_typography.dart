import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_colors.dart';

/// Typography scale powered by Plus Jakarta Sans matching `DESIGN.md`.
class AppTypography {
  AppTypography._();

  /// Extra-large display style for hero token identifiers (e.g., `T-025`, `001`).
  static TextStyle get tokenDisplay => GoogleFonts.plusJakartaSans(
        fontSize: 44,
        fontWeight: FontWeight.w800,
        height: 1.09,
        letterSpacing: -0.88,
        color: AppColors.primary,
      );

  /// Extra-large headline style (`36px`).
  static TextStyle get headlineXl => GoogleFonts.plusJakartaSans(
        fontSize: 36,
        fontWeight: FontWeight.w800,
        height: 1.22,
        letterSpacing: -1.08,
        color: AppColors.onSurface,
      );

  /// Large headline style (`28px`).
  static TextStyle get headlineLg => GoogleFonts.plusJakartaSans(
        fontSize: 28,
        fontWeight: FontWeight.w700,
        height: 1.28,
        letterSpacing: -0.56,
        color: AppColors.onSurface,
      );

  /// Medium headline style (`22px`) for salon titles and banners.
  static TextStyle get headlineMd => GoogleFonts.plusJakartaSans(
        fontSize: 22,
        fontWeight: FontWeight.w700,
        height: 1.27,
        letterSpacing: -0.22,
        color: AppColors.onSurface,
      );

  /// Small headline style (`18px`) for screen titles and card headers.
  static TextStyle get headlineSm => GoogleFonts.plusJakartaSans(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        height: 1.33,
        color: AppColors.onSurface,
      );

  /// Large body text (`16px`) for primary inputs and prominent descriptions.
  static TextStyle get bodyLg => GoogleFonts.plusJakartaSans(
        fontSize: 16,
        fontWeight: FontWeight.w500,
        height: 1.5,
        color: AppColors.onSurface,
      );

  /// Medium body text (`14px`) for standard copy.
  static TextStyle get bodyMd => GoogleFonts.plusJakartaSans(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        height: 1.43,
        color: AppColors.onSurfaceVariant,
      );

  /// Small body text (`12px`) for helper text and subtitles.
  static TextStyle get bodySm => GoogleFonts.plusJakartaSans(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        height: 1.33,
        color: AppColors.onSurfaceVariant,
      );

  /// Large label style (`16px` bold) for primary CTA button text.
  static TextStyle get labelLg => GoogleFonts.plusJakartaSans(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        height: 1.25,
        color: Colors.white,
      );

  /// Medium label style (`14px` semi-bold) for form labels and chips.
  static TextStyle get labelMd => GoogleFonts.plusJakartaSans(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        height: 1.29,
        color: AppColors.onSurface,
      );

  /// Small uppercase/compact label style (`11px` bold) for badges and pills.
  static TextStyle get labelSm => GoogleFonts.plusJakartaSans(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        height: 1.27,
        letterSpacing: 0.55,
        color: AppColors.onSurfaceVariant,
      );
}
