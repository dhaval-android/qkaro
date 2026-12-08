/// Typed route names and path builders used across [GoRouter] navigation.
class AppRoutes {
  AppRoutes._();

  /// Route name for the default initial QKaro Splash screen.
  static const String splashName = 'splash';

  /// Route path for the default initial QKaro Splash screen.
  static const String splashPath = '/';

  /// Route name for the custom QKaro Role Selection Welcome screen.
  static const String welcomeName = 'welcome';

  /// Route path for the custom QKaro Role Selection Welcome screen.
  static const String welcomePath = '/welcome';

  /// Route name for the Scan QR / Enter Salon Code screen.
  static const String scanQrName = 'scan-qr';

  /// Route path for the Scan QR / Enter Salon Code screen.
  static const String scanQrPath = '/scan';

  /// Route name for the Salon Detail hub screen.
  static const String salonDetailName = 'salon-detail';

  /// Route path pattern for the Salon Detail hub screen.
  static const String salonDetailPath = '/salon/:salonCode';

  /// Route name for the About Salon screen.
  static const String aboutSalonName = 'about-salon';

  /// Route path pattern for the About Salon screen.
  static const String aboutSalonPath = '/salon/:salonCode/about';

  /// Route name for the Select Services (Our Services) screen.
  static const String selectServicesName = 'select-services';

  /// Route path pattern for the Select Services screen.
  static const String selectServicesPath = '/salon/:salonCode/services';

  /// Route name for the Customer Input screen.
  static const String customerDetailsName = 'customer-details';

  /// Route path pattern for the Customer Input screen.
  static const String customerDetailsPath = '/salon/:salonCode/customer';

  /// Route name for the Token Booking Confirmation (On Token Book Status) screen.
  static const String tokenConfirmationName = 'token-confirmation';

  /// Route path pattern for the Token Booking Confirmation screen.
  static const String tokenConfirmationPath = '/token/:tokenId/confirmation';

  /// Route name for the Live Token Status screen.
  static const String liveTokenStatusName = 'live-token-status';

  /// Route path pattern for the Live Token Status screen.
  static const String liveTokenStatusPath = '/token/:tokenId/live';

  /// Route name for the Salon Owner Login screen.
  static const String partnerLoginName = 'partner-login';

  /// Route path for the Salon Owner Login screen.
  static const String partnerLoginPath = '/partner/login';

  /// Route name for the Salon Profile Setup (Partner Registration) screen.
  static const String partnerRegisterName = 'partner-register';

  /// Route path for the Salon Profile Setup screen.
  static const String partnerRegisterPath = '/partner/register';

  /// Route name for the authenticated Salon Owner Dashboard & Services hub.
  static const String partnerDashboardName = 'partner-dashboard';

  /// Route path for the Partner Dashboard screen.
  static const String partnerDashboardPath = '/partner/dashboard';

  /// Route name for the Partner Manage Services (Create/Edit/Delete) screen.
  static const String partnerManageServicesName = 'partner-manage-services';

  /// Route path for the Partner Manage Services screen.
  static const String partnerManageServicesPath = '/partner/services';

  /// Route name for the Partner Edit Salon Details screen.
  static const String partnerEditSalonName = 'partner-edit-salon';

  /// Route path for the Partner Edit Salon Details screen.
  static const String partnerEditSalonPath = '/partner/salon-profile';

  /// Route name for the Partner Salon Gallery screen.
  static const String partnerGalleryName = 'partner-gallery';

  /// Route path for the Partner Salon Gallery screen.
  static const String partnerGalleryPath = '/partner/gallery';

  /// Route name for the Partner Change Password screen.
  static const String partnerChangePasswordName = 'partner-change-password';

  /// Route path for the Partner Change Password screen.
  static const String partnerChangePasswordPath = '/partner/change-password';

  /// Route name for the Partner Billing & Revenue screen.
  static const String partnerBillingName = 'partner-billing';

  /// Route path for the Partner Billing & Revenue screen.
  static const String partnerBillingPath = '/partner/billing';

  /// Route name for the Partner Walk-in Tokens Queue Management screen.
  static const String partnerTokensName = 'partner-tokens';

  /// Route path for the Partner Walk-in Tokens Queue Management screen.
  static const String partnerTokensPath = '/partner/tokens';

  /// Route name for the Partner Salon QR Code Generator & Export screen.
  static const String partnerQrName = 'partner-qr';

  /// Route path for the Partner Salon QR Code Generator & Export screen.
  static const String partnerQrPath = '/partner/qr-code';
}
