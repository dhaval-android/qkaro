import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/providers.dart';
import '../../../../core/error/result.dart';
import '../../../../domain/models/salon.dart';
import '../../live_token_status/view_models/live_token_status_view_model.dart';
import '../../salon_detail/view_models/salon_detail_view_model.dart';
import '../../select_services/view_models/select_services_view_model.dart';

/// Immutable UI state for the Scan QR / Enter Salon Code screen.
class ScanQrState extends Equatable {
  /// Creates a [ScanQrState].
  const ScanQrState({
    this.isTorchEnabled = false,
    this.isCameraPaused = false,
    this.isSubmitting = false,
    this.errorMessage,
    this.resolvedSalon,
  });

  /// Whether the device camera torch/flash is currently active.
  final bool isTorchEnabled;

  /// Whether live QR scanning is paused while resolving a code.
  final bool isCameraPaused;

  /// Whether a salon lookup request is in flight.
  final bool isSubmitting;

  /// Validation or lookup failure message shown to the user.
  final String? errorMessage;

  /// Resolved salon object when lookup succeeds.
  final Salon? resolvedSalon;

  /// Returns an updated copy of [ScanQrState].
  ScanQrState copyWith({
    bool? isTorchEnabled,
    bool? isCameraPaused,
    bool? isSubmitting,
    String? errorMessage,
    bool clearError = false,
    Salon? resolvedSalon,
    bool clearResolvedSalon = false,
  }) {
    return ScanQrState(
      isTorchEnabled: isTorchEnabled ?? this.isTorchEnabled,
      isCameraPaused: isCameraPaused ?? this.isCameraPaused,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      resolvedSalon:
          clearResolvedSalon ? null : (resolvedSalon ?? this.resolvedSalon),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        isTorchEnabled,
        isCameraPaused,
        isSubmitting,
        errorMessage,
        resolvedSalon,
      ];
}

/// ViewModel managing QR scanning, flashlight toggle, and `/salon/about/us` lookup.
class ScanQrViewModel extends Notifier<ScanQrState> {
  @override
  ScanQrState build() => const ScanQrState();

  /// Toggles the flashlight state flag reflected in the scanner header UI.
  void toggleTorch() {
    state = state.copyWith(isTorchEnabled: !state.isTorchEnabled);
  }

  /// Clears any previously displayed lookup or validation error message.
  void clearError() {
    if (state.errorMessage != null) {
      state = state.copyWith(clearError: true);
    }
  }

  /// Searches salons by ID, salon user ID, name, or city with pagination.
  Future<Result<List<SalonSearchResult>>> searchSalons(
    String query, {
    int page = 1,
    int limit = 10,
  }) {
    return ref.read(salonRepositoryProvider).searchSalons(
          query,
          page: page,
          limit: limit,
        );
  }

  /// Resolves [rawCode] (plus optional [salonName], [profileId], and
  /// [salonUserId]) via `/api/qkaro/salon/about/us`.
  ///
  /// Persists the resolved [Salon] locally via the repository, updates
  /// [activeSalonProvider], and returns it for navigation.
  Future<Salon?> resolveSalonCode(
    String rawCode, {
    String salonName = '',
    int? profileId,
    String salonUserId = '',
  }) async {
    if (state.isSubmitting) return null;

    state = state.copyWith(
      isSubmitting: true,
      isCameraPaused: true,
      clearError: true,
      clearResolvedSalon: true,
    );

    final repository = ref.read(salonRepositoryProvider);
    final result = await repository.fetchSalonAbout(
      profileId: profileId,
      salonUserId: salonUserId,
      sequenceNo: rawCode,
      name: salonName,
    );

    return result.when(
      onSuccess: (salon) {
        final previousSalon = ref.read(activeSalonProvider);
        final switchedSalon = previousSalon == null ||
            (previousSalon.profileId > 0 &&
                salon.profileId > 0 &&
                previousSalon.profileId != salon.profileId) ||
            (previousSalon.salonUserId.isNotEmpty &&
                salon.salonUserId.isNotEmpty &&
                previousSalon.salonUserId.toLowerCase() !=
                    salon.salonUserId.toLowerCase());
        if (switchedSalon) {
          ref.read(activeTokenBookingProvider.notifier).clear();
          ref.read(selectServicesViewModelProvider.notifier).reset();
          ref.read(liveTokenStatusViewModelProvider.notifier).reset();
        }
        ref.read(activeSalonProvider.notifier).setSalon(salon);
        markSalonSynced(salon, about: true, services: true);
        ref.invalidate(salonByCodeProvider);
        // Immediately warm the new salon's services in offline storage & memory.
        repository
            .getSalonServices(
              profileId: salon.profileId,
              salonUserId: salon.salonUserId,
              sequenceNo: salon.sequenceNo,
              forceRefresh: true,
            )
            .then((servicesRes) {
          if (!ref.mounted) return;
          servicesRes.when(
            onSuccess: (services) {
              markSalonSynced(salon, services: true);
              ref
                  .read(selectServicesViewModelProvider.notifier)
                  .applyBackgroundServices(salon, services);
            },
            onFailure: (_) {},
          );
        });
        state = state.copyWith(
          isSubmitting: false,
          isCameraPaused: false,
          resolvedSalon: salon,
        );
        return salon;
      },
      onFailure: (error) {
        state = state.copyWith(
          isSubmitting: false,
          isCameraPaused: false,
          errorMessage: error.message,
        );
        return null;
      },
    );
  }
}

/// Riverpod provider exposing [ScanQrViewModel] and [ScanQrState].
final scanQrViewModelProvider =
    NotifierProvider<ScanQrViewModel, ScanQrState>(ScanQrViewModel.new);
