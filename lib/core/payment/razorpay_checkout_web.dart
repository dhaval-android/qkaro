import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import '../error/app_exception.dart';
import 'razorpay_checkout_service.dart';

@JS('Razorpay')
external JSFunction? get _razorpayConstructor;

extension type _JsRazorpayInstance._(JSObject _) implements JSObject {
  external void open();
  external void on(JSString event, JSFunction handler);
}

/// Opens Razorpay Checkout.js modal on Flutter Web.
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

  final constructor = _razorpayConstructor;
  if (constructor == null) {
    throw const NetworkException(
      'Razorpay Checkout failed to load. Please refresh and check your connection.',
    );
  }

  final completer = Completer<RazorpayCheckoutResult>();

  final onSuccess = ((JSObject response) {
    final paymentId =
        (response.getProperty<JSString?>('razorpay_payment_id'.toJS)?.toDart ??
                '')
            .trim();
    final orderId =
        response.getProperty<JSString?>('razorpay_order_id'.toJS)?.toDart;
    final signature =
        response.getProperty<JSString?>('razorpay_signature'.toJS)?.toDart;
    if (!completer.isCompleted) {
      if (paymentId.isEmpty) {
        completer.completeError(
          const ValidationException(
            'Payment completed without a Razorpay payment ID.',
            code: 'PAYMENT_FAILED',
          ),
        );
      } else {
        completer.complete(
          RazorpayCheckoutResult(
            paymentId: paymentId,
            orderId: orderId,
            signature: signature,
            paymentMethodName: 'Razorpay',
          ),
        );
      }
    }
  }).toJS;

  final onDismiss = (() {
    if (!completer.isCompleted) {
      completer.completeError(
        const RazorpayPaymentFailedException(
          'Payment was cancelled. Complete payment to book your token.',
          code: 'PAYMENT_CANCELLED',
        ),
      );
    }
  }).toJS;

  final onFailed = ((JSObject failureEvent) {
    if (completer.isCompleted) return;
    final errorObj = failureEvent.getProperty<JSObject?>('error'.toJS);
    final desc =
        (errorObj?.getProperty<JSString?>('description'.toJS)?.toDart ?? '')
            .trim();
    final metaObj = errorObj?.getProperty<JSObject?>('metadata'.toJS);
    final failedPaymentId =
        (metaObj?.getProperty<JSString?>('payment_id'.toJS)?.toDart ?? '')
            .trim();
    final failedOrderId =
        (metaObj?.getProperty<JSString?>('order_id'.toJS)?.toDart ?? '').trim();
    completer.completeError(
      RazorpayPaymentFailedException(
        desc.isNotEmpty ? desc : 'Razorpay payment failed. Please try again.',
        code: 'PAYMENT_FAILED',
        paymentId: failedPaymentId.isNotEmpty ? failedPaymentId : null,
        orderId: failedOrderId.isNotEmpty ? failedOrderId : null,
      ),
    );
  }).toJS;

  final normalizedOrderId = orderId?.trim();
  final options = <String, dynamic>{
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
    'theme': <String, dynamic>{'color': '#154638'},
    'handler': onSuccess,
    'modal': <String, dynamic>{'ondismiss': onDismiss},
  }.jsify() as JSObject;

  try {
    final instance =
        constructor.callAsConstructor<_JsRazorpayInstance>(options);
    instance.on('payment.failed'.toJS, onFailed);
    instance.open();
    return await completer.future;
  } on AppException {
    rethrow;
  } catch (error) {
    throw NetworkException(
      'Unable to launch Razorpay Checkout in browser.',
      cause: error,
    );
  }
}
