import '../../core/config/app_config.dart';
import '../../core/error/app_exception.dart';
import '../../core/error/result.dart';
import '../../core/notifications/fcm_notification_service.dart';
import '../../core/storage/local_storage_service.dart';
import '../../domain/models/customer_details.dart';
import '../../domain/models/live_queue_status.dart';
import '../../domain/models/partner_owner.dart';
import '../../domain/models/salon_service.dart';
import '../../domain/repositories/partner_repository.dart';
import '../models/partner_owner_dto.dart';
import '../services/mock_partner_data_service.dart';
import '../services/partner_api_service.dart';

/// Concrete [PartnerRepository] bridging live JSON-RPC APIs, local session
/// persistence, and optional offline mock partner support.
class PartnerRepositoryImpl implements PartnerRepository {
  /// Creates a [PartnerRepositoryImpl].
  PartnerRepositoryImpl({
    required this._apiService,
    required this._mockService,
    required this._storageService,
    this.fcmTokenProvider,
  });

  final PartnerApiService _apiService;
  final MockPartnerDataService _mockService;
  final LocalStorageService _storageService;

  /// Optional FCM token provider used to attach `device_token` on auth calls.
  final FcmTokenProvider? fcmTokenProvider;

  @override
  Future<Result<PartnerAccount>> loginOwner({
    required String usernameOrMobile,
    required String password,
    required bool keepRegistered,
  }) async {
    try {
      final deviceToken = AppConfig.useMockPartnerData
          ? ''
          : ((await fcmTokenProvider?.getDeviceToken()) ?? '').trim();
      final dto = AppConfig.useMockPartnerData
          ? await _mockService.login(
              usernameOrMobile: usernameOrMobile,
              password: password,
            )
          : await _apiService.login(
              usernameOrMobile: usernameOrMobile,
              password: password,
              deviceToken: deviceToken,
            );

      if (keepRegistered) {
        await _storageService.savePartnerOwnerJson(dto.toJson());
      } else {
        await _storageService.clearPartnerOwner();
      }
      return Success<PartnerAccount>(dto.toDomain());
    } on AppException catch (error) {
      return Failure<PartnerAccount>(error);
    } catch (error) {
      return Failure<PartnerAccount>(
        NetworkException(
          'Partner sign-in failed. Please try again.',
          cause: error,
        ),
      );
    }
  }

  @override
  Future<Result<void>> checkUsernameAvailable(String username) async {
    try {
      if (AppConfig.useMockPartnerData) {
        await _mockService.checkUsernameAvailable(username);
      } else {
        await _apiService.checkUsernameAvailable(username);
      }
      return const Success<void>(null);
    } on AppException catch (error) {
      return Failure<void>(error);
    } catch (error) {
      return Failure<void>(
        NetworkException(
          'Unable to verify User ID availability right now.',
          cause: error,
        ),
      );
    }
  }

  @override
  Future<Result<PartnerAccount>> registerSalon({
    required PartnerRegistrationRequest request,
  }) async {
    try {
      final deviceToken = AppConfig.useMockPartnerData
          ? ''
          : ((await fcmTokenProvider?.getDeviceToken()) ?? '').trim();
      final dto = AppConfig.useMockPartnerData
          ? await _mockService.registerSalon(request)
          : await _apiService.registerSalon(
              request,
              deviceToken: deviceToken,
            );

      if (dto.authToken.isNotEmpty ||
          dto.accountState.toLowerCase() != 'waiting') {
        await _storageService.savePartnerOwnerJson(dto.toJson());
      }
      return Success<PartnerAccount>(dto.toDomain());
    } on AppException catch (error) {
      return Failure<PartnerAccount>(error);
    } catch (error) {
      return Failure<PartnerAccount>(
        NetworkException(
          'Failed to register salon. Please try again.',
          cause: error,
        ),
      );
    }
  }

  @override
  Future<Result<PartnerDashboardStats>> getDashboardStats(
    PartnerAccount account,
  ) async {
    try {
      final dto = AppConfig.useMockPartnerData
          ? await _mockService.getDashboardStats()
          : await _apiService.fetchDashboardStats(
              profileId: account.profileId,
              salonUserId: account.username,
              sequenceNo: account.sequenceNo,
              totalFeePerToken: account.totalAmount,
            );
      return Success<PartnerDashboardStats>(dto.toDomain());
    } on AppException catch (error) {
      return Failure<PartnerDashboardStats>(error);
    } catch (error) {
      return Failure<PartnerDashboardStats>(
        NetworkException('Unable to load partner dashboard.', cause: error),
      );
    }
  }

  @override
  Future<Result<List<SalonService>>> getPartnerServices(
    PartnerAccount account,
  ) async {
    try {
      final dtos = AppConfig.useMockPartnerData
          ? await _mockService.getServices()
          : await _apiService.fetchPartnerServices(
              profileId: account.profileId,
              salonUserId: account.username,
              sequenceNo: account.sequenceNo,
            );
      return Success<List<SalonService>>(
        dtos.map((dto) => dto.toDomain()).toList(),
      );
    } on AppException catch (error) {
      return Failure<List<SalonService>>(error);
    } catch (error) {
      return Failure<List<SalonService>>(
        NetworkException('Unable to load salon services.', cause: error),
      );
    }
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
    try {
      final dto = AppConfig.useMockPartnerData
          ? await _mockService.createService(
              name: name,
              description: description,
              iconKey: iconKey,
              price: price,
              approxTime: approxTime,
              sequence: sequence,
              isActive: isActive,
            )
          : await _apiService.createService(
              authToken: account.authToken,
              profileId: account.profileId,
              salonUserId: account.username,
              name: name,
              description: description,
              price: price,
              approxTime: approxTime,
              iconKey: iconKey,
              sequence: sequence,
              isActive: isActive,
            );
      return Success<SalonService>(dto.toDomain());
    } on AppException catch (error) {
      return Failure<SalonService>(error);
    } catch (error) {
      return Failure<SalonService>(
        NetworkException('Failed to create service.', cause: error),
      );
    }
  }

  @override
  Future<Result<SalonService>> updatePartnerService({
    required PartnerAccount account,
    required SalonService service,
  }) async {
    try {
      final dto = AppConfig.useMockPartnerData
          ? await _mockService.updateService(service)
          : await _apiService.updateService(
              authToken: account.authToken,
              profileId: account.profileId,
              salonUserId: account.username,
              service: service,
            );
      return Success<SalonService>(dto.toDomain());
    } on AppException catch (error) {
      return Failure<SalonService>(error);
    } catch (error) {
      return Failure<SalonService>(
        NetworkException('Failed to update service.', cause: error),
      );
    }
  }

  @override
  Future<Result<void>> deletePartnerService({
    required PartnerAccount account,
    required String serviceId,
  }) async {
    try {
      if (AppConfig.useMockPartnerData) {
        await _mockService.deleteService(serviceId);
      } else {
        await _apiService.deleteService(
          authToken: account.authToken,
          profileId: account.profileId,
          salonUserId: account.username,
          serviceId: serviceId,
        );
      }
      return const Success<void>(null);
    } on AppException catch (error) {
      return Failure<void>(error);
    } catch (error) {
      return Failure<void>(
        NetworkException('Failed to delete service.', cause: error),
      );
    }
  }

  @override
  Future<Result<PartnerAccount>> updateSalonDetails(
    PartnerAccount account,
  ) async {
    try {
      final dto = AppConfig.useMockPartnerData
          ? await _mockService.updateSalonDetails(account)
          : await _apiService.updateSalonDetails(account);

      await _storageService.savePartnerOwnerJson(dto.toJson());
      return Success<PartnerAccount>(dto.toDomain());
    } on AppException catch (error) {
      return Failure<PartnerAccount>(error);
    } catch (error) {
      return Failure<PartnerAccount>(
        NetworkException('Failed to update salon details.', cause: error),
      );
    }
  }

  @override
  Future<Result<({PartnerAccount account, String message})>> setSalonOpenClose({
    required PartnerAccount account,
    required bool isOpen,
  }) async {
    try {
      final ({bool isOpen, String message}) outcome;
      if (AppConfig.useMockPartnerData) {
        outcome = await _mockService.setSalonOpenClose(isOpen: isOpen);
      } else {
        outcome = await _apiService.setSalonOpenClose(
          authToken: account.authToken,
          profileId: account.profileId,
          isOpen: isOpen,
        );
      }

      final updated = account.copyWith(
        isOpen: outcome.isOpen,
        manualOpenOverride: outcome.isOpen,
      );
      await _storageService.savePartnerOwnerJson(
        PartnerAccountDto.fromDomain(updated).toJson(),
      );
      return Success<({PartnerAccount account, String message})>((
        account: updated,
        message: outcome.message,
      ));
    } on AppException catch (error) {
      return Failure<({PartnerAccount account, String message})>(error);
    } catch (error) {
      return Failure<({PartnerAccount account, String message})>(
        NetworkException('Failed to update salon open status.', cause: error),
      );
    }
  }

  @override
  Future<Result<void>> changePassword({
    required PartnerAccount account,
    required String oldPassword,
    required String newPassword,
    required String confirmPassword,
  }) async {
    try {
      if (AppConfig.useMockPartnerData) {
        await _mockService.changePassword(
          oldPassword: oldPassword,
          newPassword: newPassword,
          confirmPassword: confirmPassword,
        );
      } else {
        await _apiService.changePassword(
          authToken: account.authToken,
          profileId: account.profileId,
          salonUserId: account.username,
          oldPassword: oldPassword,
          newPassword: newPassword,
          confirmPassword: confirmPassword,
        );
      }
      return const Success<void>(null);
    } on AppException catch (error) {
      return Failure<void>(error);
    } catch (error) {
      return Failure<void>(
        NetworkException('Failed to update password.', cause: error),
      );
    }
  }

  @override
  Future<Result<PartnerAccount>> addGalleryImages({
    required PartnerAccount account,
    required List<PartnerGalleryImage> images,
  }) async {
    try {
      final PartnerAccountDto dto;
      if (AppConfig.useMockPartnerData) {
        dto = await _mockService.addGalleryImages(images);
      } else {
        await _apiService.addGalleryImages(
          authToken: account.authToken,
          profileId: account.profileId,
          salonUserId: account.username,
          images: images,
        );
        final updated = account.copyWith(
          galleryImages: <PartnerGalleryImage>[
            ...account.galleryImages,
            ...images,
          ],
        );
        dto = PartnerAccountDto.fromDomain(updated);
      }
      await _storageService.savePartnerOwnerJson(dto.toJson());
      return Success<PartnerAccount>(dto.toDomain());
    } on AppException catch (error) {
      return Failure<PartnerAccount>(error);
    } catch (error) {
      return Failure<PartnerAccount>(
        NetworkException('Failed to upload gallery photos.', cause: error),
      );
    }
  }

  @override
  Future<Result<PartnerBillingReport>> getBilling({
    required PartnerAccount account,
    BillingDateRange dateRange = BillingDateRange.today,
  }) async {
    try {
      final dto = AppConfig.useMockPartnerData
          ? await _mockService.getBilling(dateRange: dateRange.apiValue)
          : await _apiService.fetchBilling(
              authToken: account.authToken,
              profileId: account.profileId,
              dateRange: dateRange.apiValue,
            );
      return Success<PartnerBillingReport>(dto.toDomain());
    } on AppException catch (error) {
      return Failure<PartnerBillingReport>(error);
    } catch (error) {
      return Failure<PartnerBillingReport>(
        NetworkException('Failed to load billing summary.', cause: error),
      );
    }
  }

  @override
  Future<Result<List<QueueEntry>>> getPartnerTokens(
    PartnerAccount account,
  ) async {
    try {
      final dtos = AppConfig.useMockPartnerData
          ? await _mockService.getPartnerTokens()
          : await _apiService.fetchPartnerTokens(
              profileId: account.profileId,
              salonUserId: account.username,
              sequenceNo: account.sequenceNo,
            );
      var assignedNextWaiting = false;
      final entries = <QueueEntry>[];
      for (var i = 0; i < dtos.length; i++) {
        final dto = dtos[i];
        final tokenStatus = QueueTokenStatus.fromApi(dto.status);
        final isNextWaiting =
            !assignedNextWaiting && tokenStatus == QueueTokenStatus.waiting;
        if (isNextWaiting) {
          assignedNextWaiting = true;
        }
        entries.add(
          dto.toDomain(
            index: i,
            isCurrentUser: false,
            estimatedMinutesPerClient: 10,
            isNextWaiting: isNextWaiting,
          ),
        );
      }
      return Success<List<QueueEntry>>(entries);
    } on AppException catch (error) {
      return Failure<List<QueueEntry>>(error);
    } catch (error) {
      return Failure<List<QueueEntry>>(
        NetworkException('Failed to load salon tokens.', cause: error),
      );
    }
  }

  @override
  Future<Result<QueueEntry>> updateTokenStatus({
    required PartnerAccount account,
    required int queuId,
    required QueueTokenStatus status,
  }) async {
    try {
      if (AppConfig.useMockPartnerData) {
        final dto = await _mockService.updateTokenStatus(
          queuId: queuId,
          status: status,
        );
        return Success<QueueEntry>(
          dto.toDomain(
            index: 0,
            isCurrentUser: false,
            estimatedMinutesPerClient: 10,
          ),
        );
      }
      final updatedDto = await _apiService.updateTokenStatus(
        authToken: account.authToken,
        profileId: account.profileId,
        salonUserId: account.username,
        queuId: queuId,
        status: status,
      );
      if (updatedDto != null) {
        return Success<QueueEntry>(
          updatedDto.toDomain(
            index: 0,
            isCurrentUser: false,
            estimatedMinutesPerClient: 10,
          ),
        );
      }
      return Success<QueueEntry>(
        QueueEntry(
          queuId: queuId,
          queuNumber: '',
          visitorName: '',
          gender: '',
          rawStatus: status.apiValue,
          tokenStatus: status,
          orderIndex: 1,
          stage: QueueEntryStage.fromApi(status.apiValue, index: 0),
          estimatedMinutes: 0,
        ),
      );
    } on AppException catch (error) {
      return Failure<QueueEntry>(error);
    } catch (error) {
      return Failure<QueueEntry>(
        NetworkException('Failed to update token status.', cause: error),
      );
    }
  }

  @override
  Future<Result<QueueEntry>> createOwnerToken({
    required PartnerAccount account,
    required CustomerDetails customer,
    List<SalonService> selectedServices = const <SalonService>[],
  }) async {
    try {
      final dto = AppConfig.useMockPartnerData
          ? await _mockService.createOwnerToken(customer)
          : await _apiService.createOwnerToken(
              profileId: account.profileId,
              salonUserId: account.username,
              customer: customer,
              selectedServices: selectedServices,
              minimumDuration: account.minimumDuration,
            );
      return Success<QueueEntry>(
        dto.toDomain(
          index: 0,
          isCurrentUser: false,
          estimatedMinutesPerClient: 10,
        ),
      );
    } on AppException catch (error) {
      return Failure<QueueEntry>(error);
    } catch (error) {
      return Failure<QueueEntry>(
        NetworkException('Failed to create walk-in token.', cause: error),
      );
    }
  }

  @override
  Future<PartnerAccount?> getCachedOwner() async {
    final json = await _storageService.readPartnerOwnerJson();
    if (json == null) return null;
    try {
      return PartnerAccountDto.fromJson(json).toDomain();
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> logoutOwner() => _storageService.clearPartnerOwner();
}
