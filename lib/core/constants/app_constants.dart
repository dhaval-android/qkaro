/// Layout spacing, border radii, and domain constants for Electric Queue UI.
class AppConstants {
  AppConstants._();

  /// Extra-small spacing unit (`4.0`).
  static const double spaceXs = 4.0;

  /// Small spacing unit (`8.0`).
  static const double spaceSm = 8.0;

  /// Medium spacing unit / default horizontal screen gutter (`16.0`).
  static const double spaceMd = 16.0;

  /// Large spacing unit (`24.0`).
  static const double spaceLg = 24.0;

  /// Extra-large spacing unit (`32.0`).
  static const double spaceXl = 32.0;

  /// Standard card corner radius (`16.0`).
  static const double radiusDefault = 16.0;

  /// Large card/modal corner radius (`24.0`).
  static const double radiusMd = 24.0;

  /// Extra-large container corner radius (`32.0`).
  static const double radiusLg = 32.0;

  /// Pill-shaped corner radius (`9999.0`).
  static const double radiusFull = 9999.0;

  /// Maximum width of the centered mobile viewport on web and tablet screens.
  static const double maxMobileViewportWidth = 440.0;

  /// Minimum viewport width above which tablet/web framing is applied.
  static const double tabletBreakpoint = 520.0;

  /// Default country calling code shown beside the customer mobile input.
  static const String defaultCountryCode = '+91';

  /// Primary sample salon sequence code (`QK-00002`).
  static const String sampleSalonCodePrimary = 'QK-00002';

  /// Secondary sample salon sequence code (`QK-00001`).
  static const String sampleSalonCodeSecondary = 'QK-00001';
}
