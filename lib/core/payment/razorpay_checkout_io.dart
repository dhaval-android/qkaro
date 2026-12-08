import 'dart:async';

import 'package:razorpay_flutter/razorpay_flutter.dart';

import '../error/app_exception.dart';
import 'razorpay_checkout_service.dart';

/// Opens native Android/iOS Razorpay Checkout via `razorpay_flutter`.
Future<RazorpayCheckoutResult> openRazorpayCheckout({
  required String keyId,
  required double amountInInr,
  required String salonName,
  required String description,
  required String customerName,
  required String customerPhone,
  String? orderId,
}) async {
  final amountInPaise = (amountInInr * 100).round();
  if (amountInPaise <= 0) {
    throw const ValidationException('Invalid payment amount for checkout.');
  }

  final razorpay = Razorpay();
  final completer = Completer<RazorpayCheckoutResult>();

  void completeError(AppException error) {
    if (!completer.isCompleted) {
      completer.completeError(error);
    }
  }

  razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, (dynamic response) {
    final success = response is PaymentSuccessResponse ? response : null;
    final paymentId = (success?.paymentId ?? '').trim();
    if (paymentId.isEmpty) {
      completeError(
        const ValidationException(
          'Payment completed without a Razorpay payment ID. Please retry.',
        ),
      );
      return;
    }
    if (!completer.isCompleted) {
      completer.complete(
        RazorpayCheckoutResult(
          paymentId: paymentId,
          orderId: success?.orderId,
          signature: success?.signature,
          paymentMethodName: 'Razorpay',
        ),
      );
    }
  });

  razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, (dynamic response) {
    final failure = response is PaymentFailureResponse ? response : null;
    final rawMessage = (failure?.message ?? '').trim();
    final isCancelled = failure?.code == Razorpay.PAYMENT_CANCELLED;
    final errorMap = failure?.error;
    final metadata = errorMap is Map && errorMap['metadata'] is Map
        ? errorMap['metadata'] as Map
        : errorMap;
    final failedPaymentId = metadata?['payment_id']?.toString().trim();
    final failedOrderId = metadata?['order_id']?.toString().trim();
    final message = rawMessage.isNotEmpty
        ? rawMessage
        : (isCancelled
            ? 'Payment was cancelled. Complete payment to book your token.'
            : 'Payment failed. Please try again.');
    completeError(
      RazorpayPaymentFailedException(
        message,
        code: isCancelled ? 'PAYMENT_CANCELLED' : 'PAYMENT_FAILED',
        paymentId: (failedPaymentId != null && failedPaymentId.isNotEmpty)
            ? failedPaymentId
            : null,
        orderId: (failedOrderId != null && failedOrderId.isNotEmpty)
            ? failedOrderId
            : null,
      ),
    );
  });

  razorpay.on(Razorpay.EVENT_EXTERNAL_WALLET, (dynamic response) {
    final wallet = response is ExternalWalletResponse ? response : null;
    final walletName = (wallet?.walletName ?? 'External Wallet').trim();
    completeError(
      RazorpayPaymentFailedException(
        'Selected $walletName. Please finish wallet confirmation or pay via UPI/Card.',
        code: 'EXTERNAL_WALLET',
      ),
    );
  });

  try {
    final normalizedOrderId = orderId?.trim();
    razorpay.open(<String, dynamic>{
      'key': keyId,
      'amount': amountInPaise,
      'currency': 'INR',
      if (normalizedOrderId != null && normalizedOrderId.isNotEmpty)
        'order_id': normalizedOrderId,
      'name': salonName,
      'description': description,
      'prefill': <String, dynamic>{
        'name': customerName,
        'contact': customerPhone,
      },
      'timeout': 300,
      'theme': <String, dynamic>{'color': '#154638'},
    });

    return await completer.future;
  } on AppException {
    rethrow;
  } catch (error) {
    throw NetworkException(
      'Unable to launch Razorpay checkout on this device.',
      cause: error,
    );
  } finally {
    razorpay.clear();
  }
}
