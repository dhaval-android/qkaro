import 'package:flutter/material.dart';

/// Botanical Emerald Queue color palette tokens matching the QKaro brand logo
/// (`#154638`) and app icon (`#22503C`).
class AppColors {
  AppColors._();

  /// Rich pine-emerald brand fill matching the QKaro app icon (`#22503C`).
  static const Color primaryContainer = Color(0xFF22503C);

  /// Deep forest green matching the QKaro wordmark logo (`#154638`) for primary CTAs.
  static const Color primary = Color(0xFF154638);

  /// Deepest pine green (`#0E3328`) for pressed states and high-contrast gradients.
  static const Color primaryDeep = Color(0xFF0E3328);

  /// Soft sage tint container (`#D5E9DE`) for selected cards and info banners.
  static const Color primaryFixed = Color(0xFFD5E9DE);

  /// Light botanical surface tint (`#EEF7F2`) for token boxes and pills.
  static const Color primarySoftTint = Color(0xFFEEF7F2);

  /// Live/active emerald green for running tokens and active badges.
  static const Color liveGreen = Color(0xFF10B981);

  /// Vibrant emerald accent (`#136F4E`) for secondary status text and icons.
  static const Color secondary = Color(0xFF136F4E);

  /// Fresh mint container fill (`#B7F0D3`) for live status badges.
  static const Color secondaryContainer = Color(0xFFB7F0D3);

  /// High-contrast dark emerald text rendered on [secondaryContainer].
  static const Color onSecondaryFixed = Color(0xFF002113);

  /// Subtle mint tint (`#E7F7EE`) for verification banners.
  static const Color liveSubtle = Color(0xFFE7F7EE);

  /// Border color for payment verified banners (`#9DE0BE`).
  static const Color liveBorder = Color(0xFF9DE0BE);

  /// Root canvas background (`#F7FAF8`).
  static const Color surface = Color(0xFFF7FAF8);

  /// Pure white card surface (`#FFFFFF`).
  static const Color surfaceLowest = Color(0xFFFFFFFF);

  /// Soft elevated botanical surface tint (`#EFF4F1`).
  static const Color surfaceLow = Color(0xFFEFF4F1);

  /// Muted chip/container surface (`#E5ECE8`).
  static const Color surfaceContainer = Color(0xFFE5ECE8);

  /// Higher-contrast container surface (`#DCE5E0`).
  static const Color surfaceHigh = Color(0xFFDCE5E0);

  /// Highest container surface (`#D1DDD7`) used for hairline borders and tracks.
  static const Color surfaceHighest = Color(0xFFD1DDD7);

  /// Primary dark forest-charcoal ink (`#13201B`).
  static const Color onSurface = Color(0xFF13201B);

  /// Secondary slate-sage text (`#3E4F47`).
  static const Color onSurfaceVariant = Color(0xFF3E4F47);

  /// Muted helper/caption outline ink (`#6B7C73`).
  static const Color outline = Color(0xFF6B7C73);

  /// Subtle border outline variant (`#BCCAC3`).
  static const Color outlineVariant = Color(0xFFBCCAC3);

  /// Deep pine-slate header backdrop used on the token confirmation slip.
  static const Color slipHeaderNavy = Color(0xFF132D24);

  /// Magenta/rose accent pill used on the token slip (`OPD TOKEN SLIP`).
  static const Color slipBadgeRose = Color(0xFFD81B60);

  /// Forest pine button fill used on the print ticket CTA.
  static const Color printPlum = Color(0xFF1E5643);

  /// Warm amber indicator for waiting token status.
  static const Color warningAmber = Color(0xFFF59E0B);

  /// Dark amber text for waiting token status.
  static const Color warningAmberText = Color(0xFFB45309);

  /// Warm brown-orange accent for stylist/department highlights.
  static const Color tertiary = Color(0xFFA33200);

  /// Destructive/error red (`#BA1A1A`).
  static const Color error = Color(0xFFBA1A1A);

  /// Soft error tint container (`#FFDAD6`).
  static const Color errorContainer = Color(0xFFFFDAD6);

  /// Inverse dark surface (`#2E303A`) used for toasts and viewfinder frame.
  static const Color inverseSurface = Color(0xFF2E303A);
}
