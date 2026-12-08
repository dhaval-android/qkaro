import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/providers.dart';

/// Immutable UI state for the Partner Change Password screen.
class PartnerChangePasswordState extends Equatable {
  /// Creates a [PartnerChangePasswordState].
  const PartnerChangePasswordState({
    this.obscureOld = true,
    this.obscureNew = true,
    this.obscureConfirm = true,
    this.isSubmitting = false,
    this.errorMessage,
  });

  /// Whether the old password input is masked.
  final bool obscureOld;

  /// Whether the new password input is masked.
  final bool obscureNew;

  /// Whether the confirm password input is masked.
  final bool obscureConfirm;

  /// Whether the password update API call is in progress.
  final bool isSubmitting;

  /// Error message returned by password validation or backend API.
  final String? errorMessage;

  /// Returns an updated copy of [PartnerChangePasswordState].
  PartnerChangePasswordState copyWith({
    bool? obscureOld,
    bool? obscureNew,
    bool? obscureConfirm,
    bool? isSubmitting,
    String? errorMessage,
    bool clearError = false,
  }) {
    return PartnerChangePasswordState(
      obscureOld: obscureOld ?? this.obscureOld,
      obscureNew: obscureNew ?? this.obscureNew,
      obscureConfirm: obscureConfirm ?? this.obscureConfirm,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        obscureOld,
        obscureNew,
        obscureConfirm,
        isSubmitting,
        errorMessage,
      ];
}

/// ViewModel managing `/api/qkaro/salon/change/password` for Salon Owners.
class PartnerChangePasswordViewModel
    extends Notifier<PartnerChangePasswordState> {
  @override
  PartnerChangePasswordState build() => const PartnerChangePasswordState();

  /// Toggles visibility of the current password field.
  void toggleOldVisibility() {
    state = state.copyWith(obscureOld: !state.obscureOld);
  }

  /// Toggles visibility of the new password field.
  void toggleNewVisibility() {
    state = state.copyWith(obscureNew: !state.obscureNew);
  }

  /// Toggles visibility of the confirm password field.
  void toggleConfirmVisibility() {
    state = state.copyWith(obscureConfirm: !state.obscureConfirm);
  }

  /// Submits the password change request and returns `true` on success.
  Future<bool> submit({
    required String oldPassword,
    required String newPassword,
    required String confirmPassword,
  }) async {
    final owner = ref.read(activePartnerOwnerProvider);
    if (owner == null || state.isSubmitting) return false;

    state = state.copyWith(isSubmitting: true, clearError: true);

    final result = await ref.read(partnerRepositoryProvider).changePassword(
          account: owner,
          oldPassword: oldPassword,
          newPassword: newPassword,
          confirmPassword: confirmPassword,
        );

    return result.when(
      onSuccess: (_) {
        state = state.copyWith(isSubmitting: false);
        return true;
      },
      onFailure: (error) {
        state = state.copyWith(
          isSubmitting: false,
          errorMessage: error.message,
        );
        return false;
      },
    );
  }
}

/// Riverpod provider exposing [PartnerChangePasswordViewModel].
final partnerChangePasswordViewModelProvider = NotifierProvider<
    PartnerChangePasswordViewModel, PartnerChangePasswordState>(
  PartnerChangePasswordViewModel.new,
);
