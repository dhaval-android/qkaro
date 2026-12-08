import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/providers.dart';
import '../../../../core/error/app_exception.dart';
import '../../../../core/error/result.dart';
import '../../../../domain/models/customer_details.dart';
import '../../../../domain/models/live_queue_status.dart';
import '../../../../domain/models/salon_service.dart';
import 'partner_dashboard_view_model.dart';

/// Filter pills available on the Partner Token Queue Management screen.
enum PartnerTokenFilter {
  /// Displays all tokens returned by the server.
  all('All', null),

  /// Shows tokens currently waiting (`waiting`).
  waiting('Waiting', QueueTokenStatus.waiting),

  /// Shows tokens currently live / running (`running`).
  running('Running', QueueTokenStatus.running),

  /// Shows completed / visited tokens (`visited`).
  visited('Visited', QueueTokenStatus.visited),

  /// Shows cancelled tokens (`cancelled`).
  cancelled('Cancelled', QueueTokenStatus.cancelled);

  const PartnerTokenFilter(this.label, this.status);

  /// Chip title rendered in the filter bar.
  final String label;

  /// Matching server [QueueTokenStatus], or `null` for [all].
  final QueueTokenStatus? status;
}

/// Immutable UI state for the Partner Token Queue Management screen.
class PartnerTokensState extends Equatable {
  /// Creates a [PartnerTokensState].
  const PartnerTokensState({
    this.isLoading = false,
    this.updatingTokenId,
    this.selectedFilter = PartnerTokenFilter.all,
    this.tokens = const <QueueEntry>[],
    this.errorMessage,
  });

  /// Whether the initial or full list refresh is running.
  final bool isLoading;

  /// ID (`queu_id`) of the token currently submitting a status update, if any.
  final int? updatingTokenId;

  /// Currently selected status filter chip.
  final PartnerTokenFilter selectedFilter;

  /// Full list of tokens fetched from the server.
  final List<QueueEntry> tokens;

  /// Error message shown if loading fails.
  final String? errorMessage;

  /// Tokens filtered by [selectedFilter].
  List<QueueEntry> get filteredTokens {
    final target = selectedFilter.status;
    if (target == null) return tokens;
    return tokens.where((t) => t.tokenStatus == target).toList();
  }

  /// Counts tokens matching [filter].
  int countFor(PartnerTokenFilter filter) {
    final target = filter.status;
    if (target == null) return tokens.length;
    return tokens.where((t) => t.tokenStatus == target).length;
  }

  /// Returns an updated copy of [PartnerTokensState].
  PartnerTokensState copyWith({
    bool? isLoading,
    int? updatingTokenId,
    bool clearUpdatingTokenId = false,
    PartnerTokenFilter? selectedFilter,
    List<QueueEntry>? tokens,
    String? errorMessage,
    bool clearError = false,
  }) {
    return PartnerTokensState(
      isLoading: isLoading ?? this.isLoading,
      updatingTokenId: clearUpdatingTokenId
          ? null
          : (updatingTokenId ?? this.updatingTokenId),
      selectedFilter: selectedFilter ?? this.selectedFilter,
      tokens: tokens ?? this.tokens,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        isLoading,
        updatingTokenId,
        selectedFilter,
        tokens,
        errorMessage,
      ];
}

/// ViewModel managing the Salon Owner's walk-in token queue and status changes.
class PartnerTokensViewModel extends Notifier<PartnerTokensState> {
  DateTime? _lastLoadedAt;

  @override
  PartnerTokensState build() => const PartnerTokensState();

  /// Loads all tokens for the signed-in partner salon.
  Future<void> loadTokens({bool forceRefresh = false}) async {
    final owner = ref.read(activePartnerOwnerProvider);
    if (owner == null || state.isLoading) return;
    if (!forceRefresh &&
        state.tokens.isNotEmpty &&
        _lastLoadedAt != null &&
        DateTime.now().difference(_lastLoadedAt!) <
            const Duration(seconds: 10)) {
      return;
    }

    state = state.copyWith(isLoading: true, clearError: true);
    final result = await ref.read(partnerRepositoryProvider).getPartnerTokens(
          owner,
        );

    result.when(
      onSuccess: (entries) {
        _lastLoadedAt = DateTime.now();
        state = state.copyWith(isLoading: false, tokens: entries);
      },
      onFailure: (error) {
        state = state.copyWith(isLoading: false, errorMessage: error.message);
      },
    );
  }

  /// Switches the visible status filter chip.
  void setFilter(PartnerTokenFilter filter) {
    state = state.copyWith(selectedFilter: filter);
  }

  /// Transitions [entry] to [nextStatus] (`running`, `visited`, or `cancelled`).
  Future<Result<QueueEntry>> changeTokenStatus({
    required QueueEntry entry,
    required QueueTokenStatus nextStatus,
  }) async {
    final owner = ref.read(activePartnerOwnerProvider);
    if (owner == null) {
      return const Failure<QueueEntry>(
        AuthException('Partner session expired. Please log in again.'),
      );
    }

    state = state.copyWith(updatingTokenId: entry.queuId, clearError: true);

    final result = await ref.read(partnerRepositoryProvider).updateTokenStatus(
          account: owner,
          queuId: entry.queuId,
          status: nextStatus,
        );

    result.when(
      onSuccess: (serverEntry) {
        final effectiveStatus = serverEntry.rawStatus.isNotEmpty
            ? serverEntry.tokenStatus
            : nextStatus;
        final nextStage = QueueEntryStage.fromApi(
          effectiveStatus.apiValue,
          index: entry.orderIndex - 1,
        );
        final updatedList = state.tokens.map((item) {
          if (item.queuId != entry.queuId) return item;
          return item.copyWith(
            rawStatus: effectiveStatus.apiValue,
            tokenStatus: effectiveStatus,
            stage: nextStage,
          );
        }).toList();

        state = state.copyWith(
          clearUpdatingTokenId: true,
          tokens: updatedList,
        );
        ref.invalidate(partnerDashboardStatsProvider);
      },
      onFailure: (_) {
        state = state.copyWith(clearUpdatingTokenId: true);
      },
    );

    return result;
  }

  /// Books a walk-in token directly from the Owner Portal via `/book_token`.
  Future<Result<QueueEntry>> createOwnerToken({
    required String fullName,
    required String phone,
    required Gender gender,
    required int age,
    String note = '',
    List<SalonService> selectedServices = const <SalonService>[],
  }) async {
    final owner = ref.read(activePartnerOwnerProvider);
    if (owner == null) {
      return const Failure<QueueEntry>(
        AuthException('Partner session expired. Please log in again.'),
      );
    }

    final customer = CustomerDetails(
      fullName: fullName.trim(),
      mobileNumber: phone.replaceAll(RegExp(r'\s+'), ''),
      gender: gender,
      age: age,
      note: note.trim(),
    );

    final result = await ref.read(partnerRepositoryProvider).createOwnerToken(
          account: owner,
          customer: customer,
          selectedServices: selectedServices,
        );

    result.when(
      onSuccess: (created) {
        final exists = state.tokens.any((t) => t.queuId == created.queuId);
        final updatedTokens = exists
            ? state.tokens
            : <QueueEntry>[...state.tokens, created];
        state = state.copyWith(tokens: updatedTokens);
        ref.invalidate(partnerDashboardStatsProvider);
      },
      onFailure: (_) {},
    );

    return result;
  }
}

/// Riverpod provider exposing [PartnerTokensViewModel] and [PartnerTokensState].
final partnerTokensViewModelProvider =
    NotifierProvider<PartnerTokensViewModel, PartnerTokensState>(
  PartnerTokensViewModel.new,
);
