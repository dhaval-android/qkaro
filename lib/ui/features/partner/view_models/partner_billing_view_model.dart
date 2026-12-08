import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/providers.dart';
import '../../../../domain/models/partner_owner.dart';

/// Immutable UI state for the Partner Billing & Reconciliations screen.
class PartnerBillingState extends Equatable {
  /// Creates a [PartnerBillingState].
  const PartnerBillingState({
    this.selectedRange = BillingDateRange.today,
    this.isLoading = false,
    this.report,
    this.errorMessage,
  });

  /// Active date range filter (`today`, `week`, `month`, `all`).
  final BillingDateRange selectedRange;

  /// Whether `/api/qkaro/salon/billing` is loading.
  final bool isLoading;

  /// Loaded billing summary + transaction list.
  final PartnerBillingReport? report;

  /// Error message if loading fails.
  final String? errorMessage;

  /// Returns an updated copy of [PartnerBillingState].
  PartnerBillingState copyWith({
    BillingDateRange? selectedRange,
    bool? isLoading,
    PartnerBillingReport? report,
    String? errorMessage,
    bool clearError = false,
  }) {
    return PartnerBillingState(
      selectedRange: selectedRange ?? this.selectedRange,
      isLoading: isLoading ?? this.isLoading,
      report: report ?? this.report,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        selectedRange,
        isLoading,
        report,
        errorMessage,
      ];
}

/// ViewModel loading billing summary and reconciliation rows via
/// `POST /api/qkaro/salon/billing`.
class PartnerBillingViewModel extends Notifier<PartnerBillingState> {
  @override
  PartnerBillingState build() => const PartnerBillingState();

  /// Loads billing metrics for [range] (defaulting to [state.selectedRange]).
  Future<void> loadBilling({BillingDateRange? range}) async {
    final owner = ref.read(activePartnerOwnerProvider);
    if (owner == null) return;

    final nextRange = range ?? state.selectedRange;
    state = state.copyWith(
      selectedRange: nextRange,
      isLoading: true,
      clearError: true,
    );

    final result = await ref.read(partnerRepositoryProvider).getBilling(
          account: owner,
          dateRange: nextRange,
        );

    result.when(
      onSuccess: (report) {
        state = state.copyWith(isLoading: false, report: report);
      },
      onFailure: (error) {
        state = state.copyWith(isLoading: false, errorMessage: error.message);
      },
    );
  }
}

/// Riverpod provider exposing [PartnerBillingViewModel].
final partnerBillingViewModelProvider =
    NotifierProvider<PartnerBillingViewModel, PartnerBillingState>(
  PartnerBillingViewModel.new,
);
