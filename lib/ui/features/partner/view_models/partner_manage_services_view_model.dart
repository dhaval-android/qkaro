import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/providers.dart';
import '../../../../domain/models/salon_service.dart';

/// Immutable UI state for the Partner Manage Services (Create/Edit/Delete) screen.
class PartnerManageServicesState extends Equatable {
  /// Creates a [PartnerManageServicesState].
  const PartnerManageServicesState({
    this.isLoading = false,
    this.isSaving = false,
    this.services = const <SalonService>[],
    this.errorMessage,
  });

  /// Whether the service list is initially loading.
  final bool isLoading;

  /// Whether a create, update, or delete mutation is running.
  final bool isSaving;

  /// Current list of salon services managed by the owner.
  final List<SalonService> services;

  /// Error message if loading or mutating services fails.
  final String? errorMessage;

  /// Returns an updated copy of [PartnerManageServicesState].
  PartnerManageServicesState copyWith({
    bool? isLoading,
    bool? isSaving,
    List<SalonService>? services,
    String? errorMessage,
    bool clearError = false,
  }) {
    return PartnerManageServicesState(
      isLoading: isLoading ?? this.isLoading,
      isSaving: isSaving ?? this.isSaving,
      services: services ?? this.services,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        isLoading,
        isSaving,
        services,
        errorMessage,
      ];
}

/// ViewModel managing Salon Owner service creation, editing, and deletion.
class PartnerManageServicesViewModel
    extends Notifier<PartnerManageServicesState> {
  @override
  PartnerManageServicesState build() => const PartnerManageServicesState();

  /// Loads the partner's services from [PartnerRepository].
  Future<void> loadServices() async {
    final owner = ref.read(activePartnerOwnerProvider);
    if (owner == null) return;

    state = state.copyWith(isLoading: true, clearError: true);
    final result =
        await ref.read(partnerRepositoryProvider).getPartnerServices(owner);

    result.when(
      onSuccess: (items) {
        state = state.copyWith(isLoading: false, services: items);
      },
      onFailure: (error) {
        state = state.copyWith(isLoading: false, errorMessage: error.message);
      },
    );
  }

  /// Creates a new salon service and appends it to [state.services].
  Future<bool> createService({
    required String name,
    required String description,
    required String iconKey,
    double price = 0.0,
    int approxTime = 30,
    int sequence = 10,
    bool isActive = true,
  }) async {
    final owner = ref.read(activePartnerOwnerProvider);
    if (owner == null || state.isSaving) return false;

    state = state.copyWith(isSaving: true, clearError: true);
    final result = await ref.read(partnerRepositoryProvider).createPartnerService(
          account: owner,
          name: name.trim(),
          description: description.trim(),
          iconKey: iconKey,
          price: price,
          approxTime: approxTime,
          sequence: sequence,
          isActive: isActive,
        );

    return result.when(
      onSuccess: (created) {
        state = state.copyWith(
          isSaving: false,
          services: <SalonService>[...state.services, created],
        );
        return true;
      },
      onFailure: (error) {
        state = state.copyWith(isSaving: false, errorMessage: error.message);
        return false;
      },
    );
  }

  /// Updates an existing [service] and refreshes its entry in [state.services].
  Future<bool> updateService(SalonService service) async {
    final owner = ref.read(activePartnerOwnerProvider);
    if (owner == null || state.isSaving) return false;

    state = state.copyWith(isSaving: true, clearError: true);
    final result = await ref.read(partnerRepositoryProvider).updatePartnerService(
          account: owner,
          service: service,
        );

    return result.when(
      onSuccess: (updated) {
        final next = state.services
            .map((item) => item.id == updated.id ? updated : item)
            .toList();
        state = state.copyWith(isSaving: false, services: next);
        return true;
      },
      onFailure: (error) {
        state = state.copyWith(isSaving: false, errorMessage: error.message);
        return false;
      },
    );
  }

  /// Deletes the service identified by [serviceId].
  Future<bool> deleteService(String serviceId) async {
    final owner = ref.read(activePartnerOwnerProvider);
    if (owner == null || state.isSaving) return false;

    state = state.copyWith(isSaving: true, clearError: true);
    final result = await ref.read(partnerRepositoryProvider).deletePartnerService(
          account: owner,
          serviceId: serviceId,
        );

    return result.when(
      onSuccess: (_) {
        final next =
            state.services.where((item) => item.id != serviceId).toList();
        state = state.copyWith(isSaving: false, services: next);
        return true;
      },
      onFailure: (error) {
        state = state.copyWith(isSaving: false, errorMessage: error.message);
        return false;
      },
    );
  }
}

/// Riverpod provider exposing [PartnerManageServicesViewModel].
final partnerManageServicesViewModelProvider = NotifierProvider<
    PartnerManageServicesViewModel, PartnerManageServicesState>(
  PartnerManageServicesViewModel.new,
);
