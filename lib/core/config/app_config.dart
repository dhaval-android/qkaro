/// Centralized runtime configuration for the QKaro Salon application.
///
/// Uses live QKaro JSON-RPC endpoints by default (`useMockData = false`).
/// Pass `--dart-define=USE_MOCK_DATA=true` during offline UI testing if needed.
class AppConfig {
  AppConfig._();

  /// Base URL for the QKaro backend API.
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://qkaro.in',
  );

  /// Whether customer repositories should serve local mock data instead of live HTTP calls.
  static const bool useMockData = bool.fromEnvironment(
    'USE_MOCK_DATA',
    defaultValue: false,
  );

  /// Whether partner/owner repositories should serve local mock data instead of
  /// calling live QKaro JSON-RPC partner endpoints.
  static const bool useMockPartnerData = bool.fromEnvironment(
    'USE_MOCK_PARTNER_DATA',
    defaultValue: false,
  );

  /// Default HTTP connection timeout duration.
  static const Duration connectTimeout = Duration(seconds: 20);

  /// Default HTTP receive timeout duration.
  static const Duration receiveTimeout = Duration(seconds: 20);

  /// Polling interval for automatic live queue status refreshes.
  static const Duration liveQueuePollInterval = Duration(seconds: 15);

  /// Razorpay Checkout API Key ID (`--dart-define=RAZORPAY_KEY_ID=...`).
  static const String razorpayKeyId = String.fromEnvironment(
    'RAZORPAY_KEY_ID',
    defaultValue: 'rzp_test_U1bMQcpBf5jTNR',
  );

  /// Dummy Razorpay payment ID used only when running with `USE_MOCK_DATA=true`.
  static const String dummyRazorpayPaymentId = 'pay_test123456';

  /// Default payment method label sent alongside token booking confirmation.
  static const String defaultPaymentMethodName = 'Razorpay';

  /// Current semantic application version displayed in the UI.
  static const String appVersion = 'v1.0.0';

  /// Public Terms & Conditions URL.
  static const String termsAndConditionsUrl =
      'https://qkaro.in/terms-and-conditions';

  /// Public Privacy Policy URL.
  static const String privacyPolicyUrl = 'https://qkaro.in/privacy-policy';
}
