import 'razorpay_checkout_io.dart'
    if (dart.library.js_interop) 'razorpay_checkout_web.dart' as impl;

export '../error/app_exception.dart' show RazorpayPaymentFailedException;

/// Successful Razorpay payment payload returned after checkout completion.
class RazorpayCheckoutResult {
  /// Creates a [RazorpayCheckoutResult].
  const RazorpayCheckoutResult({
    required this.paymentId,
    this.orderId,
    this.signature,
    this.paymentMethodName = 'Razorpay',
  });

  /// Razorpay payment ID (`rzp_...` / `pay_...`).
  final String paymentId;

  /// Optional Razorpay order ID when server-created orders are enabled.
  final String? orderId;

  /// Optional Razorpay HMAC signature.
  final String? signature;

  /// Gateway / method label stored alongside the booking record.
  final String paymentMethodName;
}

/// Abstract payment gateway interface allowing tests to stub Razorpay cleanly.
abstract interface class RazorpayCheckoutGateway {
  /// Opens Razorpay Checkout for [amountInInr] INR using [keyId].
  Future<RazorpayCheckoutResult> openCheckout({
    required String keyId,
    required double amountInInr,
    required String salonName,
    required String description,
    required String customerName,
    required String customerPhone,
    String? orderId,
  });
}

/// Live cross-platform Razorpay checkout implementation (`razorpay_flutter` on
/// Android/iOS, `checkout.js` on Web).
class LiveRazorpayCheckoutGateway implements RazorpayCheckoutGateway {
  /// Creates a [LiveRazorpayCheckoutGateway].
  const LiveRazorpayCheckoutGateway();

  @override
  Future<RazorpayCheckoutResult> openCheckout({
    required String keyId,
    required double amountInInr,
    required String salonName,
    required String description,
    required String customerName,
    required String customerPhone,
    String? orderId,
  }) {
    return impl.openRazorpayCheckout(
      keyId: keyId,
      amountInInr: amountInInr,
      salonName: salonName,
      description: description,
      customerName: customerName,
      customerPhone: customerPhone,
      orderId: orderId,
    );
  }
}
