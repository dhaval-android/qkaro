import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/partner_repository_impl.dart';
import '../../data/repositories/salon_repository_impl.dart';
import '../../data/repositories/token_repository_impl.dart';
import '../../data/services/mock_partner_data_service.dart';
import '../../data/services/mock_salon_data_service.dart';
import '../../data/services/partner_api_service.dart';
import '../../data/services/salon_api_service.dart';
import '../../data/services/token_api_service.dart';
import '../../domain/models/partner_owner.dart';
import '../../domain/models/salon.dart';
import '../../domain/models/token_booking.dart';
import '../../domain/repositories/partner_repository.dart';
import '../../domain/repositories/salon_repository.dart';
import '../../domain/repositories/token_repository.dart';
import '../network/api_client.dart';
import '../notifications/fcm_notification_service.dart';
import '../payment/razorpay_checkout_service.dart';
import '../storage/local_storage_service.dart';

/// Provides the singleton [ApiClient] instance used across remote JSON-RPC services.
final apiClientProvider = Provider<ApiClient>((ref) {
  return ApiClient();
});

/// Provides the [FirebaseFcmService] handling FCM token lifecycle & messages.
final fcmServiceProvider = Provider<FirebaseFcmService>((ref) {
  final service = FirebaseFcmService();
  ref.onDispose(service.dispose);
  return service;
});

/// Provides [FcmTokenProvider] so repositories & tests can inject or stub FCM tokens.
final fcmTokenProvider = Provider<FcmTokenProvider>((ref) {
  return ref.watch(fcmServiceProvider);
});

/// Provides the Razorpay checkout gateway for customer token payments.
final razorpayCheckoutServiceProvider = Provider<RazorpayCheckoutGateway>((ref) {
  return const LiveRazorpayCheckoutGateway();
});

/// Provides the local persistence service backed by `SharedPreferences`.
final localStorageServiceProvider = Provider<LocalStorageService>((ref) {
  return LocalStorageService();
});

/// Provides the deterministic mock data service for customer offline tests.
final mockSalonDataServiceProvider = Provider<MockSalonDataService>((ref) {
  return MockSalonDataService();
});

/// Provides the deterministic mock data service for partner portal flows.
final mockPartnerDataServiceProvider = Provider<MockPartnerDataService>((ref) {
  return MockPartnerDataService();
});

/// Provides the remote [SalonApiService].
final salonApiServiceProvider = Provider<SalonApiService>((ref) {
  return SalonApiService(apiClient: ref.watch(apiClientProvider));
});

/// Provides the remote [TokenApiService].
final tokenApiServiceProvider = Provider<TokenApiService>((ref) {
  return TokenApiService(apiClient: ref.watch(apiClientProvider));
});

/// Provides the remote [PartnerApiService].
final partnerApiServiceProvider = Provider<PartnerApiService>((ref) {
  return PartnerApiService(apiClient: ref.watch(apiClientProvider));
});

/// Provides the [SalonRepository] implementation.
final salonRepositoryProvider = Provider<SalonRepository>((ref) {
  return SalonRepositoryImpl(
    apiService: ref.watch(salonApiServiceProvider),
    mockService: ref.watch(mockSalonDataServiceProvider),
    storageService: ref.watch(localStorageServiceProvider),
  );
});

/// Provides the [TokenRepository] implementation.
final tokenRepositoryProvider = Provider<TokenRepository>((ref) {
  return TokenRepositoryImpl(
    apiService: ref.watch(tokenApiServiceProvider),
    mockService: ref.watch(mockSalonDataServiceProvider),
    storageService: ref.watch(localStorageServiceProvider),
    fcmTokenProvider: ref.watch(fcmTokenProvider),
  );
});

/// Provides the [PartnerRepository] implementation.
final partnerRepositoryProvider = Provider<PartnerRepository>((ref) {
  return PartnerRepositoryImpl(
    apiService: ref.watch(partnerApiServiceProvider),
    mockService: ref.watch(mockPartnerDataServiceProvider),
    storageService: ref.watch(localStorageServiceProvider),
    fcmTokenProvider: ref.watch(fcmTokenProvider),
  );
});

/// Notifier holding the currently active [Salon] for customer booking flows.
class ActiveSalonNotifier extends Notifier<Salon?> {
  @override
  Salon? build() => null;

  /// Updates the active [salon] once resolved or hydrated from local storage.
  void setSalon(Salon salon) {
    state = salon;
  }

  /// Clears the active salon state when the user resets/switches salons.
  void clear() {
    state = null;
  }
}

/// Shared provider storing the currently active [Salon].
final activeSalonProvider = NotifierProvider<ActiveSalonNotifier, Salon?>(
  ActiveSalonNotifier.new,
);

/// Notifier holding the most recently booked [TokenBooking] confirmation slip.
class ActiveTokenBookingNotifier extends Notifier<TokenBooking?> {
  @override
  TokenBooking? build() => null;

  /// Stores the confirmed [booking] for confirmation and live queue matching.
  void setBooking(TokenBooking booking) {
    state = booking;
  }

  /// Clears the stored token booking.
  void clear() {
    state = null;
  }
}

/// Shared provider storing the user's latest [TokenBooking].
final activeTokenBookingProvider =
    NotifierProvider<ActiveTokenBookingNotifier, TokenBooking?>(
  ActiveTokenBookingNotifier.new,
);

/// Notifier holding the authenticated [PartnerAccount] when signed into Partner Portal.
class ActivePartnerOwnerNotifier extends Notifier<PartnerAccount?> {
  @override
  PartnerAccount? build() => null;

  /// Stores the authenticated [account].
  void setOwner(PartnerAccount account) {
    state = account;
  }

  /// Clears the authenticated partner session on logout.
  void clear() {
    state = null;
  }
}

/// Shared provider storing the logged-in [PartnerAccount].
final activePartnerOwnerProvider =
    NotifierProvider<ActivePartnerOwnerNotifier, PartnerAccount?>(
  ActivePartnerOwnerNotifier.new,
);

/// Startup session snapshot returned by [bootstrapSessionProvider].
class BootstrapSessionResult {
  /// Creates a [BootstrapSessionResult].
  const BootstrapSessionResult({this.partnerOwner, this.customerSalon});

  /// Restored authenticated partner account, if device stayed registered.
  final PartnerAccount? partnerOwner;

  /// Restored customer salon, if previously scanned.
  final Salon? customerSalon;
}

/// Startup bootstrap provider restoring any locally saved partner or customer session.
final bootstrapSessionProvider = FutureProvider<BootstrapSessionResult>((ref) async {
  final partnerRepo = ref.read(partnerRepositoryProvider);
  final salonRepo = ref.read(salonRepositoryProvider);
  final tokenRepo = ref.read(tokenRepositoryProvider);

  final cachedOwner = await partnerRepo.getCachedOwner();
  if (cachedOwner != null) {
    ref.read(activePartnerOwnerProvider.notifier).setOwner(cachedOwner);
    return BootstrapSessionResult(partnerOwner: cachedOwner);
  }

  final cachedSalon = await salonRepo.getCachedSalon();
  final cachedToken = await tokenRepo.getCachedActiveToken();

  if (cachedToken != null) {
    ref.read(activeTokenBookingProvider.notifier).setBooking(cachedToken);
  }
  if (cachedSalon != null) {
    ref.read(activeSalonProvider.notifier).setSalon(cachedSalon);
  }
  return BootstrapSessionResult(customerSalon: cachedSalon);
});
