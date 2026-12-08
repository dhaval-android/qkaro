import 'package:equatable/equatable.dart';

import 'customer_details.dart';

/// Lifecycle state of a walk-in queue token.
enum TokenState {
  /// Token is queued and waiting for a chair.
  waiting('Waiting'),

  /// Customer is next in line and should move to the lounge.
  nextInChair('Next in Chair'),

  /// Customer is actively being served (`running`).
  inChair('Running'),

  /// Service has finished.
  completed('Completed'),

  /// Customer surrendered or cancelled the token.
  cancelled('Cancelled');

  const TokenState(this.label);

  /// User-facing status label.
  final String label;

  /// Maps an API string status to a [TokenState], defaulting to [waiting].
  static TokenState fromApi(String raw) {
    return switch (raw.toLowerCase().trim()) {
      'next_in_chair' || 'next' => TokenState.nextInChair,
      'in_chair' || 'active' || 'serving' || 'running' => TokenState.inChair,
      'completed' || 'done' => TokenState.completed,
      'cancelled' || 'canceled' => TokenState.cancelled,
      _ => TokenState.waiting,
    };
  }
}

/// Confirmed walk-in token slip returned by `/api/qkaro/salon/book_token/with/payment`.
class TokenBooking extends Equatable {
  /// Creates an immutable [TokenBooking] confirmation model.
  const TokenBooking({
    required this.queuId,
    required this.queuNumber,
    required this.profileId,
    required this.profileName,
    required this.salonName,
    required this.salonTagline,
    required this.salonLocation,
    required this.emergencyContact,
    required this.customer,
    required this.bookedDateDisplay,
    required this.paymentStatus,
    required this.totalPaidAmount,
    required this.paymentReference,
    this.razorpayOrderId = '',
    this.razorpayKeyId = '',
    this.expectedDuration = '',
    this.transactionId,
    this.paymentId,
    this.status = TokenState.waiting,
  });

  /// Backend queue row ID (`queu_id`, e.g., `38`).
  final int queuId;

  /// Human-readable token number (`queu_number`, e.g., `001`).
  final String queuNumber;

  /// Salon profile ID (`profile_id`).
  final int profileId;

  /// Assigned stylist, specialist, or department label (`profile_name`).
  final String profileName;

  /// Display name of the salon.
  final String salonName;

  /// Tagline printed inside the slip header.
  final String salonTagline;

  /// Full salon location (`location`).
  final String salonLocation;

  /// Emergency or desk phone contact (`emergency_contact`).
  final String emergencyContact;

  /// Customer details submitted during booking.
  final CustomerDetails customer;

  /// Formatted time/date string returned by API (`date`, e.g., `09:35 AM`).
  final String bookedDateDisplay;

  /// Payment status string from API (`payment_status`, e.g., `paid`).
  final String paymentStatus;

  /// Total paid amount in INR (`total_paid_amount`).
  final double totalPaidAmount;

  /// Razorpay or transaction reference string shown on the verified banner.
  final String paymentReference;

  /// Razorpay order ID created on the server (`order_...`), if applicable.
  final String razorpayOrderId;

  /// Razorpay publishable key ID returned with the order, if applicable.
  final String razorpayKeyId;

  /// Expected service/turn duration or estimated time returned by API (`expected_duration`).
  final String expectedDuration;

  /// Backend numeric transaction ID (`transaction_id`), if provided.
  final int? transactionId;

  /// Backend numeric payment ID (`payment_id`), if provided.
  final int? paymentId;

  /// Current token lifecycle state.
  final TokenState status;

  /// String token identifier used in route paths.
  String get tokenRouteId => queuId.toString();

  /// Returns a copy of this booking with updated payment or lifecycle details.
  TokenBooking copyWith({
    String? paymentStatus,
    double? totalPaidAmount,
    String? paymentReference,
    String? razorpayOrderId,
    String? razorpayKeyId,
    String? expectedDuration,
    int? transactionId,
    int? paymentId,
    TokenState? status,
  }) {
    return TokenBooking(
      queuId: queuId,
      queuNumber: queuNumber,
      profileId: profileId,
      profileName: profileName,
      salonName: salonName,
      salonTagline: salonTagline,
      salonLocation: salonLocation,
      emergencyContact: emergencyContact,
      customer: customer,
      bookedDateDisplay: bookedDateDisplay,
      paymentStatus: paymentStatus ?? this.paymentStatus,
      totalPaidAmount: totalPaidAmount ?? this.totalPaidAmount,
      paymentReference: paymentReference ?? this.paymentReference,
      razorpayOrderId: razorpayOrderId ?? this.razorpayOrderId,
      razorpayKeyId: razorpayKeyId ?? this.razorpayKeyId,
      expectedDuration: expectedDuration ?? this.expectedDuration,
      transactionId: transactionId ?? this.transactionId,
      paymentId: paymentId ?? this.paymentId,
      status: status ?? this.status,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        queuId,
        queuNumber,
        profileId,
        profileName,
        salonName,
        salonTagline,
        salonLocation,
        emergencyContact,
        customer,
        bookedDateDisplay,
        paymentStatus,
        totalPaidAmount,
        paymentReference,
        razorpayOrderId,
        razorpayKeyId,
        expectedDuration,
        transactionId,
        paymentId,
        status,
      ];
}
