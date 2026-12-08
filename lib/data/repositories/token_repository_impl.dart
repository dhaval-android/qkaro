import '../../core/config/app_config.dart';
import '../../core/error/app_exception.dart';
import '../../core/error/result.dart';
import '../../core/notifications/fcm_notification_service.dart';
import '../../core/storage/local_storage_service.dart';
import '../../domain/models/customer_details.dart';
import '../../domain/models/live_queue_status.dart';
import '../../domain/models/salon.dart';
import '../../domain/models/salon_service.dart';
import '../../domain/models/token_booking.dart';
import '../../domain/repositories/token_repository.dart';
import '../models/live_queue_dto.dart';
import '../models/token_booking_dto.dart';
import '../services/mock_salon_data_service.dart';
import '../services/token_api_service.dart';

/// Concrete [TokenRepository] delegating to [TokenApiService] or [MockSalonDataService].
class TokenRepositoryImpl implements TokenRepository {
  /// Creates a [TokenRepositoryImpl].
  const TokenRepositoryImpl({
    required this._apiService,
    required this._mockService,
    required this._storageService,
    this.fcmTokenProvider,
  });

  final TokenApiService _apiService;
  final MockSalonDataService _mockService;
  final LocalStorageService _storageService;

  /// Optional FCM token provider used to attach `device_token` on bookings.
  final FcmTokenProvider? fcmTokenProvider;

  @override
  Future<Result<TokenBooking>> bookTokenWithPayment({
    required Salon salon,
    required CustomerDetails customer,
    List<SalonService> selectedServices = const <SalonService>[],
    String? razorpayPaymentId,
    String? paymentMethodName,
  }) async {
    final paymentRef = razorpayPaymentId ?? AppConfig.dummyRazorpayPaymentId;
    final method = paymentMethodName ?? AppConfig.defaultPaymentMethodName;

    try {
      final deviceToken = AppConfig.useMockData
          ? ''
          : ((await fcmTokenProvider?.getDeviceToken()) ?? '').trim();
      final TokenBookingDto dto;
      if (AppConfig.useMockData) {
        dto = await _mockService.createMockToken(
          salon: salon,
          customer: customer,
          selectedServices: selectedServices,
          razorpayPaymentId: paymentRef,
        );
      } else {
        final request = BookTokenWithPaymentRequestDto(
          profileId: salon.profileId,
          salonUserId: salon.salonUserId,
          customer: customer,
          selectedServices: selectedServices,
          advanceAmount: salon.advanceAmount,
          taxAmount: salon.taxAmount,
          platformFee: salon.platformFee,
          totalAmount: salon.totalAmount,
          razorpayPaymentId: paymentRef,
          paymentMethodName: method,
          deviceToken: deviceToken,
          minimumDuration: salon.minimumDuration,
        );
        dto = await _apiService.bookTokenWithPayment(
          request,
          salonName: salon.name,
          salonTagline: salon.tagline,
        );
      }

      // Only persist immediately in mock mode or when the server confirms a
      // booking directly without issuing a pending Razorpay order.
      final shouldPersistImmediately = AppConfig.useMockData ||
          (dto.razorpayOrderId.isEmpty &&
              (dto.paymentStatus.toLowerCase().trim() != 'pending' ||
                  salon.totalAmount <= 0));
      if (shouldPersistImmediately) {
        await _storageService.saveActiveTokenJson(dto.toJson());
      }
      return Success<TokenBooking>(dto.toDomain());
    } on AppException catch (error) {
      return Failure<TokenBooking>(error);
    } catch (error) {
      return Failure<TokenBooking>(
        NetworkException('Failed to book walk-in token.', cause: error),
      );
    }
  }

  @override
  Future<Result<({TokenBooking booking, String message})>> updatePaymentStatus({
    required TokenBooking booking,
    required String razorpayOrderId,
    required String razorpayPaymentId,
    required String razorpaySignature,
    required String status,
  }) async {
    try {
      final ({TokenBookingDto dto, String message}) outcome;
      if (AppConfig.useMockData) {
        outcome = await _mockService.updateMockPaymentStatus(
          booking: booking,
          razorpayOrderId: razorpayOrderId,
          razorpayPaymentId: razorpayPaymentId,
          status: status,
        );
      } else {
        outcome = await _apiService.updatePaymentStatus(
          booking: booking,
          razorpayOrderId: razorpayOrderId,
          razorpayPaymentId: razorpayPaymentId,
          razorpaySignature: razorpaySignature,
          status: status,
        );
      }

      final confirmedStatus = outcome.dto.paymentStatus.toLowerCase().trim();
      if (status.toLowerCase().trim() == 'success' &&
          confirmedStatus != 'failed' &&
          confirmedStatus != 'fail' &&
          confirmedStatus != 'cancelled') {
        await _storageService.saveActiveTokenJson(outcome.dto.toJson());
      }
      return Success<({TokenBooking booking, String message})>((
        booking: outcome.dto.toDomain(),
        message: outcome.message,
      ));
    } on AppException catch (error) {
      return Failure<({TokenBooking booking, String message})>(error);
    } catch (error) {
      return Failure<({TokenBooking booking, String message})>(
        NetworkException('Failed to update payment status.', cause: error),
      );
    }
  }

  @override
  Future<TokenBooking?> getCachedActiveToken() async {
    final json = await _storageService.readActiveTokenJson();
    final savedQueId = await _storageService.readSavedQueId();
    final savedTokenNumber = await _storageService.readSavedTokenNumber();
    final savedProfileId = await _storageService.readSavedTokenProfileId();

    if (json != null) {
      try {
        final merged = Map<String, dynamic>.from(json);
        if ((merged['queu_id'] == null ||
                (merged['queu_id'] is num &&
                    (merged['queu_id'] as num).toInt() <= 0)) &&
            savedQueId != null &&
            savedQueId > 0) {
          merged['queu_id'] = savedQueId;
        }
        if ((merged['queu_number'] ?? '').toString().trim().isEmpty &&
            savedTokenNumber != null &&
            savedTokenNumber.isNotEmpty) {
          merged['queu_number'] = savedTokenNumber;
        }
        if ((merged['profile_id'] == null ||
                (merged['profile_id'] is num &&
                    (merged['profile_id'] as num).toInt() <= 0)) &&
            savedProfileId != null &&
            savedProfileId > 0) {
          merged['profile_id'] = savedProfileId;
        }
        return TokenBookingDto.fromJson(merged).toDomain();
      } catch (_) {
        // Fall through to saved IDs below.
      }
    }

    if ((savedQueId == null || savedQueId <= 0) &&
        (savedTokenNumber == null || savedTokenNumber.isEmpty)) {
      return null;
    }

    return TokenBooking(
      queuId: savedQueId ?? 0,
      queuNumber: savedTokenNumber ?? '001',
      profileId: savedProfileId ?? 0,
      profileName: 'Walk-in Desk',
      salonName: 'QKaro Salon',
      salonTagline: 'Welcome to Salon',
      salonLocation: '',
      emergencyContact: '',
      customer: const CustomerDetails(
        fullName: '',
        mobileNumber: '',
        gender: Gender.male,
        age: 25,
      ),
      bookedDateDisplay: '',
      paymentStatus: 'paid',
      totalPaidAmount: 0,
      paymentReference: '',
    );
  }

  @override
  Future<Result<LiveQueueStatus>> getLiveQueueStatus({
    required Salon salon,
    TokenBooking? activeBooking,
  }) async {
    try {
      final rawEntries = AppConfig.useMockData
          ? await _mockService.getLiveStatusEntries()
          : await _apiService.fetchLiveQueueEntries(
              profileId: salon.profileId,
              salonUserId: salon.salonUserId,
              sequenceNo: salon.sequenceNo,
            );

      final resolvedActive = activeBooking ?? await getCachedActiveToken();
      final status = LiveQueueMapper.fromDtoList(
        rawEntries: rawEntries,
        salon: salon,
        activeBooking: resolvedActive,
      );
      return Success<LiveQueueStatus>(status);
    } on AppException catch (error) {
      return Failure<LiveQueueStatus>(error);
    } catch (error) {
      return Failure<LiveQueueStatus>(
        NetworkException('Failed to refresh live queue status.', cause: error),
      );
    }
  }
}
