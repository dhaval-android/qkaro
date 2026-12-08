import '../../core/error/app_exception.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_endpoints.dart';
import '../../domain/models/customer_details.dart';
import '../../domain/models/live_queue_status.dart';
import '../../domain/models/partner_owner.dart';
import '../../domain/models/salon_service.dart';
import '../models/live_queue_dto.dart';
import '../models/partner_owner_dto.dart';
import '../models/salon_dto.dart';
import '../models/salon_service_dto.dart';
import '../models/token_booking_dto.dart';

/// Stateless JSON-RPC API service wrapping QKaro Partner Portal endpoints.
class PartnerApiService {
  /// Creates a [PartnerApiService] backed by [this._apiClient].
  const PartnerApiService({required this._apiClient});

  final ApiClient _apiClient;

  /// Calls `POST /api/user/token` and enriches with `/api/qkaro/salon/about/us`
  /// when a `sequence_no` is returned.
  Future<PartnerAccountDto> login({
    required String usernameOrMobile,
    required String password,
    String deviceToken = '',
  }) async {
    final response = await _apiClient.postJsonRpc(
      ApiEndpoints.partnerLogin,
      params: <String, dynamic>{
        'login': usernameOrMobile,
        'password': password,
        if (deviceToken.trim().isNotEmpty) 'device_token': deviceToken.trim(),
      },
    );

    var dto = PartnerAccountDto.fromJson(response);
    if (dto.username.isEmpty) {
      dto = PartnerAccountDto.fromDomain(
        dto.toDomain().copyWith(username: usernameOrMobile.trim()),
      );
    }

    if (dto.profileId > 0 || dto.username.isNotEmpty || dto.sequenceNo.isNotEmpty) {
      try {
        final aboutResponse = await _apiClient.postJsonRpc(
          ApiEndpoints.salonAboutUs,
          params: <String, dynamic>{
            if (dto.profileId > 0) 'profile_id': dto.profileId,
            if (dto.username.isNotEmpty) 'salon_user_id': dto.username,
            if (dto.sequenceNo.isNotEmpty) 'sequence_no': dto.sequenceNo,
            if (dto.salonName.isNotEmpty) 'name': dto.salonName,
          },
        );
        final aboutData = aboutResponse['about_data'];
        if (aboutData is Map<String, dynamic>) {
          final salonDto = SalonDto.fromJson(aboutData);
          dto = PartnerAccountDto(
            ownerId: dto.ownerId,
            profileId: salonDto.profileId > 0 ? salonDto.profileId : dto.profileId,
            sequenceNo: salonDto.sequenceNo.isNotEmpty
                ? salonDto.sequenceNo
                : dto.sequenceNo,
            salonName: salonDto.name.isNotEmpty ? salonDto.name : dto.salonName,
            ownerName: dto.ownerName,
            username: dto.username,
            mobileNumber: dto.mobileNumber.isNotEmpty
                ? dto.mobileNumber
                : salonDto.emergencyPhone,
            address:
                salonDto.address.isNotEmpty ? salonDto.address : dto.address,
            city: salonDto.city.isNotEmpty ? salonDto.city : dto.city,
            category: dto.category,
            tagline: salonDto.welcomeTag.isNotEmpty
                ? salonDto.welcomeTag
                : dto.tagline,
            aboutSalon: dto.aboutSalon,
            emergencyPhone: salonDto.emergencyPhone.isNotEmpty
                ? salonDto.emergencyPhone
                : dto.emergencyPhone,
            weekdayHours: salonDto.weekdayHours.isNotEmpty
                ? salonDto.weekdayHours
                : dto.weekdayHours,
            saturdayHours: salonDto.saturdayHours.isNotEmpty
                ? salonDto.saturdayHours
                : dto.saturdayHours,
            sundayHours: salonDto.sundayHours.isNotEmpty
                ? salonDto.sundayHours
                : dto.sundayHours,
            advanceAmount: salonDto.advanceAmount,
            taxAmount: salonDto.taxAmount,
            platformFee: salonDto.platformFee,
            bankName: dto.bankName,
            bankAccountNumber: dto.bankAccountNumber,
            ifscCode: dto.ifscCode,
            bannerImageBase64: salonDto.mobileBannerImage.isNotEmpty
                ? salonDto.mobileBannerImage
                : dto.bannerImageBase64,
            authToken: dto.authToken,
            accountState: dto.accountState,
            statusMessage: dto.statusMessage,
            galleryImages: dto.galleryImages,
            isOpen: salonDto.isOpen ?? dto.isOpen,
            minimumDuration: salonDto.minimumDuration > 0
                ? salonDto.minimumDuration
                : dto.minimumDuration,
          );
        }
      } catch (_) {
        // Non-fatal enrichment: preserve authenticated token response.
      }
    }
    return dto;
  }

  /// Checks whether [username] (`salon_user_id`) is already registered.
  ///
  /// Throws a [ValidationException] with code `DUPLICATE_USER_ID` if found.
  Future<void> checkUsernameAvailable(String username) async {
    final normalized = username.trim();
    if (normalized.isEmpty) return;
    try {
      final aboutResponse = await _apiClient.postJsonRpc(
        ApiEndpoints.salonAboutUs,
        params: <String, dynamic>{'salon_user_id': normalized},
      );
      if (aboutResponse['about_data'] is Map<String, dynamic>) {
        throw ValidationException(
          'User ID "$normalized" is already registered. Please choose another User ID or log in.',
          code: 'DUPLICATE_USER_ID',
        );
      }
    } on NotFoundException {
      // Expected when the User ID does not exist yet.
    } on ValidationException catch (error) {
      if (error.code == 'DUPLICATE_USER_ID') rethrow;
    }
  }

  /// Calls `POST /api/qkaro/salon/register` (`method: "call"`).
  ///
  /// First checks for an existing `salon_user_id`, then submits onboarding
  /// details and preserves any `salon_data` (`profile_id`, `sequence_no`,
  /// `state: "waiting"`) and `message` returned by the server.
  Future<PartnerAccountDto> registerSalon(
    PartnerRegistrationRequest request, {
    String deviceToken = '',
  }) async {
    await checkUsernameAvailable(request.username);

    final response = await _apiClient.postJsonRpc(
      ApiEndpoints.partnerRegister,
      method: 'call',
      params: <String, dynamic>{
        'salon_name': request.salonName,
        'owner_name': request.ownerName,
        'mobile_number': request.mobileNumber,
        'address': request.address,
        'city': request.city,
        'bank_name': request.bankName,
        'bank_account_number': request.bankAccountNumber,
        'ifsc_code': request.ifscCode,
        'about_salon': request.aboutSalon,
        'banner_image': request.bannerImageBase64,
        'weekday_hours': request.weekdayHours,
        'saturday_hours': request.saturdayHours,
        'sunday_hours': request.sundayHours,
        'salon_user_id': request.username,
        'password': request.password,
        if (deviceToken.trim().isNotEmpty) 'device_token': deviceToken.trim(),
      },
    );

    final parsed = PartnerAccountDto.fromJson(response);
    return PartnerAccountDto(
      ownerId: parsed.ownerId,
      profileId: parsed.profileId,
      sequenceNo: parsed.sequenceNo,
      salonName: request.salonName,
      ownerName: request.ownerName,
      username: request.username,
      mobileNumber: request.mobileNumber,
      address: request.address,
      city: parsed.city.isNotEmpty ? parsed.city : request.city,
      category: request.category.apiValue,
      tagline: parsed.tagline,
      aboutSalon: request.aboutSalon,
      emergencyPhone: request.mobileNumber,
      weekdayHours: request.weekdayHours,
      saturdayHours: request.saturdayHours,
      sundayHours: request.sundayHours,
      advanceAmount: parsed.advanceAmount,
      taxAmount: parsed.taxAmount,
      platformFee: parsed.platformFee,
      bankName: request.bankName,
      bankAccountNumber: request.bankAccountNumber,
      ifscCode: request.ifscCode,
      bannerImageBase64: request.bannerImageBase64,
      authToken: parsed.authToken,
      accountState: parsed.accountState,
      statusMessage: parsed.statusMessage,
      galleryImages: parsed.galleryImages,
    );
  }

  /// Derives live dashboard metrics from `POST /api/qkaro/salon/live_status`.
  Future<PartnerDashboardStatsDto> fetchDashboardStats({
    required int profileId,
    String salonUserId = '',
    String sequenceNo = '',
    required double totalFeePerToken,
  }) async {
    if (profileId <= 0 &&
        salonUserId.trim().isEmpty &&
        sequenceNo.trim().isEmpty) {
      return const PartnerDashboardStatsDto(
        activeTokensCount: 0,
        servedTodayCount: 0,
        averageWaitMinutes: 10,
        currentServingToken: '--',
        activeStylistsCount: 1,
        todayRevenueInr: 0.0,
      );
    }

    try {
      final response = await _apiClient.postJsonRpc(
        ApiEndpoints.liveQueueStatus,
        params: <String, dynamic>{
          if (profileId > 0) 'profile_id': profileId,
          if (salonUserId.trim().isNotEmpty) 'salon_user_id': salonUserId.trim(),
          if (sequenceNo.trim().isNotEmpty) 'sequence_no': sequenceNo.trim(),
        },
      );
      final rawList = response['live_status_data'];
      final entries = rawList is List<dynamic>
          ? rawList
              .whereType<Map<String, dynamic>>()
              .map(QueueEntryDto.fromJson)
              .toList()
          : const <QueueEntryDto>[];

      var waitingCount = 0;
      var servedCount = 0;
      var servingToken = '--';
      for (final entry in entries) {
        final tokenStatus = QueueTokenStatus.fromApi(entry.status);
        switch (tokenStatus) {
          case QueueTokenStatus.running:
            servingToken = entry.queuNumber;
            waitingCount++;
          case QueueTokenStatus.waiting:
            if (servingToken == '--') {
              servingToken = entry.queuNumber;
            }
            waitingCount++;
          case QueueTokenStatus.visited:
            servedCount++;
          case QueueTokenStatus.cancelled:
            // Excluded from active waiting and completed counts.
            break;
        }
      }

      return PartnerDashboardStatsDto(
        activeTokensCount: waitingCount,
        servedTodayCount: servedCount,
        averageWaitMinutes: waitingCount > 0 ? waitingCount * 10 : 10,
        currentServingToken: servingToken,
        activeStylistsCount: 1,
        todayRevenueInr: servedCount * totalFeePerToken,
      );
    } catch (_) {
      return const PartnerDashboardStatsDto(
        activeTokensCount: 0,
        servedTodayCount: 0,
        averageWaitMinutes: 10,
        currentServingToken: '--',
        activeStylistsCount: 1,
        todayRevenueInr: 0.0,
      );
    }
  }

  /// Calls `POST /api/qkaro/salon/service` for the partner's store.
  Future<List<SalonServiceDto>> fetchPartnerServices({
    required int profileId,
    String salonUserId = '',
    String sequenceNo = '',
  }) async {
    final response = await _apiClient.postJsonRpc(
      ApiEndpoints.salonServices,
      params: <String, dynamic>{
        'profile_id': profileId,
        if (salonUserId.trim().isNotEmpty) 'salon_user_id': salonUserId.trim(),
        if (sequenceNo.trim().isNotEmpty) 'sequence_no': sequenceNo.trim(),
      },
    );
    final rawList = response['service_data'];
    if (rawList is! List<dynamic>) return const <SalonServiceDto>[];
    return rawList
        .whereType<Map<String, dynamic>>()
        .map(SalonServiceDto.fromJson)
        .toList();
  }

  /// Calls `POST /api/qkaro/salon/service/create` (`method: "call"`).
  Future<SalonServiceDto> createService({
    required String authToken,
    required int profileId,
    String salonUserId = '',
    required String name,
    required String description,
    required double price,
    required int approxTime,
    required String iconKey,
    required int sequence,
    required bool isActive,
  }) async {
    final response = await _apiClient.postJsonRpc(
      ApiEndpoints.partnerServiceCreate,
      method: 'call',
      params: <String, dynamic>{
        'token': authToken,
        'profile_id': profileId,
        if (salonUserId.trim().isNotEmpty) 'salon_user_id': salonUserId.trim(),
        'name': name,
        'description': description,
        'price': price,
        'approx_time': approxTime,
        'icon': iconKey,
        'sequence': sequence,
        'is_active': isActive,
      },
    );
    final data = response['service_data'] ?? response['data'] ?? response;
    final map = data is Map<String, dynamic> ? data : <String, dynamic>{};
    final parsed = SalonServiceDto.fromJson(map);
    return SalonServiceDto(
      id: parsed.id.isNotEmpty
          ? parsed.id
          : DateTime.now().millisecondsSinceEpoch.toString(),
      icon: parsed.icon.isNotEmpty ? parsed.icon : iconKey,
      name: parsed.name.isNotEmpty ? parsed.name : name,
      description:
          parsed.description.isNotEmpty ? parsed.description : description,
      priceInr: parsed.priceInr ?? price,
      durationMinutes: parsed.durationMinutes ?? approxTime,
      sequence: parsed.sequence ?? sequence,
      isActive: isActive,
    );
  }

  /// Calls `POST /api/qkaro/salon/service/update` (`method: "call"`).
  Future<SalonServiceDto> updateService({
    required String authToken,
    int profileId = 0,
    String salonUserId = '',
    required SalonService service,
  }) async {
    final response = await _apiClient.postJsonRpc(
      ApiEndpoints.partnerServiceUpdate,
      method: 'call',
      params: <String, dynamic>{
        'token': authToken,
        if (profileId > 0) 'profile_id': profileId,
        if (salonUserId.trim().isNotEmpty) 'salon_user_id': salonUserId.trim(),
        'service_id': int.tryParse(service.id) ?? service.id,
        'name': service.name,
        'description': service.description,
        'price': service.priceInr ?? 0.0,
        'approx_time': service.durationMinutes ?? 30,
        'is_active': service.isActive,
      },
    );
    final data = response['service_data'] ?? response['data'] ?? response;
    final map = data is Map<String, dynamic> ? data : <String, dynamic>{};
    final parsed = SalonServiceDto.fromJson(map);
    return SalonServiceDto(
      id: parsed.id.isNotEmpty ? parsed.id : service.id,
      icon: parsed.icon.isNotEmpty ? parsed.icon : service.iconKey,
      name: parsed.name.isNotEmpty ? parsed.name : service.name,
      description: parsed.description.isNotEmpty
          ? parsed.description
          : service.description,
      priceInr: parsed.priceInr ?? service.priceInr,
      durationMinutes: parsed.durationMinutes ?? service.durationMinutes,
      sequence: parsed.sequence ?? service.sequence,
      isActive: service.isActive,
    );
  }

  /// Calls `POST /api/qkaro/salon/service/delete` (`method: "call"`).
  Future<void> deleteService({
    required String authToken,
    int profileId = 0,
    String salonUserId = '',
    required String serviceId,
  }) async {
    await _apiClient.postJsonRpc(
      ApiEndpoints.partnerServiceDelete,
      method: 'call',
      params: <String, dynamic>{
        'token': authToken,
        if (profileId > 0) 'profile_id': profileId,
        if (salonUserId.trim().isNotEmpty) 'salon_user_id': salonUserId.trim(),
        'service_id': int.tryParse(serviceId) ?? serviceId,
      },
    );
  }

  /// Calls `POST /api/qkaro/salon/details/update` (`method: "call"`).
  Future<PartnerAccountDto> updateSalonDetails(PartnerAccount account) async {
    final response = await _apiClient.postJsonRpc(
      ApiEndpoints.partnerSalonUpdate,
      method: 'call',
      params: <String, dynamic>{
        'token': account.authToken,
        'profile_id': account.profileId,
        if (account.username.trim().isNotEmpty)
          'salon_user_id': account.username.trim(),
        'name': account.salonName,
        'mobile': account.mobileNumber,
        'address': account.address,
        'city': account.city,
        'bank_name': account.bankName,
        'bank_account_number': account.bankAccountNumber,
        'ifsc_code': account.ifscCode,
      },
    );
    final data = response['partner_data'] ?? response['salon_data'] ?? response;
    final map = data is Map<String, dynamic> ? data : <String, dynamic>{};
    final rawCity = map['city'] ?? map['salon_city'];
    final resolvedCity =
        (rawCity == null || rawCity is bool || rawCity.toString().trim().isEmpty)
            ? account.city
            : rawCity.toString().trim();
    // Preserve account identity fields, token, hours, banner, and gallery.
    return PartnerAccountDto(
      ownerId: account.ownerId,
      profileId: (map['profile_id'] as num?)?.toInt() ?? account.profileId,
      sequenceNo: account.sequenceNo,
      salonName: (map['name'] ?? map['salon_name'] ?? account.salonName)
          .toString()
          .trim(),
      ownerName: account.ownerName,
      username: account.username,
      mobileNumber: (map['mobile'] ?? map['mobile_number'] ?? account.mobileNumber)
          .toString()
          .trim(),
      address: (map['address'] ?? account.address).toString().trim(),
      city: resolvedCity,
      category: account.category.apiValue,
      tagline: account.tagline,
      aboutSalon: account.aboutSalon,
      emergencyPhone: account.emergencyPhone.isNotEmpty
          ? account.emergencyPhone
          : account.mobileNumber,
      weekdayHours: account.weekdayHours,
      saturdayHours: account.saturdayHours,
      sundayHours: account.sundayHours,
      advanceAmount: account.advanceAmount,
      taxAmount: account.taxAmount,
      platformFee: account.platformFee,
      bankName: (map['bank_name'] ?? account.bankName).toString().trim(),
      bankAccountNumber:
          (map['bank_account_number'] ?? account.bankAccountNumber)
              .toString()
              .trim(),
      ifscCode: (map['ifsc_code'] ?? account.ifscCode).toString().trim(),
      bannerImageBase64: account.bannerImageBase64,
      authToken: account.authToken,
      galleryImages: account.galleryImages,
      isOpen: account.isOpen,
      manualOpenOverride: account.manualOpenOverride,
    );
  }

  /// Calls `POST /api/qkaro/salon/opne/close` (`method: "call"`) to manually
  /// open or close the partner's salon.
  Future<({bool isOpen, String message})> setSalonOpenClose({
    required String authToken,
    required int profileId,
    required bool isOpen,
  }) async {
    final response = await _apiClient.postJsonRpc(
      ApiEndpoints.partnerSalonOpenClose,
      method: 'call',
      params: <String, dynamic>{
        'token': authToken,
        'profile_id': profileId,
        'is_open': isOpen,
      },
    );
    final resolvedIsOpen =
        response['is_open'] is bool ? response['is_open'] as bool : isOpen;
    final message = (response['message'] as String?)?.trim().isNotEmpty == true
        ? (response['message'] as String).trim()
        : (resolvedIsOpen
            ? 'Salon is now Open for walk-in tokens.'
            : 'Salon has been marked Closed.');
    return (isOpen: resolvedIsOpen, message: message);
  }

  /// Calls `POST /api/qkaro/salon/change/password` (`method: "call"`).
  Future<void> changePassword({
    required String authToken,
    int profileId = 0,
    String salonUserId = '',
    required String oldPassword,
    required String newPassword,
    required String confirmPassword,
  }) async {
    await _apiClient.postJsonRpc(
      ApiEndpoints.partnerChangePassword,
      method: 'call',
      params: <String, dynamic>{
        'token': authToken,
        if (profileId > 0) 'profile_id': profileId,
        if (salonUserId.trim().isNotEmpty) 'salon_user_id': salonUserId.trim(),
        'old_password': oldPassword,
        'new_password': newPassword,
        'confirm_password': confirmPassword,
      },
    );
  }

  /// Calls `POST /api/qkaro/salon/add/gallery` (`method: "call"`).
  Future<void> addGalleryImages({
    required String authToken,
    required int profileId,
    String salonUserId = '',
    required List<PartnerGalleryImage> images,
  }) async {
    await _apiClient.postJsonRpc(
      ApiEndpoints.partnerAddGallery,
      method: 'call',
      params: <String, dynamic>{
        'token': authToken,
        'profile_id': profileId,
        if (salonUserId.trim().isNotEmpty) 'salon_user_id': salonUserId.trim(),
        'images': images
            .map(
              (img) => <String, dynamic>{
                'name': img.name,
                'image': img.imageBase64,
              },
            )
            .toList(),
      },
    );
  }

  /// Calls `POST /api/qkaro/salon/billing` (`method: "call"`).
  Future<PartnerBillingReportDto> fetchBilling({
    required String authToken,
    required int profileId,
    String dateRange = 'today',
  }) async {
    final response = await _apiClient.postJsonRpc(
      ApiEndpoints.partnerBilling,
      method: 'call',
      params: <String, dynamic>{
        'token': authToken,
        'profile_id': profileId,
        'date_range': dateRange,
      },
    );
    return PartnerBillingReportDto.fromJson(response);
  }

  /// Fetches the salon's walk-in token list via `POST /api/qkaro/salon/live_status`.
  Future<List<QueueEntryDto>> fetchPartnerTokens({
    required int profileId,
    String salonUserId = '',
    String sequenceNo = '',
  }) async {
    final response = await _apiClient.postJsonRpc(
      ApiEndpoints.liveQueueStatus,
      params: <String, dynamic>{
        if (profileId > 0) 'profile_id': profileId,
        if (salonUserId.trim().isNotEmpty) 'salon_user_id': salonUserId.trim(),
        if (sequenceNo.trim().isNotEmpty) 'sequence_no': sequenceNo.trim(),
      },
    );

    final rawList =
        response['live_status_data'] ?? response['token_data'] ?? response['tokens'];
    if (rawList is! List<dynamic>) {
      return const <QueueEntryDto>[];
    }
    return rawList
        .whereType<Map<String, dynamic>>()
        .map(QueueEntryDto.fromJson)
        .toList();
  }

  /// Calls `POST /api/qkaro/queu/status/update` (`method: "call"`) to change
  /// a token's status (`waiting`, `running`, `visited`, `cancelled`).
  Future<QueueEntryDto?> updateTokenStatus({
    required String authToken,
    int profileId = 0,
    String salonUserId = '',
    required int queuId,
    required QueueTokenStatus status,
  }) async {
    final response = await _apiClient.postJsonRpc(
      ApiEndpoints.partnerTokenStatusUpdate,
      method: 'call',
      params: <String, dynamic>{
        'token': authToken,
        'queu_id': queuId,
        'status': status.apiValue,
      },
    );
    final raw = response['token_data'] ?? response['queue_data'] ?? response['data'];
    if (raw is Map<String, dynamic>) {
      return QueueEntryDto.fromJson(raw);
    }
    return null;
  }

  /// Books a walk-in token directly from the Owner Portal via
  /// `POST /api/qkaro/salon/book_token` (`services: {}` when none chosen).
  Future<QueueEntryDto> createOwnerToken({
    required int profileId,
    required String salonUserId,
    required CustomerDetails customer,
    List<SalonService> selectedServices = const <SalonService>[],
    int minimumDuration = 0,
  }) async {
    final request = BookTokenRequestDto(
      profileId: profileId,
      salonUserId: salonUserId,
      customer: customer,
      selectedServices: selectedServices,
      status: 'temporary',
      minimumDuration: minimumDuration,
    );
    final response = await _apiClient.postJsonRpc(
      ApiEndpoints.bookToken,
      params: request.toParams(),
    );
    final rawTokenData = response['token_data'];
    final tokenMap = rawTokenData is Map<String, dynamic>
        ? rawTokenData
        : response;
    final nestedStatus = (tokenMap['result'] ?? tokenMap['status'])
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
    final serverMessage = (tokenMap['message'] ??
            response['message'] ??
            response['error'] ??
            '')
        .toString()
        .trim();
    if (nestedStatus != null && explicitFailures.contains(nestedStatus)) {
      throw ValidationException(
        serverMessage.isNotEmpty
            ? serverMessage
            : 'Unable to create walk-in token.',
        code: 'BOOKING_REJECTED',
      );
    }
    if (rawTokenData == null &&
        tokenMap['queu_id'] == null &&
        serverMessage.isNotEmpty) {
      throw ValidationException(serverMessage, code: 'BOOKING_REJECTED');
    }
    final bookingDto = TokenBookingDto.fromJson(tokenMap);
    return QueueEntryDto(
      queuId: bookingDto.queuId,
      queuNumber: bookingDto.queuNumber,
      name: bookingDto.visitorName.isNotEmpty
          ? bookingDto.visitorName
          : customer.fullName,
      gender: bookingDto.gender.isNotEmpty
          ? bookingDto.gender
          : customer.gender.apiValue,
      status: 'waiting',
      phone: bookingDto.contact.isNotEmpty
          ? bookingDto.contact
          : customer.mobileNumber,
      age: bookingDto.age,
      note: customer.note.trim(),
      arrivalTime: bookingDto.dateDisplay,
    );
  }
}
