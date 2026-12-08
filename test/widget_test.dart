import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:qkaro_salon/app.dart';
import 'package:qkaro_salon/core/di/providers.dart';
import 'package:qkaro_salon/core/error/app_exception.dart';
import 'package:qkaro_salon/core/error/result.dart';
import 'package:qkaro_salon/core/notifications/fcm_notification_service.dart';
import 'package:qkaro_salon/core/payment/razorpay_checkout_service.dart';
import 'package:qkaro_salon/core/storage/local_storage_service.dart';
import 'package:qkaro_salon/core/utils/formatters.dart';
import 'package:qkaro_salon/core/utils/validators.dart';
import 'package:qkaro_salon/data/models/live_queue_dto.dart';
import 'package:qkaro_salon/data/models/partner_owner_dto.dart';
import 'package:qkaro_salon/data/models/salon_dto.dart';
import 'package:qkaro_salon/data/models/salon_service_dto.dart';
import 'package:qkaro_salon/data/models/token_booking_dto.dart';
import 'package:qkaro_salon/data/services/mock_partner_data_service.dart';
import 'package:qkaro_salon/data/services/mock_salon_data_service.dart';
import 'package:qkaro_salon/domain/models/customer_details.dart';
import 'package:qkaro_salon/domain/models/live_queue_status.dart';
import 'package:qkaro_salon/domain/models/partner_owner.dart';
import 'package:qkaro_salon/domain/models/salon.dart';
import 'package:qkaro_salon/domain/models/salon_service.dart';
import 'package:qkaro_salon/domain/models/token_booking.dart';
import 'package:qkaro_salon/domain/repositories/partner_repository.dart';
import 'package:qkaro_salon/domain/repositories/salon_repository.dart';
import 'package:qkaro_salon/domain/repositories/token_repository.dart';
import 'package:qkaro_salon/ui/core/widgets/qkaro_brand_logo.dart';
import 'package:qkaro_salon/ui/core/widgets/salon_image.dart';
import 'package:qkaro_salon/ui/features/salon_detail/views/salon_detail_screen.dart';
import 'package:qkaro_salon/ui/features/splash/views/splash_screen.dart';

/// Test repository backed by [MockSalonDataService] and [LocalStorageService].
class _FakeSalonRepository implements SalonRepository {
  _FakeSalonRepository(this._mock, this._storage);

  final MockSalonDataService _mock;
  final LocalStorageService _storage;
  int _sessionGeneration = 0;

  @override
  Future<Result<List<SalonSearchResult>>> searchSalons(
    String query, {
    int page = 1,
    int limit = 10,
  }) async {
    final dtos = await _mock.searchSalons(query, page: page, limit: limit);
    return Success<List<SalonSearchResult>>(
      dtos.map((d) => d.toDomain()).toList(),
    );
  }

  @override
  Future<Result<Salon>> fetchSalonAbout({
    int? profileId,
    String salonUserId = '',
    String sequenceNo = '',
    String name = '',
  }) async {
    final requestGeneration = _sessionGeneration;
    final parsed = Formatters.parseQrPayload(sequenceNo);
    final lookup = parsed.sequenceNo.isNotEmpty
        ? parsed.sequenceNo
        : (salonUserId.isNotEmpty
            ? salonUserId
            : (parsed.salonUserId.isNotEmpty
                ? parsed.salonUserId
                : (profileId ?? parsed.profileId ?? '').toString()));
    final dto = await _mock.findSalonAbout(lookup);
    if (dto == null) {
      throw StateError('Unknown test salon $lookup');
    }
    if (requestGeneration == _sessionGeneration) {
      final previous = await _storage.readSalonJson();
      if (previous != null && (previous['profile_id'] as num?)?.toInt() != dto.profileId) {
        await _storage.clearSalonServices();
        await _storage.clearActiveToken();
      }
      await _storage.saveSalonJson(dto.toJson());
    }
    return Success<Salon>(dto.toDomain());
  }

  @override
  Future<Salon?> getCachedSalon() async {
    final json = await _storage.readSalonJson();
    return json == null ? null : SalonDto.fromJson(json).toDomain();
  }

  @override
  Future<List<SalonService>> getCachedSalonServices({
    required int profileId,
    String salonUserId = '',
    String sequenceNo = '',
  }) async {
    final stored = await _storage.readSalonServicesJson();
    if (stored == null) return const <SalonService>[];
    if ((stored['profile_id'] as num?)?.toInt() != profileId) {
      return const <SalonService>[];
    }
    final raw = stored['services'];
    if (raw is! List) return const <SalonService>[];
    return raw
        .whereType<Map<String, dynamic>>()
        .map((e) => SalonServiceDto.fromJson(e).toDomain())
        .toList();
  }

  @override
  Future<Result<List<SalonService>>> getSalonServices({
    required int profileId,
    String salonUserId = '',
    String sequenceNo = '',
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh) {
      final cached = await getCachedSalonServices(
        profileId: profileId,
        salonUserId: salonUserId,
        sequenceNo: sequenceNo,
      );
      if (cached.isNotEmpty) {
        return Success<List<SalonService>>(cached);
      }
    }
    final dtos = await _mock.getServices();
    await _storage.saveSalonServicesJson(
      profileId: profileId,
      salonUserId: salonUserId,
      sequenceNo: sequenceNo,
      services: dtos.map((d) => d.toJson()).toList(),
    );
    return Success<List<SalonService>>(dtos.map((d) => d.toDomain()).toList());
  }

  @override
  Future<void> clearSavedSalon() async {
    _sessionGeneration++;
    await _storage.clearAll();
  }
}

/// Test token repository backed by [MockSalonDataService] and [LocalStorageService].
class _FakeTokenRepository implements TokenRepository {
  _FakeTokenRepository(this._mock, this._storage);

  final MockSalonDataService _mock;
  final LocalStorageService _storage;

  @override
  Future<Result<TokenBooking>> bookTokenWithPayment({
    required Salon salon,
    required CustomerDetails customer,
    List<SalonService> selectedServices = const <SalonService>[],
    String? razorpayPaymentId,
    String? paymentMethodName,
  }) async {
    final dto = await _mock.createMockToken(
      salon: salon,
      customer: customer,
      razorpayPaymentId: razorpayPaymentId ?? 'pay_test123456',
    );
    if (salon.totalAmount <= 0 || dto.razorpayOrderId.isEmpty) {
      await _storage.saveActiveTokenJson(dto.toJson());
    }
    return Success<TokenBooking>(dto.toDomain());
  }

  @override
  Future<Result<({TokenBooking booking, String message})>> updatePaymentStatus({
    required TokenBooking booking,
    required String razorpayOrderId,
    required String razorpayPaymentId,
    required String razorpaySignature,
    required String status,
  }) async {
    final res = await _mock.updateMockPaymentStatus(
      booking: booking,
      razorpayOrderId: razorpayOrderId,
      razorpayPaymentId: razorpayPaymentId,
      status: status,
    );
    if (status.toLowerCase().trim() == 'success') {
      await _storage.saveActiveTokenJson(res.dto.toJson());
    }
    return Success<({TokenBooking booking, String message})>((
      booking: res.dto.toDomain(),
      message: res.message,
    ));
  }

  @override
  Future<TokenBooking?> getCachedActiveToken() async {
    final json = await _storage.readActiveTokenJson();
    return json == null ? null : TokenBookingDto.fromJson(json).toDomain();
  }

  @override
  Future<Result<LiveQueueStatus>> getLiveQueueStatus({
    required Salon salon,
    TokenBooking? activeBooking,
  }) async {
    final entries = await _mock.getLiveStatusEntries();
    final resolvedActive = activeBooking ?? await getCachedActiveToken();
    return Success<LiveQueueStatus>(
      LiveQueueMapper.fromDtoList(
        rawEntries: entries,
        salon: salon,
        activeBooking: resolvedActive,
      ),
    );
  }
}

/// Test partner repository backed by [MockPartnerDataService] and [LocalStorageService].
class _FakePartnerRepository implements PartnerRepository {
  _FakePartnerRepository(this._mock, this._storage);

  final MockPartnerDataService _mock;
  final LocalStorageService _storage;

  @override
  Future<Result<PartnerAccount>> loginOwner({
    required String usernameOrMobile,
    required String password,
    required bool keepRegistered,
  }) async {
    try {
      final dto = await _mock.login(
        usernameOrMobile: usernameOrMobile,
        password: password,
      );
      if (keepRegistered) {
        await _storage.savePartnerOwnerJson(dto.toJson());
      } else {
        await _storage.clearPartnerOwner();
      }
      return Success<PartnerAccount>(dto.toDomain());
    } on AppException catch (error) {
      return Failure<PartnerAccount>(error);
    }
  }

  @override
  Future<Result<void>> checkUsernameAvailable(String username) async {
    try {
      await _mock.checkUsernameAvailable(username);
      return const Success<void>(null);
    } on AppException catch (error) {
      return Failure<void>(error);
    }
  }

  @override
  Future<Result<PartnerAccount>> registerSalon({
    required PartnerRegistrationRequest request,
  }) async {
    try {
      final dto = await _mock.registerSalon(request);
      await _storage.savePartnerOwnerJson(dto.toJson());
      return Success<PartnerAccount>(dto.toDomain());
    } on AppException catch (error) {
      return Failure<PartnerAccount>(error);
    }
  }

  @override
  Future<Result<QueueEntry>> createOwnerToken({
    required PartnerAccount account,
    required CustomerDetails customer,
    List<SalonService> selectedServices = const <SalonService>[],
  }) async {
    try {
      final dto = await _mock.createOwnerToken(customer);
      return Success<QueueEntry>(
        dto.toDomain(
          index: 0,
          isCurrentUser: false,
          estimatedMinutesPerClient: 10,
        ),
      );
    } on AppException catch (error) {
      return Failure<QueueEntry>(error);
    }
  }

  @override
  Future<Result<PartnerDashboardStats>> getDashboardStats(
    PartnerAccount account,
  ) async {
    final dto = await _mock.getDashboardStats();
    return Success<PartnerDashboardStats>(dto.toDomain());
  }

  @override
  Future<Result<List<SalonService>>> getPartnerServices(
    PartnerAccount account,
  ) async {
    final dtos = await _mock.getServices();
    return Success<List<SalonService>>(dtos.map((d) => d.toDomain()).toList());
  }

  @override
  Future<Result<SalonService>> createPartnerService({
    required PartnerAccount account,
    required String name,
    required String description,
    required String iconKey,
    double price = 0.0,
    int approxTime = 30,
    int sequence = 10,
    bool isActive = true,
  }) async {
    final dto = await _mock.createService(
      name: name,
      description: description,
      iconKey: iconKey,
      price: price,
      approxTime: approxTime,
      sequence: sequence,
      isActive: isActive,
    );
    return Success<SalonService>(dto.toDomain());
  }

  @override
  Future<Result<SalonService>> updatePartnerService({
    required PartnerAccount account,
    required SalonService service,
  }) async {
    final dto = await _mock.updateService(service);
    return Success<SalonService>(dto.toDomain());
  }

  @override
  Future<Result<void>> deletePartnerService({
    required PartnerAccount account,
    required String serviceId,
  }) async {
    await _mock.deleteService(serviceId);
    return const Success<void>(null);
  }

  @override
  Future<Result<PartnerAccount>> updateSalonDetails(PartnerAccount account) async {
    final dto = await _mock.updateSalonDetails(account);
    await _storage.savePartnerOwnerJson(dto.toJson());
    return Success<PartnerAccount>(dto.toDomain());
  }

  @override
  Future<Result<({PartnerAccount account, String message})>> setSalonOpenClose({
    required PartnerAccount account,
    required bool isOpen,
  }) async {
    final res = await _mock.setSalonOpenClose(isOpen: isOpen);
    final updated = account.copyWith(
      isOpen: res.isOpen,
      manualOpenOverride: res.isOpen,
    );
    await _storage.savePartnerOwnerJson(
      PartnerAccountDto.fromDomain(updated).toJson(),
    );
    return Success<({PartnerAccount account, String message})>((
      account: updated,
      message: res.message,
    ));
  }

  @override
  Future<Result<void>> changePassword({
    required PartnerAccount account,
    required String oldPassword,
    required String newPassword,
    required String confirmPassword,
  }) async {
    try {
      await _mock.changePassword(
        oldPassword: oldPassword,
        newPassword: newPassword,
        confirmPassword: confirmPassword,
      );
      return const Success<void>(null);
    } on AppException catch (error) {
      return Failure<void>(error);
    }
  }

  @override
  Future<Result<PartnerAccount>> addGalleryImages({
    required PartnerAccount account,
    required List<PartnerGalleryImage> images,
  }) async {
    final dto = await _mock.addGalleryImages(images);
    await _storage.savePartnerOwnerJson(dto.toJson());
    return Success<PartnerAccount>(dto.toDomain());
  }

  @override
  Future<Result<PartnerBillingReport>> getBilling({
    required PartnerAccount account,
    BillingDateRange dateRange = BillingDateRange.today,
  }) async {
    final dto = await _mock.getBilling(dateRange: dateRange.apiValue);
    return Success<PartnerBillingReport>(dto.toDomain());
  }

  @override
  Future<Result<List<QueueEntry>>> getPartnerTokens(
    PartnerAccount account,
  ) async {
    final dtos = await _mock.getPartnerTokens();
    return Success<List<QueueEntry>>(
      dtos
          .asMap()
          .entries
          .map(
            (e) => e.value.toDomain(
              index: e.key,
              isCurrentUser: false,
              estimatedMinutesPerClient: 10,
            ),
          )
          .toList(),
    );
  }

  @override
  Future<Result<QueueEntry>> updateTokenStatus({
    required PartnerAccount account,
    required int queuId,
    required QueueTokenStatus status,
  }) async {
    final dto = await _mock.updateTokenStatus(queuId: queuId, status: status);
    return Success<QueueEntry>(
      dto.toDomain(
        index: 0,
        isCurrentUser: false,
        estimatedMinutesPerClient: 10,
      ),
    );
  }

  @override
  Future<PartnerAccount?> getCachedOwner() async {
    final json = await _storage.readPartnerOwnerJson();
    return json == null ? null : PartnerAccountDto.fromJson(json).toDomain();
  }

  @override
  Future<void> logoutOwner() => _storage.clearPartnerOwner();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Validators & QR Formatters', () {
    test('validates salon codes, 10-digit phones, age, and partner passwords', () {
      expect(Validators.salonCode(''), isNotNull);
      expect(Validators.salonCode('7'), isNull);
      expect(Validators.salonCode('maruti@gmail.com'), isNull);
      expect(Validators.salonCode('QK-00002'), isNull);

      expect(Validators.mobileNumber('12345'), isNotNull);
      expect(Validators.mobileNumber('98765 43210'), isNull);

      expect(Validators.age('0'), isNotNull);
      expect(Validators.age('30'), isNull);

      expect(Validators.strongPassword('weak'), isNotNull);
      expect(Validators.strongPassword('QKaro@2026'), isNull);
      expect(Validators.username('rajesh salon'), isNotNull);
      expect(Validators.username('1rajesh'), isNotNull);
      expect(Validators.username('rajesh@salon'), isNotNull);
      expect(Validators.username('rajesh_salon'), isNull);
      expect(Validators.otpCode('12345'), isNotNull);
      expect(Validators.otpCode('582490'), isNull);
    });

    test('parses JSON, URL, and plain QR payloads', () {
      final jsonParsed = Formatters.parseQrPayload(
        '{"sequence_no": "QK-00002", "name": "Luv - 2"}',
      );
      expect(jsonParsed.sequenceNo, 'QK-00002');
      expect(jsonParsed.name, 'Luv - 2');

      final urlParsed = Formatters.parseQrPayload(
        'https://qkaro.in/salon?sequence_no=QK-00001&name=Luv',
      );
      expect(urlParsed.sequenceNo, 'QK-00001');
      expect(urlParsed.name, 'Luv');

      final profileUrlParsed = Formatters.parseQrPayload(
        'https://qkaro.in/salon?profile_id=7&salon_user_id=maruti@gmail.com',
      );
      expect(profileUrlParsed.profileId, 7);
      expect(profileUrlParsed.salonUserId, 'maruti@gmail.com');

      final emailParsed = Formatters.parseQrPayload('maruti@gmail.com');
      expect(emailParsed.salonUserId, 'maruti@gmail.com');

      final numParsed = Formatters.parseQrPayload('14');
      expect(numParsed.profileId, 14);

      final plainParsed = Formatters.parseQrPayload('qk-00002');
      expect(plainParsed.sequenceNo, 'QK-00002');
      expect(plainParsed.name, '');

      final encodedQr = Formatters.buildSalonQrPayload(
        profileId: 9,
        salonUserId: 'rajar_salon',
        salonName: 'Rejar Salon',
      );
      final roundTrip = Formatters.parseQrPayload(encodedQr);
      expect(roundTrip.profileId, 9);
      expect(roundTrip.salonUserId, 'rajar_salon');
      expect(roundTrip.sequenceNo, '');
      expect(roundTrip.name, 'Rejar Salon');
    });
  });

  group('API DTO Parsing & Base64 Images', () {
    test('parses about_data, service_data, token_data, and live_status_data', () {
      final aboutDto = SalonDto.fromJson(<String, dynamic>{
        'profile_id': 2,
        'mobile_baner_image': false,
        'name': 'Maruti Salon',
        'reference no': 'QK-00002',
        'welcome_tag': 'Welcome to Salon',
        'experince': '5',
        'Performance': '99% Satisfaction',
        'emergency_phone': '+91 8200282067',
        'address': 'A- 203 , new ioc road , orange mall , chankheda',
        'city': 'Ahmedabad',
        'weekday_hours': '10:00 AM - 10:00 PM',
        'saturday_hours': '10:00 AM - 10:00 PM',
        'sunday_hours': '10:00 AM - 10:00 PM',
        'advance_amount': 10.0,
        'tax_amount': 1.0,
        'Platform_fee': 1.0,
        'total_amount': 12.0,
      });
      final salon = aboutDto.toDomain();
      expect(salon.profileId, 2);
      expect(salon.sequenceNo, 'QK-00002');
      expect(salon.imageUrl, '');
      expect(salon.totalAmount, 12.0);
      expect(salon.platformFee, 1.0);
      expect(salon.experienceYearsText, '5');
      expect(salon.city, 'Ahmedabad');

      final serviceDto = SalonServiceDto.fromJson(<String, dynamic>{
        'service_id': 7,
        'icon': 'fa-scissors',
        'name': 'Haircut & Styling',
        'description': 'Classic haircut with wash and styling.',
        'price': 350.0,
        'approx_time': 30,
        'sequence': 10,
        'is_active': true,
      });
      final domainService = serviceDto.toDomain();
      expect(domainService.id, '7');
      expect(domainService.iconKey, 'fa-scissors');
      expect(domainService.priceInr, 350.0);
      expect(domainService.durationMinutes, 30);
      expect(domainService.sequence, 10);
      expect(domainService.isActive, isTrue);

      final partnerDto = PartnerAccountDto.fromJson(<String, dynamic>{
        'token': '2884c701e0124445bc53ff0e02d72c57',
        'uid': 5,
        'profile_id': 14,
        'name': 'QKaro Luxury Salon',
        'mobile': '9876543210',
        'address': '123 MG Road, Ahmedabad',
        'bank_name': 'HDFC Bank',
        'bank_account_number': '123456789012',
        'ifsc_code': 'HDFC0001234',
        'salon_user_id': 'maruti@gmail.com',
      });
      final domainPartner = partnerDto.toDomain();
      expect(domainPartner.authToken, '2884c701e0124445bc53ff0e02d72c57');
      expect(domainPartner.profileId, 14);
      expect(domainPartner.bankName, 'HDFC Bank');
      expect(domainPartner.ifscCode, 'HDFC0001234');

      final tokenDto = TokenBookingDto.fromJson(<String, dynamic>{
        'profile_id': 1,
        'profile_name': 'Dr. Alex Morgan',
        'queu_id': 38,
        'queu_number': '001',
        'visitor_name': 'gopal',
        'contact': '333',
        'age': 30,
        'gender': 'male',
        'date': '09:35 AM',
        'location': 'Building A',
        'emergency_contact': '+1 800 123 4567',
        'payment_status': 'paid',
        'total_paid_amount': 10.0,
        'transaction_id': 27,
        'payment_id': 10,
      });
      final booking = tokenDto.toDomain();
      expect(booking.queuId, 38);
      expect(booking.queuNumber, '001');
      expect(booking.totalPaidAmount, 10.0);

      final liveStatus = LiveQueueMapper.fromDtoList(
        rawEntries: <QueueEntryDto>[
          QueueEntryDto.fromJson(<String, dynamic>{
            'queu_id': 33,
            'queu_number': '001',
            'name': 'gopal',
            'gender': 'male',
            'status': 'waiting',
          }),
          QueueEntryDto.fromJson(<String, dynamic>{
            'queu_id': 38,
            'queu_number': '002',
            'name': 'gopal',
            'gender': 'male',
            'status': 'waiting',
          }),
        ],
        salon: salon,
        activeBooking: booking,
      );
      expect(liveStatus.hasActiveUserToken, isTrue);
      expect(liveStatus.queuePosition, 2);
      expect(liveStatus.peopleAheadCount, 1);
    });

    test('decodes raw Base64 and data-URI images cleanly', () {
      const samplePngBase64 =
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=';

      final rawBytes = SalonImage.tryDecodeBase64('$samplePngBase64\n');
      expect(rawBytes, isNotNull);
      expect(rawBytes!.isNotEmpty, isTrue);

      final uriBytes = SalonImage.tryDecodeBase64(
        'data:image/png;base64,$samplePngBase64',
      );
      expect(uriBytes, isNotNull);
      expect(uriBytes, equals(rawBytes));

      expect(
        SalonImage.tryDecodeBase64('https://example.com/banner.png'),
        isNull,
      );
      expect(SalonImage.tryDecodeBase64('not-valid-base64!!!'), isNull);
    });
  });

  group('Customer & Partner End-to-End Flows', () {
    testWidgets('Full Customer walk-in booking flow & local caching work', (tester) async {
      GoogleFonts.config.allowRuntimeFetching = false;
      SharedPreferences.setMockInitialValues(<String, Object>{});
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final mockService = MockSalonDataService();
      final storage = LocalStorageService();
      String? capturedRazorpayKey;
      double? capturedAmount;
      String? capturedOrderId;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            salonRepositoryProvider.overrideWithValue(
              _FakeSalonRepository(mockService, storage),
            ),
            tokenRepositoryProvider.overrideWithValue(
              _FakeTokenRepository(mockService, storage),
            ),
            razorpayCheckoutServiceProvider.overrideWithValue(
              _FakeRazorpayGateway((
                keyId,
                amountInInr,
                salonName,
                description,
                customerName,
                customerPhone,
                orderId,
              ) async {
                capturedRazorpayKey = keyId;
                capturedAmount = amountInInr;
                capturedOrderId = orderId;
                return RazorpayCheckoutResult(
                  paymentId: 'pay_rzp_widget_123',
                  orderId: orderId,
                  signature: 'sig_widget_123',
                  paymentMethodName: 'Razorpay',
                );
              }),
            ),
          ],
          child: const QKaroSalonApp(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      // 0. Default Splash Screen appears first
      expect(find.text('Smart Walk-In Salon Queue'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 300));

      // 1. Custom Splash Screen (Customer & Owner choices)
      expect(find.text('Your salon, Just a Tap Away'), findsOneWidget);
      await tester.tap(find.text('Find a Salon'));
      await tester.pump(const Duration(milliseconds: 400));

      // 2. Scan QR / Search Salon Screen -> open bottom sheet & select salon
      expect(find.text('Scan Salon QR'), findsOneWidget);
      expect(
        find.text('Search salon by id, or name, or city'),
        findsOneWidget,
      );
      await tester.tap(find.byType(TextField));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      // Modal bottom sheet search flow
      expect(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text('Find a Salon'),
        ),
        findsOneWidget,
      );
      expect(find.text('Search salon by ID, name, or city'), findsOneWidget);
      await tester.enterText(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.byType(TextField),
        ),
        'Maruti',
      );
      await tester.tap(find.text('Search'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Maruti Salon'), findsOneWidget);

      await tester.tap(find.text('Maruti Salon'));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 400));

      // 3. Salon Detail Hub Screen (single banner share button, no duplicate banner card)
      expect(find.text('Maruti Salon'), findsOneWidget);
      expect(find.byTooltip('Share salon details'), findsOneWidget);
      expect(find.byIcon(Icons.share_outlined), findsOneWidget);
      expect(find.text('Share Salon & ID'), findsNothing);
      expect(find.text('Quick Actions'), findsOneWidget);
      expect(find.text('Change Salon'), findsOneWidget);

      final cachedJson = await storage.readSalonJson();
      expect(cachedJson, isNotNull);
      expect(cachedJson!['reference no'], 'QK-00002');

      // 4. Our Services Screen
      await tester.tap(find.text('Our Services'));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Classic Haircut & Styling'), findsOneWidget);

      // 5. Customer Input Screen (fields start empty without dummy autofill)
      await tester.tap(find.text('Book Token: Customer Details'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Step 2 of 2'), findsOneWidget);
      expect(find.text('Rahul Sharma'), findsNothing);
      expect(find.text('9876543210'), findsNothing);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter full name'),
        'Rahul Sharma',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter 10-digit mobile number'),
        '9876543210',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Age (e.g. 28 Years)'),
        '28',
      );
      await tester.ensureVisible(find.text('Pay ₹12.00 & Book Token'));
      await tester.tap(find.text('Pay ₹12.00 & Book Token'));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 400));

      // 6. Token Confirmation Slip
      expect(capturedRazorpayKey, 'rzp_test_U1bMQcpBf5jTNR');
      expect(capturedAmount, 12.0);
      expect(capturedOrderId, startsWith('order_mock_'));
      expect(find.text('OPD TOKEN SLIP'), findsOneWidget);
      expect(find.text('EXPECTED DURATION'), findsOneWidget);
      expect(find.text('~20 mins'), findsOneWidget);
      expect(find.textContaining('pay_rzp_widget_123'), findsOneWidget);
      expect(await storage.readSavedQueId(), 38);
      expect(await storage.readSavedTokenNumber(), '004');
      await tester.ensureVisible(find.text('Track Live Token Queue'));
      await tester.tap(find.text('Track Live Token Queue'));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 400));

      // 7. Live Token Status Screen -> Back to Slip -> Back redirects straight to Salon Home
      expect(find.text('Live Token Queue'), findsOneWidget);
      expect(find.text('YOUR TOKEN'), findsNWidgets(2));
      expect(find.text('Est. Wait: ~45 mins'), findsOneWidget);
      expect(
        find.text('Expected wait based on 3 previous tokens: ~45 mins'),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('Back'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('OPD TOKEN SLIP'), findsOneWidget);
      await tester.tap(find.byTooltip('Back'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Quick Actions'), findsOneWidget);
      expect(find.text('Step 2 of 2'), findsNothing);
    });

    testWidgets('Saved salon routes straight to Home on reopen and supports Reset', (tester) async {
      GoogleFonts.config.allowRuntimeFetching = false;
      const cachedAboutJson =
          '{"profile_id":2,"mobile_baner_image":"","name":"Maruti Salon","reference no":"QK-00002","welcome_tag":"Welcome to Salon","experince":"5","Performance":"99% Satisfaction","emergency_phone":"+91 8200282067","address":"A- 203 , new ioc road , orange mall , chankheda","city":"Ahmedabad","weekday_hours":"10:00 AM - 10:00 PM","saturday_hours":"10:00 AM - 10:00 PM","sunday_hours":"10:00 AM - 10:00 PM","advance_amount":10.0,"tax_amount":1.0,"Platform_fee":1.0,"total_amount":12.0}';
      SharedPreferences.setMockInitialValues(<String, Object>{
        'qkaro_cached_salon_about_data': cachedAboutJson,
      });
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final mockService = MockSalonDataService();
      final storage = LocalStorageService();
      final fakeSalonRepo = _FakeSalonRepository(mockService, storage);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            salonRepositoryProvider.overrideWithValue(fakeSalonRepo),
            tokenRepositoryProvider.overrideWithValue(
              _FakeTokenRepository(mockService, storage),
            ),
          ],
          child: const QKaroSalonApp(),
        ),
      );

      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Maruti Salon'), findsOneWidget);

      await tester.tap(find.text('About Salon'));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.ensureVisible(find.text('CITY'));
      expect(find.text('CITY'), findsOneWidget);
      expect(find.text('Ahmedabad'), findsWidgets);
      expect(find.text('Walk-in Token Policy'), findsNothing);
      await tester.ensureVisible(find.text('Switch / Reset Saved Salon'));
      await tester.tap(find.text('Switch / Reset Saved Salon'));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('Scan Salon QR'), findsOneWidget);
      expect(await storage.readSalonJson(), isNull);
    });

    testWidgets('Salon Owner Login, Registration, Verify OTP, and Dashboard work', (tester) async {
      GoogleFonts.config.allowRuntimeFetching = false;
      SharedPreferences.setMockInitialValues(<String, Object>{});
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final partnerMock = MockPartnerDataService();
      final partnerStorage = LocalStorageService();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            partnerRepositoryProvider.overrideWithValue(
              _FakePartnerRepository(partnerMock, partnerStorage),
            ),
          ],
          child: const QKaroSalonApp(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 300));

      // Navigate from Custom Splash -> Salon Owner Login -> Register
      await tester.tap(find.text('Salon Owner? Register Here'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Salon Owner Login'), findsOneWidget);

      // Navigate to Partner Registration (Salon Profile Setup)
      await tester.ensureVisible(find.text('Salon Owner? Register your Salon'));
      await tester.tap(find.text('Salon Owner? Register your Salon'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Salon Profile Setup'), findsOneWidget);

      // Fill registration form
      await tester.enterText(
        find.widgetWithText(TextFormField, 'e.g., Looks Unisex Salon & Spa'),
        'Looks Unisex Salon & Spa',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'e.g., Rajesh Patel'),
        'Rajesh Patel',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, '9898012345'),
        '9898012345',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'e.g., rajesh_salon'),
        'rajesh_salon',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Create secure password'),
        'QKaro@2026',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Confirm your password'),
        'QKaro@2026',
      );
      await tester.enterText(
        find.widgetWithText(
          TextFormField,
          'Shop / Unit No., Building Name, Street, Landmark, Area & PIN code',
        ),
        'Shop 104, Titanium Square, Navrangpura 380009',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'e.g., Ahmedabad'),
        'Ahmedabad',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'e.g., Unisex hair & beauty salon.'),
        'Unisex hair & beauty salon.',
      );
      expect(find.text('Use GPS'), findsNothing);
      expect(find.text('Salon Category'), findsNothing);
      expect(find.text('Instant Onboarding & QR Setup'), findsNothing);
      expect(find.text('Mobile Number for OTP'), findsNothing);
      expect(find.text('Username Requirements'), findsOneWidget);
      expect(find.text('No spaces or whitespace allowed'), findsOneWidget);

      await tester.ensureVisible(find.text('Submit & Next'));
      await tester.tap(find.text('Submit & Next'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));

      // Step 2: Operating Hours, Bank Details & Optional Gallery (no pricing/OTP)
      expect(find.text('Step 2 of 2'), findsOneWidget);
      expect(find.text('Operating Hours'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'e.g., HDFC Bank'),
        'HDFC Bank',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'e.g., 123456789012'),
        '123456789012',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'e.g., HDFC0001234'),
        'HDFC0001234',
      );
      await tester.ensureVisible(find.text('Submit Registration'));
      await tester.tap(find.text('Submit Registration'));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 400));

      // Partner Home Tab (banner name, counts, open/close toggle, latest notifications, 4 bottom tabs)
      expect(find.text('Partner Dashboard'), findsOneWidget);
      expect(find.text('Looks Unisex Salon & Spa'), findsWidgets);
      final openSwitchFinder = find.byKey(
        const ValueKey<String>('partner_open_close_switch'),
      );
      expect(openSwitchFinder, findsOneWidget);
      final initialSwitchValue = tester.widget<Switch>(openSwitchFinder).value;
      await tester.tap(openSwitchFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump(const Duration(milliseconds: 300));
      expect(
        tester.widget<Switch>(openSwitchFinder).value,
        !initialSwitchValue,
      );
      expect(
        find.text(initialSwitchValue ? 'Salon Close' : 'Salon Open'),
        findsOneWidget,
      );
      expect(find.textContaining('Schedule:'), findsNothing);
      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Waiting Queue'), findsOneWidget);
      expect(find.text('Latest Notifications'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Home'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Services'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Tokens'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Settings'),
        ),
        findsOneWidget,
      );

      // Tab 1: Services (Create, Edit, Delete)
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Services'),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Manage Services'), findsOneWidget);

      await tester.tap(find.text('Add Service'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.enterText(
        find.widgetWithText(TextFormField, 'e.g., Signature Haircut & Wash'),
        'Keratin Smooth',
      );
      await tester.enterText(
        find.widgetWithText(
          TextFormField,
          'Describe what is included in this service',
        ),
        'Anti-frizz salon keratin treatment.',
      );
      await tester.ensureVisible(find.text('Create Service'));
      await tester.pump();
      await tester.tap(find.text('Create Service'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Keratin Smooth'), findsOneWidget);

      // Edit first service
      await tester.tap(find.byTooltip('Edit Service').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.enterText(
        find.widgetWithText(TextFormField, 'e.g., Signature Haircut & Wash'),
        'Premium Cut & Styling',
      );
      await tester.ensureVisible(find.text('Save Changes'));
      await tester.pump();
      await tester.tap(find.text('Save Changes'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Premium Cut & Styling'), findsOneWidget);

      // Delete the newly created service
      await tester.tap(find.byTooltip('Delete Service').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('Delete'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Keratin Smooth'), findsNothing);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(milliseconds: 500));

      // Tab 2: Tokens (Start, Complete, Cancel, Add Walk-In Token)
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Tokens'),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Manage Tokens'), findsOneWidget);
      expect(find.text('Add Walk-In Token'), findsOneWidget);
      expect(find.text('Waiting (2)'), findsOneWidget);
      expect(find.text('Running (1)'), findsOneWidget);
      expect(find.text('Rahul Sharma'), findsOneWidget);
      expect(find.text('Gopal Verma'), findsOneWidget);

      // Start Gopal Verma (#002, waiting) -> Running
      await tester.ensureVisible(find.text('Start').first);
      await tester.tap(find.text('Start').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Running (2)'), findsOneWidget);
      expect(find.text('Waiting (1)'), findsOneWidget);
      expect(find.text('Token #002 has Started (Running).'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(milliseconds: 500));

      // Complete live token (#002 Gopal Verma) -> Visited
      await tester.ensureVisible(find.text('Complete').first);
      await tester.pump();
      await tester.tap(find.text('Complete').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Visited (2)'), findsOneWidget);
      expect(find.text('Running (1)'), findsOneWidget);
      expect(find.text('Token #002 marked Complete (Visited).'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(milliseconds: 500));

      // Cancel Priya Patel (#003, waiting) via confirmation dialog
      await tester.ensureVisible(find.text('Cancel').last);
      await tester.pump();
      await tester.tap(find.text('Cancel').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Yes, Cancel'), findsOneWidget);
      await tester.tap(find.text('Yes, Cancel'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Cancelled (1)'), findsOneWidget);
      expect(find.text('Waiting (0)'), findsOneWidget);
      expect(find.text('Token #003 has been Cancelled.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(milliseconds: 500));

      // Create Walk-In Token via modal bottom sheet without _dependents.isEmpty errors
      await tester.tap(find.text('Add Walk-In Token'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Create Walk-In Token'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter customer name'),
        'Ram',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, '10-digit mobile number'),
        '9876543210',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'e.g., 28'),
        '28',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Any preference or walk-in note'),
        'abc , pqr',
      );
      await tester.pump();
      await tester.ensureVisible(find.text('Create Token'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Create Token'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Create Walk-In Token'), findsNothing);
      expect(find.text('Waiting (1)'), findsOneWidget);
      expect(find.textContaining('created for Ram!'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(milliseconds: 500));

      // Tab 3: Settings (Details, QR Poster, Gallery, Billing, Change Password)
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Settings'),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Salon Settings'), findsOneWidget);

      await tester.ensureVisible(find.text('Update Salon Details'));
      await tester.tap(find.text('Update Salon Details'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Edit Salon Details'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Salon Name'),
        'Looks Luxury Salon',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'e.g., Ahmedabad'),
        'Surat',
      );
      await tester.pump();
      await tester.ensureVisible(find.text('Save Salon Details'));
      await tester.pump();
      await tester.tap(find.text('Save Salon Details'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(seconds: 5));

      expect(find.text('Edit Salon Details'), findsNothing);
      await tester.drag(find.byType(ListView).last, const Offset(0, 500));
      await tester.pump();
      expect(find.text('Looks Luxury Salon'), findsWidgets);

      // Navigate to Salon Gallery & Photos from Settings tab
      await tester.ensureVisible(find.text('Salon Gallery & Photos'));
      await tester.tap(find.text('Salon Gallery & Photos'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Salon Gallery'), findsOneWidget);
      await tester.tap(find.byTooltip('Back'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      // Navigate to Billing & Reconciliations from Settings tab
      await tester.ensureVisible(find.text('Billing & Reconciliations'));
      await tester.tap(find.text('Billing & Reconciliations'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Billing & Revenue'), findsOneWidget);
      expect(find.text('Payment Summary'), findsOneWidget);
      await tester.tap(find.byTooltip('Back'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      // Navigate to Salon ID & QR Code Poster from Settings tab
      await tester.ensureVisible(
        find.textContaining('Salon ID & QR Code'),
      );
      await tester.tap(find.textContaining('Salon ID & QR Code'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Salon QR Code'), findsOneWidget);
      expect(find.text('QKARO • WALK-IN TOKEN COUNTER'), findsOneWidget);
      expect(find.text('SALON ID'), findsOneWidget);
      expect(find.text('rajesh_salon'), findsWidgets);
      expect(find.textContaining('Profile #'), findsNothing);
      expect(find.textContaining('QK-'), findsNothing);
      expect(find.text('Share Image'), findsOneWidget);
      expect(find.text('Download QR'), findsOneWidget);
      await tester.tap(find.byTooltip('Back'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      // Navigate to Change Account Password from Settings tab
      await tester.ensureVisible(find.text('Change Account Password'));
      await tester.tap(find.text('Change Account Password'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Change Password'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter current password'),
        'QKaro@2026',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter new password'),
        'QKaro@2027',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Confirm new password'),
        'QKaro@2027',
      );
      await tester.ensureVisible(find.text('Update Password'));
      await tester.tap(find.text('Update Password'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Change Password'), findsNothing);
      await tester.drag(find.byType(ListView).last, const Offset(0, 500));
      await tester.pump();
      expect(find.text('Looks Luxury Salon'), findsWidgets);

      // Drain any mock stats/snackbar timers before test teardown.
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets(
      'WelcomeScreen renders QKaro brand logo, tagline, CTAs, and version',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: WelcomeScreen(),
          ),
        );
        await tester.pump();

        expect(find.byType(QKaroBrandIcon), findsOneWidget);
        expect(find.byType(QKaroBrandWordmark), findsOneWidget);
        expect(find.text('Your salon, Just a Tap Away'), findsOneWidget);
        expect(find.text('Find a Salon'), findsOneWidget);
        expect(find.text('Salon Owner? Register Here'), findsOneWidget);
        expect(find.text('App Version v1.0.0'), findsOneWidget);
      },
    );

    testWidgets(
      'Direct Book Token lets user add and delete services on booking screen',
      (WidgetTester tester) async {
        GoogleFonts.config.allowRuntimeFetching = false;
        const cachedAboutJson =
            '{"profile_id":2,"mobile_baner_image":"","name":"Maruti Salon","reference no":"QK-00002","salon_user_id":"maruti@gmail.com","welcome_tag":"Welcome to Salon","experince":"5","Performance":"99% Satisfaction","emergency_phone":"+91 8200282067","address":"A- 203 , new ioc road , orange mall , chankheda","city":"Ahmedabad","weekday_hours":"10:00 AM - 10:00 PM","saturday_hours":"10:00 AM - 10:00 PM","sunday_hours":"10:00 AM - 10:00 PM","advance_amount":10.0,"tax_amount":1.0,"Platform_fee":1.0,"total_amount":12.0,"is_open":true}';
        SharedPreferences.setMockInitialValues(<String, Object>{
          'qkaro_cached_salon_about_data': cachedAboutJson,
        });
        tester.view.physicalSize = const Size(430, 932);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final mockService = MockSalonDataService();
        final storage = LocalStorageService();

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              salonRepositoryProvider.overrideWithValue(
                _FakeSalonRepository(mockService, storage),
              ),
              tokenRepositoryProvider.overrideWithValue(
                _FakeTokenRepository(mockService, storage),
              ),
            ],
            child: const QKaroSalonApp(),
          ),
        );

        await tester.pump(const Duration(milliseconds: 200));
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump(const Duration(milliseconds: 400));

        // Direct Book Token from Salon Home without visiting Our Services first.
        await tester.ensureVisible(find.text('Direct walk-in entry'));
        await tester.tap(find.text('Direct walk-in entry'));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('Selected Services'), findsOneWidget);
        expect(find.text('Add Service'), findsOneWidget);
        expect(
          find.text(
            'No services selected (Direct Walk-In). Tap "Add Service" to pick services.',
          ),
          findsOneWidget,
        );

        // Open Add Service sheet, select a service, and confirm.
        await tester.tap(find.text('Add Service'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('Select Services'), findsOneWidget);
        expect(find.text('Classic Haircut & Styling'), findsOneWidget);
        await tester.tap(find.text('Classic Haircut & Styling'));
        await tester.pump();
        await tester.tap(find.text('Done (1 Selected)'));
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.text('Classic Haircut & Styling'), findsWidgets);
        expect(find.byTooltip('Remove service'), findsOneWidget);

        // Delete the added service from booking screen.
        await tester.tap(find.byTooltip('Remove service'));
        await tester.pump();
        expect(
          find.text(
            'No services selected (Direct Walk-In). Tap "Add Service" to pick services.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'SalonDetailScreen has single working banner share button with Salon ID',
      (tester) async {
        GoogleFonts.config.allowRuntimeFetching = false;
        const cachedAboutJson =
            '{"profile_id":2,"mobile_baner_image":"","name":"Maruti Salon","reference no":"QK-00002","salon_user_id":"maruti@gmail.com","welcome_tag":"Welcome to Salon","experince":"5","Performance":"99% Satisfaction","emergency_phone":"+91 8200282067","address":"A- 203 , new ioc road , orange mall , chankheda","city":"Ahmedabad","weekday_hours":"10:00 AM - 10:00 PM","saturday_hours":"10:00 AM - 10:00 PM","sunday_hours":"10:00 AM - 10:00 PM","advance_amount":10.0,"tax_amount":1.0,"Platform_fee":1.0,"total_amount":12.0,"is_open":true}';
        SharedPreferences.setMockInitialValues(<String, Object>{
          'qkaro_cached_salon_about_data': cachedAboutJson,
        });
        tester.view.physicalSize = const Size(430, 932);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final mock = MockSalonDataService();
        final storage = LocalStorageService();
        final repo = _FakeSalonRepository(mock, storage);
        final tokenRepo = _FakeTokenRepository(mock, storage);
        const salon = Salon(
          profileId: 2,
          sequenceNo: 'QK-00002',
          salonUserId: 'maruti@gmail.com',
          name: 'Maruti Salon',
          tagline: 'Welcome to Salon',
          address: 'A- 203 , new ioc road , orange mall , chankheda',
          city: 'Ahmedabad',
          emergencyPhone: '+91 8200282067',
          experienceYearsText: '5',
          performanceLabel: '99% Satisfaction',
          weekdayHours: '10:00 AM - 10:00 PM',
          saturdayHours: '10:00 AM - 10:00 PM',
          sundayHours: '10:00 AM - 10:00 PM',
          advanceAmount: 10,
          taxAmount: 1,
          platformFee: 1,
          totalAmount: 12,
          imageUrl: '',
          isOpen: true,
        );

        final shareText = SalonDetailScreen.buildShareText(salon);
        expect(shareText, contains(salon.name));
        expect(shareText, contains('Salon ID: ${salon.displayId}'));
        expect(shareText, contains('Reference No: ${salon.sequenceNo}'));
        expect(shareText, contains(salon.emergencyPhone));

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              salonRepositoryProvider.overrideWithValue(repo),
              tokenRepositoryProvider.overrideWithValue(tokenRepo),
            ],
            child: const QKaroSalonApp(),
          ),
        );
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump(const Duration(milliseconds: 400));

        expect(find.byTooltip('Share salon details'), findsOneWidget);
        expect(find.byIcon(Icons.share_outlined), findsOneWidget);
        expect(find.text('Share Salon & ID'), findsNothing);

        const shareChannel = MethodChannel('dev.fluttercommunity.plus/share');
        String? capturedShareText;
        String? capturedSubject;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(shareChannel, (call) async {
          if (call.method == 'share') {
            final args = call.arguments as Map<dynamic, dynamic>;
            capturedShareText = args['text'] as String?;
            capturedSubject = args['subject'] as String?;
            return 'dev.fluttercommunity.plus/share/success';
          }
          return null;
        });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(shareChannel, null);
        });

        await tester.tap(find.byTooltip('Share salon details'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(capturedShareText, shareText);
        expect(capturedSubject, 'Maruti Salon • QKaro Salon Details');

        // Fallback when platform share throws/is unavailable.
        var unavailableShareCalls = 0;
        String? copiedClipboardText;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            final args = call.arguments as Map<dynamic, dynamic>;
            copiedClipboardText = args['text'] as String?;
            return null;
          }
          if (call.method == 'Clipboard.getData') {
            return <String, dynamic>{'text': copiedClipboardText};
          }
          return null;
        });
        addTearDown(() {
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(SystemChannels.platform, null);
        });

        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(shareChannel, (call) async {
          if (call.method == 'share') {
            unavailableShareCalls++;
          }
          return 'dev.fluttercommunity.plus/share/unavailable';
        });

        await tester.tap(find.byTooltip('Share salon details'));
        await tester.pump();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 300));

        expect(unavailableShareCalls, 1);
        expect(copiedClipboardText, shareText);
        expect(
          find.text('Copied ${salon.name} details to clipboard'),
          findsOneWidget,
        );
      },
    );

    test(
      'FcmNotificationPayload parses data-only order payloads with empty title',
      () {
        final orderPayload = FcmNotificationPayload.fromDataMap(
          <String, dynamic>{
            'title': '',
            'body': 'message detail ',
            'order_id': '1024',
          },
          messageId: 'msg_1024',
        );

        expect(orderPayload.hasDisplayContent, isTrue);
        expect(orderPayload.title, 'QKaro Salon • Order #1024');
        expect(orderPayload.body, 'message detail');
        expect(orderPayload.orderId, '1024');
        expect(orderPayload.summaryText, 'Order #1024');
        expect(orderPayload.notificationId, greaterThan(0));

        final roundTrip = FcmNotificationPayload.tryFromPayloadJson(
          orderPayload.toPayloadJson(),
        );
        expect(roundTrip, isNotNull);
        expect(roundTrip!.title, 'QKaro Salon • Order #1024');
        expect(roundTrip.body, 'message detail');
        expect(roundTrip.orderId, '1024');

        final tokenPayload = FcmNotificationPayload.fromDataMap(
          <String, dynamic>{
            'title': 'Your Turn Next',
            'message': 'Please step near desk.',
            'queu_number': '009',
          },
        );
        expect(tokenPayload.title, 'Your Turn Next');
        expect(tokenPayload.body, 'Please step near desk.');
        expect(tokenPayload.tokenNumber, '009');
        expect(tokenPayload.summaryText, 'Token #009');
      },
    );
  });
}

class _FakeRazorpayGateway implements RazorpayCheckoutGateway {
  _FakeRazorpayGateway(this._handler);

  final Future<RazorpayCheckoutResult> Function(
    String keyId,
    double amountInInr,
    String salonName,
    String description,
    String customerName,
    String customerPhone,
    String? orderId,
  ) _handler;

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
    return _handler(
      keyId,
      amountInInr,
      salonName,
      description,
      customerName,
      customerPhone,
      orderId,
    );
  }
}
