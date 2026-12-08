import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/providers.dart';
import '../../../../domain/models/partner_owner.dart';

/// Immutable UI state for the 2-step Partner Salon Registration screen.
class PartnerRegisterState extends Equatable {
  /// Creates a [PartnerRegisterState].
  const PartnerRegisterState({
    this.currentStep = 0,
    this.selectedCategory = SalonCategoryType.unisex,
    this.obscurePassword = true,
    this.obscureConfirmPassword = true,
    this.acceptedTerms = true,
    this.bannerImageBase64 = '',
    this.galleryImages = const <PartnerGalleryImage>[],
    this.usernameDraft = '',
    this.passwordDraft = '',
    this.isCheckingStep = false,
    this.isSubmitting = false,
    this.errorMessage,
  });

  /// Current registration step index (`0` = basic details, `1` = hours/bank/gallery).
  final int currentStep;

  /// Currently selected salon category pill.
  final SalonCategoryType selectedCategory;

  /// Whether the Password field is masked.
  final bool obscurePassword;

  /// Whether the Confirm Password field is masked.
  final bool obscureConfirmPassword;

  /// Whether Terms & Conditions and Partner Privacy Policy are accepted.
  final bool acceptedTerms;

  /// Base64-encoded storefront banner photo selected by the owner.
  final String bannerImageBase64;

  /// Optional gallery photos selected during registration step 2.
  final List<PartnerGalleryImage> galleryImages;

  /// Live username draft used to update standard username checklist rules.
  final String usernameDraft;

  /// Live password draft used to update requirement checkmarks in real time.
  final String passwordDraft;

  /// Whether step-1 username availability check is running.
  final bool isCheckingStep;

  /// Whether final registration submission is in progress.
  final bool isSubmitting;

  /// Registration error message, if any.
  final String? errorMessage;

  /// Returns an updated copy of [PartnerRegisterState].
  PartnerRegisterState copyWith({
    int? currentStep,
    SalonCategoryType? selectedCategory,
    bool? obscurePassword,
    bool? obscureConfirmPassword,
    bool? acceptedTerms,
    String? bannerImageBase64,
    List<PartnerGalleryImage>? galleryImages,
    String? usernameDraft,
    String? passwordDraft,
    bool? isCheckingStep,
    bool? isSubmitting,
    String? errorMessage,
    bool clearError = false,
  }) {
    return PartnerRegisterState(
      currentStep: currentStep ?? this.currentStep,
      selectedCategory: selectedCategory ?? this.selectedCategory,
      obscurePassword: obscurePassword ?? this.obscurePassword,
      obscureConfirmPassword:
          obscureConfirmPassword ?? this.obscureConfirmPassword,
      acceptedTerms: acceptedTerms ?? this.acceptedTerms,
      bannerImageBase64: bannerImageBase64 ?? this.bannerImageBase64,
      galleryImages: galleryImages ?? this.galleryImages,
      usernameDraft: usernameDraft ?? this.usernameDraft,
      passwordDraft: passwordDraft ?? this.passwordDraft,
      isCheckingStep: isCheckingStep ?? this.isCheckingStep,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        currentStep,
        selectedCategory,
        obscurePassword,
        obscureConfirmPassword,
        acceptedTerms,
        bannerImageBase64,
        galleryImages,
        usernameDraft,
        passwordDraft,
        isCheckingStep,
        isSubmitting,
        errorMessage,
      ];
}

/// ViewModel managing the 2-step Partner onboarding inputs, banner/gallery
/// selection, duplicate username validation, and registration submission.
class PartnerRegisterViewModel extends Notifier<PartnerRegisterState> {
  @override
  PartnerRegisterState build() => const PartnerRegisterState();

  /// Updates the active [category] chip.
  void selectCategory(SalonCategoryType category) {
    state = state.copyWith(selectedCategory: category);
  }

  /// Toggles password visibility.
  void togglePasswordVisibility() {
    state = state.copyWith(obscurePassword: !state.obscurePassword);
  }

  /// Toggles confirm password visibility.
  void toggleConfirmPasswordVisibility() {
    state = state.copyWith(
      obscureConfirmPassword: !state.obscureConfirmPassword,
    );
  }

  /// Updates the Terms & Policy acceptance checkbox.
  void toggleAcceptedTerms(bool value) {
    state = state.copyWith(acceptedTerms: value, clearError: true);
  }

  /// Updates the live [username] draft to drive standard username rule indicators.
  void updateUsernameDraft(String username) {
    state = state.copyWith(usernameDraft: username);
  }

  /// Updates the live [password] draft to drive requirement check indicators.
  void updatePasswordDraft(String password) {
    state = state.copyWith(passwordDraft: password);
  }

  /// Stores the Base64-encoded storefront banner [base64Data].
  void setBannerImageBase64(String base64Data) {
    state = state.copyWith(bannerImageBase64: base64Data);
  }

  /// Appends a gallery image selected during registration Step 2.
  void addGalleryImage(PartnerGalleryImage image) {
    state = state.copyWith(
      galleryImages: <PartnerGalleryImage>[...state.galleryImages, image],
    );
  }

  /// Removes the gallery image at [index] during registration Step 2.
  void removeGalleryImage(int index) {
    if (index < 0 || index >= state.galleryImages.length) return;
    final updated = List<PartnerGalleryImage>.from(state.galleryImages)
      ..removeAt(index);
    state = state.copyWith(galleryImages: updated);
  }

  /// Returns to Step 1 (basic salon details).
  void previousStep() {
    if (state.currentStep > 0) {
      state = state.copyWith(currentStep: 0, clearError: true);
    }
  }

  /// Validates Terms acceptance and checks User ID availability before advancing
  /// from Step 1 to Step 2 (`Operating Hours`, `Bank Details`, and `Gallery`).
  Future<bool> advanceToNextStep({required String username}) async {
    if (state.isCheckingStep || state.isSubmitting) return false;

    if (!state.acceptedTerms) {
      state = state.copyWith(
        errorMessage:
            'Please accept QKaro Terms & Conditions and Privacy Policy.',
      );
      return false;
    }

    state = state.copyWith(isCheckingStep: true, clearError: true);
    final result = await ref
        .read(partnerRepositoryProvider)
        .checkUsernameAvailable(username.trim());

    return result.when(
      onSuccess: (_) {
        state = state.copyWith(
          isCheckingStep: false,
          currentStep: 1,
          clearError: true,
        );
        return true;
      },
      onFailure: (error) {
        state = state.copyWith(
          isCheckingStep: false,
          errorMessage: error.message,
        );
        return false;
      },
    );
  }

  /// Submits complete onboarding details (`POST /api/qkaro/salon/register`).
  ///
  /// When the account is immediately active (with `authToken`) and gallery
  /// images were selected, uploads those gallery images as well.
  Future<PartnerAccount?> submitRegistration({
    required String salonName,
    required String ownerName,
    required String mobileNumber,
    required String username,
    required String password,
    required String address,
    required String city,
    String aboutSalon = '',
    String weekdayHours = '09:00 AM - 08:00 PM',
    String saturdayHours = '09:00 AM - 09:00 PM',
    String sundayHours = '10:00 AM - 06:00 PM',
    String bankName = '',
    String bankAccountNumber = '',
    String ifscCode = '',
  }) async {
    if (state.isSubmitting) return null;

    if (!state.acceptedTerms) {
      state = state.copyWith(
        errorMessage:
            'Please accept QKaro Terms & Conditions and Privacy Policy.',
      );
      return null;
    }

    state = state.copyWith(isSubmitting: true, clearError: true);

    final request = PartnerRegistrationRequest(
      salonName: salonName.trim(),
      ownerName: ownerName.trim(),
      mobileNumber: mobileNumber.replaceAll(RegExp(r'\s+'), ''),
      username: username.trim(),
      password: password,
      address: address.trim(),
      city: city.trim(),
      category: state.selectedCategory,
      aboutSalon: aboutSalon.trim(),
      weekdayHours: weekdayHours.trim(),
      saturdayHours: saturdayHours.trim(),
      sundayHours: sundayHours.trim(),
      bankName: bankName.trim(),
      bankAccountNumber: bankAccountNumber.trim(),
      ifscCode: ifscCode.trim().toUpperCase(),
      bannerImageBase64: state.bannerImageBase64,
    );

    final repository = ref.read(partnerRepositoryProvider);
    final result = await repository.registerSalon(request: request);

    return result.when(
      onSuccess: (account) async {
        var finalAccount = account;
        final isActiveSession =
            account.accountState.toLowerCase() != 'waiting' ||
                account.authToken.isNotEmpty;

        if (isActiveSession) {
          if (state.galleryImages.isNotEmpty && account.authToken.isNotEmpty) {
            final galleryResult = await repository.addGalleryImages(
              account: account,
              images: state.galleryImages,
            );
            galleryResult.when(
              onSuccess: (updated) => finalAccount = updated,
              onFailure: (_) {},
            );
          }
          ref.read(activePartnerOwnerProvider.notifier).setOwner(finalAccount);
        }

        state = state.copyWith(isSubmitting: false);
        return finalAccount;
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

/// Riverpod provider exposing [PartnerRegisterViewModel].
final partnerRegisterViewModelProvider =
    NotifierProvider<PartnerRegisterViewModel, PartnerRegisterState>(
  PartnerRegisterViewModel.new,
);
