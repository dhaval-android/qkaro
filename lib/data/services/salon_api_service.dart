import '../../core/network/api_client.dart';
import '../../core/network/api_endpoints.dart';
import '../models/salon_dto.dart';
import '../models/salon_service_dto.dart';

/// Stateless JSON-RPC API service wrapping QKaro salon lookup and service endpoints.
class SalonApiService {
  /// Creates a [SalonApiService] backed by [this._apiClient].
  const SalonApiService({required this._apiClient});

  final ApiClient _apiClient;

  /// Calls `POST /api/qkaro/salon/about/us` passing `profile_id` and `salon_user_id`
  /// when available, and returns the parsed [SalonDto].
  Future<SalonDto> fetchSalonAbout({
    int? profileId,
    String salonUserId = '',
    String sequenceNo = '',
    String name = '',
  }) async {
    final response = await _apiClient.postJsonRpc(
      ApiEndpoints.salonAboutUs,
      params: <String, dynamic>{
        if (profileId != null && profileId > 0) 'profile_id': profileId,
        if (salonUserId.trim().isNotEmpty) 'salon_user_id': salonUserId.trim(),
        if (sequenceNo.trim().isNotEmpty) 'sequence_no': sequenceNo.trim(),
        if (name.trim().isNotEmpty) 'name': name.trim(),
      },
    );

    final aboutData = response['about_data'];
    if (aboutData is! Map<String, dynamic>) {
      throw const FormatException('Missing about_data in salon response.');
    }
    return SalonDto.fromJson(aboutData);
  }

  /// Calls `POST /api/qkaro/salon/search` using [salonUserId] and parses `profile_data`.
  Future<SalonSearchProfileDto> searchSalon(String salonUserId) async {
    final results = await searchSalons(salonUserId);
    if (results.isEmpty) {
      throw const FormatException(
        'Missing profile_data in salon search response.',
      );
    }
    return results.first;
  }

  /// Calls `POST /api/qkaro/salon/search` matching by salon ID, name, or city
  /// with pagination ([page] and [limit]).
  Future<List<SalonSearchProfileDto>> searchSalons(
    String query, {
    int page = 1,
    int limit = 10,
  }) async {
    final trimmed = query.trim();
    final response = await _apiClient.postJsonRpc(
      ApiEndpoints.salonSearch,
      method: 'call',
      params: <String, dynamic>{
        'search_key': trimmed,
        'page': page,
        'limit': limit,
      },
    );

    final rawData =
        response['profile_data'] ??
        response['salon_list'] ??
        response['profile_list'] ??
        response['salon_data'] ??
        response['salons'] ??
        response['data'];

    if (rawData is Map<String, dynamic>) {
      return <SalonSearchProfileDto>[SalonSearchProfileDto.fromJson(rawData)];
    }
    if (rawData is List<dynamic>) {
      return rawData
          .whereType<Map<String, dynamic>>()
          .map(SalonSearchProfileDto.fromJson)
          .toList();
    }
    throw const FormatException(
      'Missing profile_data in salon search response.',
    );
  }

  /// Calls `POST /api/qkaro/salon/service` passing `profile_id` and `salon_user_id`
  /// when available, returning parsed [SalonServiceDto] items.
  Future<List<SalonServiceDto>> fetchSalonServices({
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
    if (rawList is! List<dynamic>) {
      return const <SalonServiceDto>[];
    }
    return rawList
        .whereType<Map<String, dynamic>>()
        .map(SalonServiceDto.fromJson)
        .toList();
  }
}
