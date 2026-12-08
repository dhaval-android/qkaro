import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/providers.dart';
import '../../../../domain/models/partner_owner.dart';

/// Immutable UI state for the Partner Edit Salon Details screen.
class PartnerEditSalonState extends Equatable {
  /// Creates a [PartnerEditSalonState].
  const PartnerEditSalonState({
    this.isSaving = false,
    this.bannerImageBase64 = '',
    this.errorMessage,
  });

  /// Whether salon details update is in flight.
  final bool isSaving;

  /// Current Base64 storefront banner photo.
  final String bannerImageBase64;

  /// Error message if update fails.
  final String? errorMessage;

  /// Returns an updated copy of [PartnerEditSalonState].
  PartnerEditSalonState copyWith({
    bool? isSaving,
    String? bannerImageBase64,
    String? errorMessage,
    bool clearError = false,
  }) {
    return PartnerEditSalonState(
      isSaving: isSaving ?? this.isSaving,
      bannerImageBase64: bannerImageBase64 ?? this.bannerImageBase64,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        isSaving,
        bannerImageBase64,
        errorMessage,
      ];
}

/// ViewModel managing salon profile updates for the logged-in Salon Owner.
class PartnerEditSalonViewModel extends Notifier<PartnerEditSalonState> {
  @override
  PartnerEditSalonState build() {
    final owner = ref.watch(activePartnerOwnerProvider);
    return PartnerEditSalonState(
      bannerImageBase64: owner?.bannerImageBase64 ?? '',
    );
  }

  /// Updates the Base64 banner preview before saving.
  void setBannerImageBase64(String base64Data) {
    state = state.copyWith(bannerImageBase64: base64Data);
  }

  /// Persists updated salon details (`POST /api/qkaro/salon/details/update`)
  /// and updates [activePartnerOwnerProvider].
  Future<PartnerAccount?> saveDetails({
    required String salonName,
    required String mobileNumber,
    required String ownerName,
    required String tagline,
    required String emergencyPhone,
    required String address,
    required String city,
    required String bankName,
    required String bankAccountNumber,
    required String ifscCode,
    required String weekdayHours,
    required String saturdayHours,
    required String sundayHours,
  }) async {
    final current = ref.read(activePartnerOwnerProvider);
    if (current == null || state.isSaving) return null;

    state = state.copyWith(isSaving: true, clearError: true);

    final updatedDraft = current.copyWith(
      salonName: salonName.trim(),
      mobileNumber: mobileNumber.trim(),
      ownerName: ownerName.trim(),
      tagline: tagline.trim(),
      emergencyPhone: emergencyPhone.trim(),
      address: address.trim(),
      city: city.trim(),
      bankName: bankName.trim(),
      bankAccountNumber: bankAccountNumber.trim(),
      ifscCode: ifscCode.trim().toUpperCase(),
      weekdayHours: weekdayHours.trim(),
      saturdayHours: saturdayHours.trim(),
      sundayHours: sundayHours.trim(),
      bannerImageBase64: state.bannerImageBase64,
    );

    final result = await ref
        .read(partnerRepositoryProvider)
        .updateSalonDetails(updatedDraft);

    return result.when(
      onSuccess: (saved) {
        ref.read(activePartnerOwnerProvider.notifier).setOwner(saved);
        state = state.copyWith(isSaving: false);
        return saved;
      },
      onFailure: (error) {
        state = state.copyWith(isSaving: false, errorMessage: error.message);
        return null;
      },
    );
  }
}

/// Riverpod provider exposing [PartnerEditSalonViewModel].
final partnerEditSalonViewModelProvider =
    NotifierProvider<PartnerEditSalonViewModel, PartnerEditSalonState>(
  PartnerEditSalonViewModel.new,
);
