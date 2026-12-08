import '../../core/error/result.dart';
import '../models/customer_details.dart';
import '../models/live_queue_status.dart';
import '../models/salon.dart';
import '../models/salon_service.dart';
import '../models/token_booking.dart';

/// Contract for booking walk-in tokens and tracking live queue status.
abstract interface class TokenRepository {
  /// Submits a walk-in token booking via `/api/qkaro/salon/book_token/with/payment`
  /// and caches the returned slip locally.
  Future<Result<TokenBooking>> bookTokenWithPayment({
    required Salon salon,
    required CustomerDetails customer,
    List<SalonService> selectedServices = const <SalonService>[],
    String? razorpayPaymentId,
    String? paymentMethodName,
  });

  /// Sends Razorpay outcome (`success` or `failed`) via
  /// `/api/qkaro/salon/book_token/payment_status` and returns the updated
  /// booking and server message.
  Future<Result<({TokenBooking booking, String message})>> updatePaymentStatus({
    required TokenBooking booking,
    required String razorpayOrderId,
    required String razorpayPaymentId,
    required String razorpaySignature,
    required String status,
  });

  /// Restores the latest locally cached [TokenBooking], or `null` if none exists.
  Future<TokenBooking?> getCachedActiveToken();

  /// Fetches the live queue entries via `/api/qkaro/salon/live_status`.
  Future<Result<LiveQueueStatus>> getLiveQueueStatus({
    required Salon salon,
    TokenBooking? activeBooking,
  });
}
