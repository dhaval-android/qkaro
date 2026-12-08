import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/providers.dart';
import '../../../../domain/models/salon.dart';
import '../../../../domain/models/salon_service.dart';
import '../../salon_detail/view_models/salon_detail_view_model.dart';

/// Immutable UI state for the Our Services / Select Services screen.
class SelectServicesState extends Equatable {
  /// Creates a [SelectServicesState].
  const SelectServicesState({
    this.isLoading = false,
    this.errorMessage,
    this.services = const <SalonService>[],
    this.selectedIds = const <String>{},
    this.activeCategory = ServiceCategory.all,
  });

  /// Whether the service catalog is currently loading.
  final bool isLoading;

  /// Error message if loading services fails.
  final String? errorMessage;

  /// Full list of services offered by the salon.
  final List<SalonService> services;

  /// Set of optionally highlighted/selected service IDs.
  final Set<String> selectedIds;

  /// Currently selected category filter chip (when categories are present).
  final ServiceCategory activeCategory;

  /// Whether any service carries explicit category metadata.
  bool get hasCategories => services.any((service) => service.category != null);

  /// Services filtered by [activeCategory] when categories exist.
  List<SalonService> get filteredServices {
    if (!hasCategories || activeCategory == ServiceCategory.all) {
      return services;
    }
    return services
        .where((service) => service.category == activeCategory)
        .toList();
  }

  /// List of selected [SalonService] items in catalog order.
  List<SalonService> get selectedServices =>
      services.where((service) => selectedIds.contains(service.id)).toList();

  /// Returns an updated copy of [SelectServicesState].
  SelectServicesState copyWith({
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
    List<SalonService>? services,
    Set<String>? selectedIds,
    ServiceCategory? activeCategory,
  }) {
    return SelectServicesState(
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      services: services ?? this.services,
      selectedIds: selectedIds ?? this.selectedIds,
      activeCategory: activeCategory ?? this.activeCategory,
    );
  }

  @override
  List<Object?> get props => <Object?>[
        isLoading,
        errorMessage,
        services,
        selectedIds,
        activeCategory,
      ];
}

/// ViewModel loading `/api/qkaro/salon/service` items with offline caching and
/// silent background refresh.
class SelectServicesViewModel extends Notifier<SelectServicesState> {
  String? _loadedKey;
  String? _inFlightKey;

  @override
  SelectServicesState build() => const SelectServicesState();

  /// Loads cached services for [salon] immediately when stored offline, then
  /// refreshes from `POST /api/qkaro/salon/service` when stale or forced.
  Future<void> loadServices(Salon salon, {bool forceRefresh = false}) async {
    final key = '${salon.profileId}:${salon.salonUserId}:${salon.sequenceNo}';
    if (!forceRefresh && _loadedKey == key && state.services.isNotEmpty) {
      return;
    }
    if (!forceRefresh && _inFlightKey == key) {
      return;
    }
    _loadedKey = key;

    final repository = ref.read(salonRepositoryProvider);
    final cached = await repository.getCachedSalonServices(
      profileId: salon.profileId,
      salonUserId: salon.salonUserId,
      sequenceNo: salon.sequenceNo,
    );
    if (_loadedKey != key) return;

    if (cached.isNotEmpty) {
      state = state.copyWith(
        isLoading: false,
        services: cached,
        clearError: true,
      );
      if (!forceRefresh && wasSalonServicesRecentlySynced(salon)) {
        return;
      }
    } else if (state.services.isEmpty) {
      state = state.copyWith(isLoading: true, clearError: true);
    }

    _inFlightKey = key;
    final result = await repository.getSalonServices(
      profileId: salon.profileId,
      salonUserId: salon.salonUserId,
      sequenceNo: salon.sequenceNo,
      forceRefresh: true,
    );
    if (_inFlightKey == key) {
      _inFlightKey = null;
    }
    if (_loadedKey != key) return;

    result.when(
      onSuccess: (services) {
        markSalonSynced(salon, services: true);
        final validIds = services.map((s) => s.id).toSet();
        final preservedSelection = state.selectedIds
            .where((id) => validIds.contains(id))
            .toSet();
        state = state.copyWith(
          isLoading: false,
          services: services,
          selectedIds: preservedSelection,
          clearError: true,
        );
      },
      onFailure: (error) {
        // Keep displaying cached offline services when a background sync fails.
        if (state.services.isNotEmpty) {
          state = state.copyWith(isLoading: false, clearError: true);
        } else {
          state = state.copyWith(
            isLoading: false,
            errorMessage: error.message,
          );
        }
      },
    );
  }

  /// Syncs background-refreshed services into state when they match the active salon.
  void applyBackgroundServices(Salon salon, List<SalonService> services) {
    final key = '${salon.profileId}:${salon.salonUserId}:${salon.sequenceNo}';
    if (_loadedKey != null && _loadedKey != key) return;
    _loadedKey = key;
    final validIds = services.map((s) => s.id).toSet();
    final preservedSelection =
        state.selectedIds.where((id) => validIds.contains(id)).toSet();
    state = state.copyWith(
      isLoading: false,
      services: services,
      selectedIds: preservedSelection,
      clearError: true,
    );
  }

  /// Switches the active filter chip to [category].
  void selectCategory(ServiceCategory category) {
    state = state.copyWith(activeCategory: category);
  }

  /// Toggles optional selection highlight for [serviceId].
  void toggleService(String serviceId) {
    final updated = Set<String>.from(state.selectedIds);
    if (updated.contains(serviceId)) {
      updated.remove(serviceId);
    } else {
      updated.add(serviceId);
    }
    state = state.copyWith(selectedIds: updated);
  }

  /// Adds [serviceId] to [SelectServicesState.selectedIds].
  void addService(String serviceId) {
    if (state.selectedIds.contains(serviceId)) return;
    state = state.copyWith(
      selectedIds: <String>{...state.selectedIds, serviceId},
    );
  }

  /// Removes [serviceId] from [SelectServicesState.selectedIds].
  void removeService(String serviceId) {
    if (!state.selectedIds.contains(serviceId)) return;
    final updated = Set<String>.from(state.selectedIds)..remove(serviceId);
    state = state.copyWith(selectedIds: updated);
  }

  /// Resets selection state when switching salons.
  void reset() {
    _loadedKey = null;
    _inFlightKey = null;
    state = const SelectServicesState();
  }
}

/// Riverpod provider exposing [SelectServicesViewModel] and [SelectServicesState].
final selectServicesViewModelProvider =
    NotifierProvider<SelectServicesViewModel, SelectServicesState>(
  SelectServicesViewModel.new,
);
