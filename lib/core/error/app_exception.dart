/// Base exception type for recoverable application errors across layers.
sealed class AppException implements Exception {
  /// Creates an [AppException] with a user-friendly [message] and optional [code].
  const AppException(this.message, {this.code, this.cause});

  /// Human-readable description suitable for presentation in the UI.
  final String message;

  /// Optional machine-readable error code returned by the backend or client.
  final String? code;

  /// Optional underlying exception or error object for diagnostics.
  final Object? cause;

  @override
  String toString() => 'AppException(code: $code, message: $message)';
}

/// Exception thrown when a network or HTTP transport error occurs.
final class NetworkException extends AppException {
  /// Creates a [NetworkException] with optional HTTP [statusCode].
  const NetworkException(
    super.message, {
    super.code,
    super.cause,
    this.statusCode,
  });

  /// HTTP status code when available (e.g., `404`, `500`).
  final int? statusCode;
}

/// Exception thrown when a requested salon or token resource cannot be found.
final class NotFoundException extends AppException {
  /// Creates a [NotFoundException] for a missing domain resource.
  const NotFoundException(super.message, {super.code, super.cause});
}

/// Exception thrown when user input or request payload validation fails.
final class ValidationException extends AppException {
  /// Creates a [ValidationException] describing the invalid input.
  const ValidationException(super.message, {super.code, super.cause});
}

/// Exception thrown when authentication fails or a session token is invalid.
final class AuthException extends AppException {
  /// Creates an [AuthException] for invalid credentials or expired tokens.
  const AuthException(super.message, {super.code, super.cause});
}

/// Exception thrown when Razorpay checkout fails or is dismissed, carrying
/// any payment or order identifiers returned by the gateway failure payload.
final class RazorpayPaymentFailedException extends AppException {
  /// Creates a [RazorpayPaymentFailedException].
  const RazorpayPaymentFailedException(
    super.message, {
    super.code = 'PAYMENT_FAILED',
    super.cause,
    this.paymentId,
    this.orderId,
    this.signature,
  });

  /// Gateway payment ID associated with the failed attempt, if available.
  final String? paymentId;

  /// Gateway order ID associated with the failed attempt, if available.
  final String? orderId;

  /// Gateway signature if supplied.
  final String? signature;
}
