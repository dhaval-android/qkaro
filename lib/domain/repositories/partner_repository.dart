import '../../core/error/result.dart';
import '../models/customer_details.dart';
import '../models/live_queue_status.dart';
import '../models/partner_owner.dart';
import '../models/salon_service.dart';

/// Contract for Salon Owner authentication, registration, service management (CRUD),
/// token queue updates, and salon profile updates.
abstract interface class PartnerRepository {
  /// Authenticates an owner using [usernameOrMobile] and [password].
  ///
  /// When [keepRegistered] is `true`, persists the session locally.
  Future<Result<PartnerAccount>> loginOwner({
    required String usernameOrMobile,
    required String password,
    required bool keepRegistered,
  });

  /// Verifies that [username] (`salon_user_id`) is not already registered.
  Future<Result<void>> checkUsernameAvailable(String username);

  /// Submits [request] to complete salon partner registration.
  Future<Result<PartnerAccount>> registerSalon({
    required PartnerRegistrationRequest request,
  });

  /// Creates a walk-in token on behalf of the salon owner (empty `{}` when no
  /// services are selected).
  Future<Result<QueueEntry>> createOwnerToken({
    required PartnerAccount account,
    required CustomerDetails customer,
    List<SalonService> selectedServices = const <SalonService>[],
  });

  /// Fetches live operational dashboard metrics for [account].
  Future<Result<PartnerDashboardStats>> getDashboardStats(
    PartnerAccount account,
  );

  /// Fetches the list of services managed by the partner [account].
  Future<Result<List<SalonService>>> getPartnerServices(PartnerAccount account);

  /// Creates a new salon service for [account].
  Future<Result<SalonService>> createPartnerService({
    required PartnerAccount account,
    required String name,
    required String description,
    required String iconKey,
    double price = 0.0,
    int approxTime = 30,
    int sequence = 10,
    bool isActive = true,
  });

  /// Updates an existing [service] owned by [account].
  Future<Result<SalonService>> updatePartnerService({
    required PartnerAccount account,
    required SalonService service,
  });

  /// Deletes the service identified by [serviceId] for [account].
  Future<Result<void>> deletePartnerService({
    required PartnerAccount account,
    required String serviceId,
  });

  /// Saves updated salon profile details for [account] and persists locally.
  Future<Result<PartnerAccount>> updateSalonDetails(PartnerAccount account);

  /// Toggles whether the salon is manually open or closed via
  /// `/api/qkaro/salon/opne/close` and persists the updated status locally.
  Future<Result<({PartnerAccount account, String message})>> setSalonOpenClose({
    required PartnerAccount account,
    required bool isOpen,
  });

  /// Changes the authenticated salon owner's account password.
  Future<Result<void>> changePassword({
    required PartnerAccount account,
    required String oldPassword,
    required String newPassword,
    required String confirmPassword,
  });

  /// Uploads gallery photos for [account] and returns the updated account.
  Future<Result<PartnerAccount>> addGalleryImages({
    required PartnerAccount account,
    required List<PartnerGalleryImage> images,
  });

  /// Fetches salon billing totals and transaction history for [dateRange].
  Future<Result<PartnerBillingReport>> getBilling({
    required PartnerAccount account,
    BillingDateRange dateRange = BillingDateRange.today,
  });

  /// Fetches the salon's walk-in tokens with their current server statuses.
  Future<Result<List<QueueEntry>>> getPartnerTokens(PartnerAccount account);

  /// Updates a booked walk-in token (`queu_id`) to [status]
  /// (`waiting`, `running`, `visited`, `cancelled`).
  Future<Result<QueueEntry>> updateTokenStatus({
    required PartnerAccount account,
    required int queuId,
    required QueueTokenStatus status,
  });

  /// Returns a persisted [PartnerAccount] when the device was kept registered.
  Future<PartnerAccount?> getCachedOwner();

  /// Signs out the salon owner and clears local partner session data.
  Future<void> logoutOwner();
}
