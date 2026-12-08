import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/di/providers.dart';
import '../../../../domain/models/live_queue_status.dart';
import '../../../../domain/models/salon.dart';

/// Immutable UI state for the Live Token Status screen.
class LiveTokenStatusState extends Equatable {
  /// Creates a [LiveTokenStatusState].
  const LiveTokenStatusState({
    this.isLoading = false,
    this.isRefreshing = false,
    this.recentlyUpdated = false,
    this.status,
    this.errorMessage,
  });

  /// Whether the initial queue snapshot is loading.
  final bool isLoading;

  /// Whether a manual or background refresh is currently running.
  final bool isRefreshing;

  /// Short-lived flag showing `"Updated Just Now!"` feedback on the refresh CTA.
  final bool recentlyUpdated;

  /// Latest live queue snapshot.
  final LiveQueueStatus? status;

  /// Error message if queue sync fails.
  final String? errorMessage;

  /// Returns an updated copy of [LiveTokenStatusState].
  LiveTokenStatusState copyWith({
    bool? isLoading,
    bool? isRefreshing,
    bool? recentlyUpdated,
    LiveQueueStatus? status,
    String? errorMessage,
    bool clearError = false,
  }) {
    return LiveTokenStatusState(
      isLoading: isLoading ?? this.isLoading,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      recentlyUpdated: recentlyUpdated ?? this.recentlyUpdated,
      status: status ?? this.status,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        isLoading,
        isRefreshing,
        recentlyUpdated,
        status,
        errorMessage,
      ];
}

/// ViewModel managing `/api/qkaro/salon/live_status` polling and manual refresh.
class LiveTokenStatusViewModel extends Notifier<LiveTokenStatusState> {
  Timer? _pollTimer;
  Timer? _feedbackTimer;
  String? _activeKey;
  Salon? _activeSalon;

  @override
  LiveTokenStatusState build() {
    ref.onDispose(() {
      _pollTimer?.cancel();
      _feedbackTimer?.cancel();
    });
    return const LiveTokenStatusState();
  }

  /// Loads initial live queue status for [salon] and starts 15s polling.
  Future<void> initialize(Salon salon) async {
    final activeBooking = ref.read(activeTokenBookingProvider);
    final key =
        '${salon.profileId}:${salon.sequenceNo}:${activeBooking?.queuId ?? 0}:${activeBooking?.queuNumber ?? ''}';
    if (_activeKey == key && state.status != null) {
      return;
    }
    _activeKey = key;
    _activeSalon = salon;
    await _fetchQueue(salon: salon, isInitialLoad: true);
    _startPolling(salon);
  }

  /// Triggers an immediate manual queue refresh with `"Updated Just Now!"` feedback.
  Future<void> refreshStatus() async {
    final salon = _activeSalon ?? ref.read(activeSalonProvider);
    if (salon == null || state.isRefreshing) return;

    await _fetchQueue(salon: salon, isInitialLoad: false);
    if (state.errorMessage == null) {
      state = state.copyWith(recentlyUpdated: true);
      _feedbackTimer?.cancel();
      _feedbackTimer = Timer(const Duration(seconds: 2), () {
        state = state.copyWith(recentlyUpdated: false);
      });
    }
  }

  /// Starts the background polling timer for automatic queue updates.
  void _startPolling(Salon salon) {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(AppConfig.liveQueuePollInterval, (_) {
      _fetchQueue(salon: salon, isInitialLoad: false);
    });
  }

  /// Resets polling and clears cached queue state when switching salons.
  void reset() {
    _pollTimer?.cancel();
    _feedbackTimer?.cancel();
    _activeKey = null;
    _activeSalon = null;
    state = const LiveTokenStatusState();
  }

  /// Executes the repository fetch and updates [state].
  Future<void> _fetchQueue({
    required Salon salon,
    required bool isInitialLoad,
  }) async {
    state = state.copyWith(
      isLoading: isInitialLoad,
      isRefreshing: !isInitialLoad,
      clearError: true,
    );

    final activeBooking = ref.read(activeTokenBookingProvider);
    final repository = ref.read(tokenRepositoryProvider);

    final result = await repository.getLiveQueueStatus(
      salon: salon,
      activeBooking: activeBooking,
    );

    result.when(
      onSuccess: (queueStatus) {
        state = state.copyWith(
          isLoading: false,
          isRefreshing: false,
          status: queueStatus,
        );
      },
      onFailure: (error) {
        state = state.copyWith(
          isLoading: false,
          isRefreshing: false,
          errorMessage: error.message,
        );
      },
    );
  }
}

/// Riverpod provider exposing [LiveTokenStatusViewModel].
final liveTokenStatusViewModelProvider =
    NotifierProvider<LiveTokenStatusViewModel, LiveTokenStatusState>(
  LiveTokenStatusViewModel.new,
);
