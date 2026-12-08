/// Centralized JSON-RPC API endpoints for the QKaro Salon backend.
class ApiEndpoints {
  ApiEndpoints._();

  /// Fetches salon overview, hours, and payment fee breakdown.
  static const String salonAboutUs = '/api/qkaro/salon/about/us';

  /// Searches for a salon profile by `salon_user_id`.
  static const String salonSearch = '/api/qkaro/salon/search';

  /// Fetches available services for a salon by `profile_id` and `salon_user_id`.
  static const String salonServices = '/api/qkaro/salon/service';

  /// Books a walk-in token without upfront payment (`POST` JSON-RPC 2.0).
  static const String bookToken = '/api/qkaro/salon/book_token';

  /// Books a walk-in token with payment metadata (`POST` JSON-RPC 2.0).
  static const String bookTokenWithPayment =
      '/api/qkaro/salon/book_token/with/payment';

  /// Updates the Razorpay payment verification status for a booked walk-in
  /// token (`POST` JSON-RPC 2.0).
  static const String bookTokenPaymentStatus =
      '/api/qkaro/salon/book_token/payment_status';

  /// Fetches live queue entries for a salon by `sequence_no` and `profile_id`.
  static const String liveQueueStatus = '/api/qkaro/salon/live_status';

  /// Updates the status (`waiting`, `running`, `visited`, `cancelled`) of a
  /// booked walk-in token (`queu_id`) from the Partner Portal.
  static const String partnerTokenStatusUpdate =
      '/api/qkaro/queu/status/update';

  /// Authenticates a salon owner or user into the Partner Portal (`/api/user/token`).
  static const String partnerLogin = '/api/user/token';

  /// Submits new salon registration details to create a salon partner account.
  static const String partnerRegister = '/api/qkaro/salon/register';

  /// Fetches the authenticated partner's live dashboard summary.
  static const String partnerDashboard = '/api/qkaro/partner/dashboard';

  /// Creates a new salon service for the authenticated partner.
  static const String partnerServiceCreate = '/api/qkaro/salon/service/create';

  /// Updates an existing salon service for the authenticated partner.
  static const String partnerServiceUpdate = '/api/qkaro/salon/service/update';

  /// Deletes a salon service for the authenticated partner.
  static const String partnerServiceDelete = '/api/qkaro/salon/service/delete';

  /// Updates the authenticated partner's salon profile and bank details.
  static const String partnerSalonUpdate = '/api/qkaro/salon/details/update';

  /// Toggles whether the partner salon is manually open or closed
  /// (`/api/qkaro/salon/opne/close`).
  static const String partnerSalonOpenClose = '/api/qkaro/salon/opne/close';

  /// Updates the authenticated salon owner's account password.
  static const String partnerChangePassword =
      '/api/qkaro/salon/change/password';

  /// Uploads Base64 salon interior/gallery images for the partner salon.
  static const String partnerAddGallery = '/api/qkaro/salon/add/gallery';

  /// Fetches billing summary and reconciliation entries for the salon.
  static const String partnerBilling = '/api/qkaro/salon/billing';
}
