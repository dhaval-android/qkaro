import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/providers.dart';
import '../../../../domain/models/partner_owner.dart';

/// Immutable UI state for the Salon Owner Login screen.
class PartnerLoginState extends Equatable {
  /// Creates a [PartnerLoginState].
  const PartnerLoginState({
    this.obscurePassword = true,
    this.keepRegistered = true,
    this.isSubmitting = false,
    this.errorMessage,
  });

  /// Whether the password field text is masked.
  final bool obscurePassword;

  /// Whether `"Keep this device registered"` is checked.
  final bool keepRegistered;

  /// Whether the login request is currently running.
  final bool isSubmitting;

  /// Error message returned by login validation or API.
  final String? errorMessage;

  /// Returns an updated copy of [PartnerLoginState].
  PartnerLoginState copyWith({
    bool? obscurePassword,
    bool? keepRegistered,
    bool? isSubmitting,
    String? errorMessage,
    bool clearError = false,
  }) {
    return PartnerLoginState(
      obscurePassword: obscurePassword ?? this.obscurePassword,
      keepRegistered: keepRegistered ?? this.keepRegistered,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        obscurePassword,
        keepRegistered,
        isSubmitting,
        errorMessage,
      ];
}

/// ViewModel handling Salon Owner authentication and session persistence.
class PartnerLoginViewModel extends Notifier<PartnerLoginState> {
  @override
  PartnerLoginState build() => const PartnerLoginState();

  /// Toggles visibility of the password text input.
  void togglePasswordVisibility() {
    state = state.copyWith(obscurePassword: !state.obscurePassword);
  }

  /// Toggles `"Keep this device registered"`.
  void toggleKeepRegistered(bool value) {
    state = state.copyWith(keepRegistered: value);
  }

  /// Clears any existing login error banner.
  void clearError() {
    if (state.errorMessage != null) {
      state = state.copyWith(clearError: true);
    }
  }

  /// Authenticates the salon owner and updates [activePartnerOwnerProvider].
  Future<PartnerAccount?> login({
    required String usernameOrMobile,
    required String password,
  }) async {
    if (state.isSubmitting) return null;

    state = state.copyWith(isSubmitting: true, clearError: true);

    final repository = ref.read(partnerRepositoryProvider);
    final result = await repository.loginOwner(
      usernameOrMobile: usernameOrMobile.trim(),
      password: password,
      keepRegistered: state.keepRegistered,
    );

    return result.when(
      onSuccess: (account) {
        ref.read(activePartnerOwnerProvider.notifier).setOwner(account);
        state = state.copyWith(isSubmitting: false);
        return account;
      },
      onFailure: (error) {
        state = state.copyWith(
          isSubmitting: false,
          errorMessage: error.message,
        );
        return null;
      },
    );
  }
}

/// Riverpod provider exposing [PartnerLoginViewModel].
final partnerLoginViewModelProvider =
    NotifierProvider<PartnerLoginViewModel, PartnerLoginState>(
  PartnerLoginViewModel.new,
);
