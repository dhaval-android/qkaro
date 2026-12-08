import '../../core/error/result.dart';
import '../models/salon.dart';
import '../models/salon_service.dart';

/// Contract for fetching, caching, and resetting salon profiles and services.
abstract interface class SalonRepository {
  /// Searches salons by ID, name, or city via `/api/qkaro/salon/search`.
  Future<Result<List<SalonSearchResult>>> searchSalons(
    String query, {
    int page = 1,
    int limit = 10,
  });

  /// Fetches salon details via `/api/qkaro/salon/about/us` and caches them locally.
  Future<Result<Salon>> fetchSalonAbout({
    int? profileId,
    String salonUserId = '',
    String sequenceNo = '',
    String name = '',
  });

  /// Returns the locally cached [Salon] from previous sessions, or `null` if none.
  Future<Salon?> getCachedSalon();

  /// Returns cached offline services for the matching salon, or empty if none.
  Future<List<SalonService>> getCachedSalonServices({
    required int profileId,
    String salonUserId = '',
    String sequenceNo = '',
  });

  /// Fetches the services catalog via `/api/qkaro/salon/service` and persists
  /// them offline. Set [forceRefresh] to bypass cached entries and fetch fresh
  /// data from the backend.
  Future<Result<List<SalonService>>> getSalonServices({
    required int profileId,
    String salonUserId = '',
    String sequenceNo = '',
    bool forceRefresh = false,
  });

  /// Clears locally persisted salon, services, and active token data on user reset.
  Future<void> clearSavedSalon();
}
