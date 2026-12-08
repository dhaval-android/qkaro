import '../../core/error/app_exception.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_endpoints.dart';
import '../../domain/models/token_booking.dart';
import '../models/live_queue_dto.dart';
import '../models/token_booking_dto.dart';

/// Stateless JSON-RPC API service wrapping token booking and live queue endpoints.
class TokenApiService {
  /// Creates a [TokenApiService] backed by [this._apiClient].
  const TokenApiService({required this._apiClient});

  final ApiClient _apiClient;

  /// Calls `POST /api/qkaro/salon/book_token` (free walk-in booking without
  /// upfront payment) and returns parsed [TokenBookingDto].
  Future<TokenBookingDto> bookToken(
    BookTokenRequestDto request, {
    required String salonName,
    required String salonTagline,
  }) async {
    final response = await _apiClient.postJsonRpc(
      ApiEndpoints.bookToken,
      params: request.toParams(),
    );

    final rawTokenData = response['token_data'];
    _validateBookingPayload(response, rawTokenData);
    final tokenData = rawTokenData is Map<String, dynamic>
        ? rawTokenData
        : response;
    return TokenBookingDto.fromJson(
      tokenData,
      fallbackSalonName: salonName,
      fallbackSalonTagline: salonTagline,
      fallbackPaymentRef: 'WALKIN-FREE',
    );
  }

  /// Calls `POST /api/qkaro/salon/book_token/with/payment` and returns [TokenBookingDto].
  Future<TokenBookingDto> bookTokenWithPayment(
    BookTokenWithPaymentRequestDto request, {
    required String salonName,
    required String salonTagline,
  }) async {
    final response = await _apiClient.postJsonRpc(
      ApiEndpoints.bookTokenWithPayment,
      params: request.toParams(),
    );

    final rawTokenData = response['token_data'];
    _validateBookingPayload(response, rawTokenData);

    final tokenMap = rawTokenData is Map<String, dynamic>
        ? <String, dynamic>{...response, ...rawTokenData}
        : Map<String, dynamic>.from(response);

    // Preserve top-level order_id / key_id when token_data omits them.
    final nestedOrder = tokenMap['razorpay_order'] is Map<String, dynamic>
        ? tokenMap['razorpay_order'] as Map<String, dynamic>
        : null;
    final currentOrderId = (tokenMap['razorpay_order_id'] ??
            tokenMap['order_id'] ??
            nestedOrder?['id'] ??
            '')
        .toString()
        .trim();
    if (currentOrderId.isEmpty) {
      final topOrderId =
          (response['razorpay_order_id'] ?? response['order_id'] ?? '')
              .toString()
              .trim();
      if (topOrderId.isNotEmpty) {
        tokenMap['razorpay_order_id'] = topOrderId;
      }
    }

    return TokenBookingDto.fromJson(
      tokenMap,
      fallbackSalonName: salonName,
      fallbackSalonTagline: salonTagline,
      fallbackPaymentRef: request.razorpayPaymentId,
    );
  }

  /// Ensures fail/closed booking responses throw an [AppException] carrying the
  /// exact server message even when HTTP 200 omits `token_data`.
  void _validateBookingPayload(
    Map<String, dynamic> response,
    dynamic rawTokenData,
  ) {
    final tokenMap =
        rawTokenData is Map<String, dynamic> ? rawTokenData : null;
    final nestedStatus = (tokenMap?['result'] ?? tokenMap?['status'])
        ?.toString()
        .toLowerCase()
        .trim();
    const explicitFailures = <String>{
      'fail',
      'failed',
      'unsuccess',
      'error',
      'false',
      'rejected',
      'closed',
    };
    final hasNestedFailure =
        nestedStatus != null && explicitFailures.contains(nestedStatus);

    final serverMessage = (tokenMap?['message'] ??
            tokenMap?['msg'] ??
            tokenMap?['error'] ??
            response['message'] ??
            response['msg'] ??
            response['error'] ??
            '')
        .toString()
        .trim();

    if (hasNestedFailure) {
      throw ValidationException(
        serverMessage.isNotEmpty
            ? serverMessage
            : 'Unable to book token right now.',
        code: 'BOOKING_REJECTED',
      );
    }

    final mergedQueuId = tokenMap?['queu_id'] ??
        tokenMap?['que_id'] ??
        tokenMap?['queue_id'] ??
        response['queu_id'] ??
        response['que_id'] ??
        response['queue_id'];
    final hasOrder = tokenMap?['razorpay_order_id'] != null ||
        tokenMap?['order_id'] != null ||
        tokenMap?['razorpay_order'] != null ||
        response['razorpay_order_id'] != null ||
        response['order_id'] != null;

    if (tokenMap == null && mergedQueuId == null && !hasOrder) {
      if (serverMessage.isNotEmpty) {
        throw ValidationException(serverMessage, code: 'BOOKING_REJECTED');
      }
      throw const FormatException('Missing token_data in booking response.');
    }

    final parsedQueuId = switch (mergedQueuId) {
      num n => n.toInt(),
      String s => int.tryParse(s.trim()) ?? 0,
      _ => 0,
    };
    if (tokenMap != null && parsedQueuId <= 0 && !hasOrder && serverMessage.isNotEmpty) {
      throw ValidationException(serverMessage, code: 'BOOKING_REJECTED');
    }
  }

  /// Calls `POST /api/qkaro/salon/book_token/payment_status` to finalize or
  /// fail a Razorpay-backed token booking.
  Future<({TokenBookingDto dto, String message})> updatePaymentStatus({
    required TokenBooking booking,
    required String razorpayOrderId,
    required String razorpayPaymentId,
    required String razorpaySignature,
    required String status,
  }) async {
    final response = await _apiClient.postJsonRpc(
      ApiEndpoints.bookTokenPaymentStatus,
      method: 'call',
      params: <String, dynamic>{
        'queu_id': booking.queuId,
        'razorpay_order_id': razorpayOrderId,
        'razorpay_payment_id': razorpayPaymentId,
        'razorpay_signature': razorpaySignature,
        'status': status,
      },
    );

    final message = (response['message'] as String?)?.trim().isNotEmpty == true
        ? (response['message'] as String).trim()
        : (status.toLowerCase().trim() == 'success'
            ? 'Payment verified successfully.'
            : 'Payment status updated.');

    final rawTokenData = response['token_data'];
    final tokenMap = <String, dynamic>{
      'profile_id': booking.profileId,
      'profile_name': booking.profileName,
      'queu_id': booking.queuId,
      'queu_number': booking.queuNumber,
      'visitor_name': booking.customer.fullName,
      'contact': booking.customer.mobileNumber,
      'age': booking.customer.age,
      'gender': booking.customer.gender.apiValue,
      'date': booking.bookedDateDisplay,
      if (booking.expectedDuration.isNotEmpty)
        'expected_duration': booking.expectedDuration,
      'location': booking.salonLocation,
      'emergency_contact': booking.emergencyContact,
      'payment_status':
          status.toLowerCase().trim() == 'success' ? 'paid' : 'failed',
      'total_paid_amount': booking.totalPaidAmount,
      'razorpay_payment_id': razorpayPaymentId.trim().isNotEmpty
          ? razorpayPaymentId.trim()
          : booking.paymentReference,
      'razorpay_order_id': razorpayOrderId.trim().isNotEmpty
          ? razorpayOrderId.trim()
          : booking.razorpayOrderId,
      'transaction_id': booking.transactionId,
      'payment_id': booking.paymentId,
      'salon_name': booking.salonName,
      'salon_tagline': booking.salonTagline,
    };
    if (rawTokenData is Map<String, dynamic>) {
      for (final entry in rawTokenData.entries) {
        final value = entry.value;
        if (value == null || value is bool) continue;
        if (value is String && value.trim().isEmpty) continue;
        if ((entry.key == 'queu_id' ||
                entry.key == 'que_id' ||
                entry.key == 'queue_id' ||
                entry.key == 'profile_id') &&
            value is num &&
            value.toInt() <= 0) {
          continue;
        }
        tokenMap[entry.key] = value;
      }
    }

    final dto = TokenBookingDto.fromJson(
      tokenMap,
      fallbackSalonName: booking.salonName,
      fallbackSalonTagline: booking.salonTagline,
      fallbackPaymentRef: razorpayPaymentId.trim().isNotEmpty
          ? razorpayPaymentId.trim()
          : booking.paymentReference,
    );
    return (dto: dto, message: message);
  }

  /// Calls `POST /api/qkaro/salon/live_status` and returns parsed queue entries.
  Future<List<QueueEntryDto>> fetchLiveQueueEntries({
    required int profileId,
    String salonUserId = '',
    String sequenceNo = '',
  }) async {
    final response = await _apiClient.postJsonRpc(
      ApiEndpoints.liveQueueStatus,
      params: <String, dynamic>{
        'profile_id': profileId,
        if (salonUserId.trim().isNotEmpty) 'salon_user_id': salonUserId.trim(),
        if (sequenceNo.trim().isNotEmpty) 'sequence_no': sequenceNo.trim(),
      },
    );

    final rawList = response['live_status_data'];
    if (rawList is! List<dynamic>) {
      return const <QueueEntryDto>[];
    }
    return rawList
        .whereType<Map<String, dynamic>>()
        .map(QueueEntryDto.fromJson)
        .toList();
  }
}
