import '../../core/config/app_config.dart';
import '../../core/error/app_exception.dart';
import '../../core/error/result.dart';
import '../../core/storage/local_storage_service.dart';
import '../../core/utils/formatters.dart';
import '../../domain/models/salon.dart';
import '../../domain/models/salon_service.dart';
import '../../domain/repositories/salon_repository.dart';
import '../models/salon_dto.dart';
import '../models/salon_service_dto.dart';
import '../services/mock_salon_data_service.dart';
import '../services/salon_api_service.dart';

/// Concrete [SalonRepository] coordinating remote JSON-RPC calls, local caching,
/// and optional offline mock mode.
class SalonRepositoryImpl implements SalonRepository {
  /// Creates a [SalonRepositoryImpl] with injected services.
  SalonRepositoryImpl({
    required this._apiService,
    required this._mockService,
    required this._storageService,
  });

  final SalonApiService _apiService;
  final MockSalonDataService _mockService;
  final LocalStorageService _storageService;

  final Map<String, List<SalonService>> _servicesCache =
      <String, List<SalonService>>{};
  int _sessionGeneration = 0;

  bool _isSameSalon(SalonDto previous, SalonDto next) {
    if (previous.profileId > 0 && next.profileId > 0) {
      return previous.profileId == next.profileId;
    }
    final prevUser = previous.salonUserId.trim().toLowerCase();
    final nextUser = next.salonUserId.trim().toLowerCase();
    if (prevUser.isNotEmpty && nextUser.isNotEmpty) {
      return prevUser == nextUser;
    }
    final prevSeq = previous.sequenceNo.trim().toLowerCase();
    final nextSeq = next.sequenceNo.trim().toLowerCase();
    if (prevSeq.isNotEmpty && nextSeq.isNotEmpty) {
      return prevSeq == nextSeq;
    }
    return false;
  }

  bool _matchesServicesOwner(
    Map<String, dynamic> stored, {
    required int profileId,
    required String salonUserId,
    required String sequenceNo,
  }) {
    final storedProfileId = (stored['profile_id'] as num?)?.toInt() ?? 0;
    if (profileId > 0 && storedProfileId > 0) {
      return storedProfileId == profileId;
    }
    final storedUser =
        (stored['salon_user_id'] ?? '').toString().trim().toLowerCase();
    final reqUser = salonUserId.trim().toLowerCase();
    if (reqUser.isNotEmpty && storedUser.isNotEmpty) {
      return reqUser == storedUser;
    }
    final storedSeq =
        (stored['sequence_no'] ?? '').toString().trim().toLowerCase();
    final reqSeq = sequenceNo.trim().toLowerCase();
    if (reqSeq.isNotEmpty && storedSeq.isNotEmpty) {
      return reqSeq == storedSeq;
    }
    return false;
  }

  /// Searches salons by ID, name, or city via `/api/qkaro/salon/search`.
  @override
  Future<Result<List<SalonSearchResult>>> searchSalons(
    String query, {
    int page = 1,
    int limit = 10,
  }) async {
    final trimmed = query.trim();
    if (!AppConfig.useMockData && trimmed.isEmpty) {
      return const Success<List<SalonSearchResult>>(<SalonSearchResult>[]);
    }
    try {
      final dtos = AppConfig.useMockData
          ? await _mockService.searchSalons(trimmed, page: page, limit: limit)
          : await _apiService.searchSalons(trimmed, page: page, limit: limit);
      return Success<List<SalonSearchResult>>(
        dtos.map((dto) => dto.toDomain()).toList(),
      );
    } on NotFoundException {
      return const Success<List<SalonSearchResult>>(<SalonSearchResult>[]);
    } on AppException catch (error) {
      return Failure<List<SalonSearchResult>>(error);
    } catch (error) {
      return Failure<List<SalonSearchResult>>(
        NetworkException('Unable to search salons right now.', cause: error),
      );
    }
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
    final resolvedProfileId = profileId ?? parsed.profileId;
    final resolvedUserId =
        salonUserId.trim().isNotEmpty ? salonUserId.trim() : parsed.salonUserId;
    final resolvedSequenceNo = parsed.sequenceNo;
    final resolvedName = name.trim().isNotEmpty ? name.trim() : parsed.name;

    if ((resolvedProfileId == null || resolvedProfileId <= 0) &&
        resolvedUserId.isEmpty &&
        resolvedSequenceNo.isEmpty) {
      return const Failure<Salon>(
        ValidationException(
          'Please enter a valid salon Profile ID, User ID, or scan a QR code.',
        ),
      );
    }

    try {
      final SalonDto dto;
      if (AppConfig.useMockData) {
        final lookup = resolvedSequenceNo.isNotEmpty
            ? resolvedSequenceNo
            : (resolvedUserId.isNotEmpty
                ? resolvedUserId
                : resolvedProfileId.toString());
        final mockDto = await _mockService.findSalonAbout(lookup);
        if (mockDto == null) {
          return Failure<Salon>(
            NotFoundException(
              'No salon matched "$lookup". Try QK-00002 or maruti@gmail.com.',
              code: 'SALON_NOT_FOUND',
            ),
          );
        }
        dto = mockDto;
      } else {
        var effectiveProfileId = resolvedProfileId;
        var effectiveName = resolvedName;
        var effectiveUserId = resolvedUserId;

        if (effectiveUserId.isNotEmpty &&
            (effectiveName.isEmpty ||
                effectiveProfileId == null ||
                effectiveProfileId <= 0)) {
          try {
            final searchMatch = await _apiService.searchSalon(effectiveUserId);
            if (effectiveProfileId == null || effectiveProfileId <= 0) {
              effectiveProfileId = searchMatch.profileId;
            }
            if (effectiveName.isEmpty) {
              effectiveName = searchMatch.name;
            }
            if (effectiveUserId.isEmpty && searchMatch.salonUserId.isNotEmpty) {
              effectiveUserId = searchMatch.salonUserId;
            }
          } catch (_) {
            // Fall through to direct /about/us call when /search is skipped or misses.
          }
        }

        dto = await _apiService.fetchSalonAbout(
          profileId: effectiveProfileId,
          salonUserId: effectiveUserId,
          sequenceNo: resolvedSequenceNo,
          name: effectiveName,
        );
      }

      // Persist resolved salon locally unless the user reset the session mid-flight.
      // When switching to a different salon, destroy old cached services and token first.
      if (requestGeneration == _sessionGeneration) {
        final previousJson = await _storageService.readSalonJson();
        if (previousJson != null) {
          try {
            final previous = SalonDto.fromJson(previousJson);
            if (!_isSameSalon(previous, dto)) {
              _servicesCache.clear();
              await _storageService.clearSalonServices();
              await _storageService.clearActiveToken();
            }
          } catch (_) {
            // Ignore malformed prior payload and overwrite cleanly.
          }
        }
        await _storageService.saveSalonJson(dto.toJson());
      }
      return Success<Salon>(dto.toDomain());
    } on AppException catch (error) {
      return Failure<Salon>(error);
    } catch (error) {
      return Failure<Salon>(
        NetworkException('Failed to fetch salon details.', cause: error),
      );
    }
  }

  @override
  Future<Salon?> getCachedSalon() async {
    final json = await _storageService.readSalonJson();
    if (json == null) return null;
    try {
      return SalonDto.fromJson(json).toDomain();
    } catch (_) {
      return null;
    }
  }

  @override
  Future<List<SalonService>> getCachedSalonServices({
    required int profileId,
    String salonUserId = '',
    String sequenceNo = '',
  }) async {
    final cacheKey = '$profileId:$salonUserId:$sequenceNo';
    final inMemory = _servicesCache[cacheKey];
    if (inMemory != null) {
      return inMemory;
    }

    final stored = await _storageService.readSalonServicesJson();
    if (stored == null) return const <SalonService>[];
    if (!_matchesServicesOwner(
      stored,
      profileId: profileId,
      salonUserId: salonUserId,
      sequenceNo: sequenceNo,
    )) {
      return const <SalonService>[];
    }

    final rawList = stored['services'];
    if (rawList is! List) return const <SalonService>[];
    final services = rawList
        .whereType<Map<String, dynamic>>()
        .map((item) => SalonServiceDto.fromJson(item).toDomain())
        .toList();
    if (services.isNotEmpty) {
      _servicesCache[cacheKey] = services;
    }
    return services;
  }

  @override
  Future<Result<List<SalonService>>> getSalonServices({
    required int profileId,
    String salonUserId = '',
    String sequenceNo = '',
    bool forceRefresh = false,
  }) async {
    final requestGeneration = _sessionGeneration;
    final cacheKey = '$profileId:$salonUserId:$sequenceNo';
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

    try {
      final dtos = AppConfig.useMockData
          ? await _mockService.getServices()
          : await _apiService.fetchSalonServices(
              profileId: profileId,
              salonUserId: salonUserId,
              sequenceNo: sequenceNo,
            );
      final services = dtos.map((dto) => dto.toDomain()).toList();
      if (requestGeneration == _sessionGeneration) {
        _servicesCache[cacheKey] = services;
        await _storageService.saveSalonServicesJson(
          profileId: profileId,
          salonUserId: salonUserId,
          sequenceNo: sequenceNo,
          services: dtos.map((dto) => dto.toJson()).toList(),
        );
      }
      return Success<List<SalonService>>(services);
    } on AppException catch (error) {
      return Failure<List<SalonService>>(error);
    } catch (error) {
      return Failure<List<SalonService>>(
        NetworkException('Unable to fetch salon services.', cause: error),
      );
    }
  }

  @override
  Future<void> clearSavedSalon() async {
    _sessionGeneration++;
    _servicesCache.clear();
    await _storageService.clearAll();
  }
}
