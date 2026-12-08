import '../../domain/models/customer_details.dart';
import '../../domain/models/salon_service.dart';
import '../../domain/models/token_booking.dart';

/// Serializes [services] as `[{"id": 5, "name": "Hair Cut"}]` or `{}` when empty.
dynamic serializeBookingServices(List<SalonService> services) {
  if (services.isEmpty) {
    return <String, dynamic>{};
  }
  return services
      .map(
        (service) => <String, dynamic>{
          'id': int.tryParse(service.id.trim()) ?? service.id.trim(),
          'name': service.name,
        },
      )
      .toList();
}

/// Computes `total_duration` (in minutes) by summing selected services'
/// durations, falling back to [minimumDuration] when no services are selected.
int computeBookingTotalDuration(
  List<SalonService> services, {
  int minimumDuration = 0,
}) {
  if (services.isEmpty) {
    return minimumDuration;
  }
  return services.fold<int>(
    0,
    (sum, service) => sum + (service.durationMinutes ?? 0),
  );
}

/// Outbound JSON-RPC `params` payload for `/api/qkaro/salon/book_token` (free/no-fee booking).
class BookTokenRequestDto {
  /// Creates a [BookTokenRequestDto].
  const BookTokenRequestDto({
    required this.profileId,
    this.salonUserId = '',
    required this.customer,
    this.selectedServices = const <SalonService>[],
    this.status = 'temporary',
    this.deviceToken = '',
    this.minimumDuration = 0,
  });

  /// Salon profile ID (`profile_id`).
  final int profileId;

  /// Salon user identifier (`salon_user_id`).
  final String salonUserId;

  /// Customer details and optional note.
  final CustomerDetails customer;

  /// Selected salon services; empty sends `{}` per server contract.
  final List<SalonService> selectedServices;

  /// Booking token status flag sent to `/api/qkaro/salon/book_token` (`temporary`).
  final String status;

  /// Firebase Cloud Messaging token for push notifications (`device_token`).
  final String deviceToken;

  /// Fallback duration (`minimum_duration`) from salon `about_data`.
  final int minimumDuration;

  /// Serializes this request into the exact `params` object expected by Odoo JSON-RPC.
  Map<String, dynamic> toParams() => <String, dynamic>{
        'profile_id': profileId,
        if (salonUserId.trim().isNotEmpty) 'salon_user_id': salonUserId.trim(),
        'name': customer.fullName,
        'phone': customer.mobileNumber,
        'gender': customer.gender.apiValue,
        'age': customer.age,
        if (customer.note.trim().isNotEmpty) 'note': customer.note.trim(),
        if (status.trim().isNotEmpty) 'status': status.trim(),
        if (deviceToken.trim().isNotEmpty) 'device_token': deviceToken.trim(),
        'total_duration': computeBookingTotalDuration(
          selectedServices,
          minimumDuration: minimumDuration,
        ),
        'services': serializeBookingServices(selectedServices),
      };
}

/// Outbound JSON-RPC `params` payload for `/api/qkaro/salon/book_token/with/payment`.
class BookTokenWithPaymentRequestDto {
  /// Creates a [BookTokenWithPaymentRequestDto].
  const BookTokenWithPaymentRequestDto({
    required this.profileId,
    this.salonUserId = '',
    required this.customer,
    this.selectedServices = const <SalonService>[],
    this.advanceAmount = 0.0,
    this.taxAmount = 0.0,
    this.platformFee = 0.0,
    required this.totalAmount,
    required this.razorpayPaymentId,
    required this.paymentMethodName,
    this.deviceToken = '',
    this.minimumDuration = 0,
  });

  /// Salon profile ID (`profile_id`).
  final int profileId;

  /// Optional salon user identifier (`salon_user_id`).
  final String salonUserId;

  /// Customer contact and allocation inputs.
  final CustomerDetails customer;

  /// Selected salon services; empty sends `{}` per server contract.
  final List<SalonService> selectedServices;

  /// Base advance amount (`advance_amount`).
  final double advanceAmount;

  /// Tax amount (`tax_amount`).
  final double taxAmount;

  /// Platform fee (`Platform_fee`).
  final double platformFee;

  /// Total payable amount (`total_amount`).
  final double totalAmount;

  /// Payment gateway reference ID (`razorpay_payment_id`).
  final String razorpayPaymentId;

  /// Payment method label (`payment_method_name`).
  final String paymentMethodName;

  /// Firebase Cloud Messaging token for push notifications (`device_token`).
  final String deviceToken;

  /// Fallback duration (`minimum_duration`) from salon `about_data`.
  final int minimumDuration;

  /// Serializes this request into the exact `params` object expected by Odoo JSON-RPC.
  Map<String, dynamic> toParams() => <String, dynamic>{
        'profile_id': profileId,
        if (salonUserId.trim().isNotEmpty) 'salon_user_id': salonUserId.trim(),
        'name': customer.fullName,
        'phone': customer.mobileNumber,
        'gender': customer.gender.apiValue,
        'age': customer.age,
        'advance_amount': advanceAmount,
        'tax_amount': taxAmount,
        'Platform_fee': platformFee,
        'total_amount': totalAmount,
        'razorpay_payment_id': razorpayPaymentId,
        'payment_method_name': paymentMethodName,
        if (customer.note.trim().isNotEmpty) 'note': customer.note.trim(),
        if (deviceToken.trim().isNotEmpty) 'device_token': deviceToken.trim(),
        'total_duration': computeBookingTotalDuration(
          selectedServices,
          minimumDuration: minimumDuration,
        ),
        'services': serializeBookingServices(selectedServices),
      };
}

/// Inbound JSON DTO representing `token_data` from `/api/qkaro/salon/book_token/with/payment`.
class TokenBookingDto {
  /// Creates a [TokenBookingDto].
  const TokenBookingDto({
    required this.profileId,
    required this.profileName,
    required this.queuId,
    required this.queuNumber,
    required this.visitorName,
    required this.contact,
    required this.age,
    required this.gender,
    required this.dateDisplay,
    required this.location,
    required this.emergencyContact,
    required this.paymentStatus,
    required this.totalPaidAmount,
    required this.razorpayPaymentId,
    this.razorpayOrderId = '',
    this.razorpayKeyId = '',
    this.expectedDuration = '',
    this.note = '',
    this.transactionId,
    this.paymentId,
    this.salonName = '',
    this.salonTagline = 'Welcome to Salon',
  });

  static int? _readOptionalInt(dynamic value) {
    if (value == null || value is bool) return null;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString().trim());
  }

  static String _readString(dynamic value, {String fallback = ''}) {
    if (value == null || value is bool) return fallback;
    final text = value.toString().trim();
    return text.isEmpty ? fallback : text;
  }

  /// Parses the backend `token_data` JSON map into a [TokenBookingDto].
  factory TokenBookingDto.fromJson(
    Map<String, dynamic> json, {
    String? fallbackSalonName,
    String? fallbackSalonTagline,
    String? fallbackPaymentRef,
  }) {
    final txId = _readOptionalInt(json['transaction_id']);
    final payId = _readOptionalInt(json['payment_id']);
    final orderObj = json['razorpay_order'] is Map<String, dynamic>
        ? json['razorpay_order'] as Map<String, dynamic>
        : null;
    final resolvedRef = _readString(
      json['razorpay_payment_id'],
      fallback: fallbackPaymentRef ??
          (txId != null ? 'TXN-$txId' : 'pay_test123456'),
    );
    final resolvedOrderId = _readString(
      json['razorpay_order_id'] ?? json['order_id'] ?? orderObj?['id'],
    );
    final resolvedKeyId = _readString(json['razorpay_key_id']);
    final rawAmount = json['total_paid_amount'] ??
        json['total`_paid_amount'] ??
        json['amount'] ??
        orderObj?['amount'];
    final parsedAmount = (rawAmount is num)
        ? rawAmount.toDouble()
        : (double.tryParse((rawAmount ?? '').toString()) ?? 0.0);

    final rawExpectedDuration = json['expected_duration'];
    final parsedExpectedDuration = switch (rawExpectedDuration) {
      null || bool _ => '',
      num n => n > 0 ? '${n.toInt()} mins' : '',
      _ => () {
          final text = rawExpectedDuration.toString().trim();
          final numericOnly = int.tryParse(text);
          if (numericOnly != null) {
            return numericOnly > 0 ? '$numericOnly mins' : '';
          }
          return text;
        }(),
    };

    final parsedQueuId = _readOptionalInt(
          json['queu_id'] ?? json['que_id'] ?? json['queue_id'] ?? json['id'],
        ) ??
        0;
    final parsedQueuNumber = _readString(
      json['queu_number'] ??
          json['token_number'] ??
          json['queue_number'] ??
          json['que_number'],
      fallback: '001',
    );

    return TokenBookingDto(
      profileId: _readOptionalInt(json['profile_id']) ?? 0,
      profileName: _readString(json['profile_name'], fallback: 'Walk-in Desk'),
      queuId: parsedQueuId,
      queuNumber: parsedQueuNumber,
      visitorName: _readString(json['visitor_name']),
      contact: _readString(json['contact']),
      age: _readOptionalInt(json['age']) ?? 25,
      gender: _readString(json['gender'], fallback: 'male'),
      dateDisplay: _readString(json['date']),
      location: _readString(json['location']),
      emergencyContact: _readString(json['emergency_contact']),
      paymentStatus: _readString(json['payment_status'], fallback: 'paid'),
      totalPaidAmount: parsedAmount,
      razorpayPaymentId: resolvedRef,
      razorpayOrderId: resolvedOrderId,
      razorpayKeyId: resolvedKeyId,
      expectedDuration: parsedExpectedDuration,
      note: _readString(json['note']),
      transactionId: txId,
      paymentId: payId,
      salonName: _readString(
        json['salon_name'],
        fallback: fallbackSalonName ?? 'QKaro Salon',
      ),
      salonTagline: _readString(
        json['salon_tagline'],
        fallback: fallbackSalonTagline ?? 'Welcome to Salon',
      ),
    );
  }

  /// Salon profile ID.
  final int profileId;

  /// Assigned stylist / specialist / profile name.
  final String profileName;

  /// Queue entry ID (`queu_id`).
  final int queuId;

  /// Display token number (`queu_number`).
  final String queuNumber;

  /// Customer name (`visitor_name`).
  final String visitorName;

  /// Customer contact (`contact`).
  final String contact;

  /// Customer age (`age`).
  final int age;

  /// Customer gender (`gender`).
  final String gender;

  /// Formatted time/date string (`date`).
  final String dateDisplay;

  /// Salon address (`location`).
  final String location;

  /// Emergency phone (`emergency_contact`).
  final String emergencyContact;

  /// Payment status (`payment_status`).
  final String paymentStatus;

  /// Paid amount (`total_paid_amount`).
  final double totalPaidAmount;

  /// Razorpay or transaction reference.
  final String razorpayPaymentId;

  /// Server-generated Razorpay order ID (`order_...`).
  final String razorpayOrderId;

  /// Server-returned Razorpay key ID (`rzp_...`).
  final String razorpayKeyId;

  /// Expected turn time / duration returned by backend (`expected_duration`).
  final String expectedDuration;

  /// Customer booking note returned by backend.
  final String note;

  /// Transaction ID (`transaction_id`).
  final int? transactionId;

  /// Payment ID (`payment_id`).
  final int? paymentId;

  /// Display salon name preserved alongside `token_data` for local restoration.
  final String salonName;

  /// Display salon tagline preserved alongside `token_data` for local restoration.
  final String salonTagline;

  /// Serializes this DTO into a JSON map for local persistence.
  Map<String, dynamic> toJson() => <String, dynamic>{
        'profile_id': profileId,
        'profile_name': profileName,
        'queu_id': queuId,
        'queu_number': queuNumber,
        'visitor_name': visitorName,
        'contact': contact,
        'age': age,
        'gender': gender,
        'date': dateDisplay,
        'location': location,
        'emergency_contact': emergencyContact,
        'payment_status': paymentStatus,
        'total_paid_amount': totalPaidAmount,
        'razorpay_payment_id': razorpayPaymentId,
        'razorpay_order_id': razorpayOrderId,
        'razorpay_key_id': razorpayKeyId,
        'expected_duration': expectedDuration,
        'note': note,
        'transaction_id': transactionId,
        'payment_id': paymentId,
        'salon_name': salonName,
        'salon_tagline': salonTagline,
      };

  /// Converts this DTO into an immutable [TokenBooking] domain model.
  TokenBooking toDomain() {
    final resolvedGender = Gender.values.firstWhere(
      (g) => g.apiValue == gender.toLowerCase(),
      orElse: () => Gender.male,
    );
    return TokenBooking(
      queuId: queuId,
      queuNumber: queuNumber,
      profileId: profileId,
      profileName: profileName,
      salonName: salonName,
      salonTagline: salonTagline,
      salonLocation: location,
      emergencyContact: emergencyContact,
      customer: CustomerDetails(
        fullName: visitorName,
        mobileNumber: contact,
        gender: resolvedGender,
        age: age,
        note: note,
      ),
      bookedDateDisplay: dateDisplay,
      paymentStatus: paymentStatus,
      totalPaidAmount: totalPaidAmount,
      paymentReference: razorpayPaymentId,
      razorpayOrderId: razorpayOrderId,
      razorpayKeyId: razorpayKeyId,
      expectedDuration: expectedDuration,
      transactionId: transactionId,
      paymentId: paymentId,
      status: TokenState.waiting,
    );
  }
}
