import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/providers.dart';
import '../../../../core/error/app_exception.dart';
import '../../../../core/error/result.dart';
import '../../../../domain/models/partner_owner.dart';

/// ViewModel managing the Partner Home manual salon open/close toggle mutation.
class PartnerOpenStatusViewModel extends Notifier<bool> {
  @override
  bool build() => false;

  /// Calls `/api/qkaro/salon/opne/close` with [isOpen] and updates
  /// [activePartnerOwnerProvider] when the server confirms.
  Future<Result<String>> toggleOpenClose(bool isOpen) async {
    if (state) {
      return const Failure<String>(
        ValidationException('Please wait, updating salon status...'),
      );
    }
    final owner = ref.read(activePartnerOwnerProvider);
    if (owner == null) {
      return const Failure<String>(
        AuthException('Partner session expired. Please log in again.'),
      );
    }

    state = true;
    final result = await ref.read(partnerRepositoryProvider).setSalonOpenClose(
          account: owner,
          isOpen: isOpen,
        );
    state = false;

    return result.when(
      onSuccess: (updated) {
        ref.read(activePartnerOwnerProvider.notifier).setOwner(updated.account);
        return Success<String>(updated.message);
      },
      onFailure: Failure<String>.new,
    );
  }
}

/// Provider exposing `isUpdating` loading state for [PartnerOpenStatusViewModel].
final partnerOpenStatusViewModelProvider =
    NotifierProvider<PartnerOpenStatusViewModel, bool>(
  PartnerOpenStatusViewModel.new,
);

/// Fetches live operational stats for the authenticated [PartnerAccount].
final partnerDashboardStatsProvider =
    FutureProvider<PartnerDashboardStats>((ref) async {
  // Watch only owner identity/token so toggling `isOpen` does not trigger
  // redundant dashboard fetches.
  ref.watch(
    activePartnerOwnerProvider.select(
      (o) => o == null ? null : '${o.profileId}:${o.authToken}',
    ),
  );
  final owner = ref.read(activePartnerOwnerProvider);
  if (owner == null) {
    return const PartnerDashboardStats(
      activeTokensCount: 0,
      servedTodayCount: 0,
      averageWaitMinutes: 0,
      currentServingToken: '--',
      activeStylistsCount: 0,
      todayRevenueInr: 0,
    );
  }

  final repository = ref.read(partnerRepositoryProvider);
  final result = await repository.getDashboardStats(owner);
  return result.when(
    onSuccess: (stats) => stats,
    onFailure: (AppException error) => throw error,
  );
});

/// Signs out the salon owner and clears persisted partner session state.
Future<void> logoutPartnerSession(WidgetRef ref) async {
  await ref.read(partnerRepositoryProvider).logoutOwner();
  ref.read(activePartnerOwnerProvider.notifier).clear();
}
