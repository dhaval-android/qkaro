import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/providers.dart';
import '../../../../domain/models/partner_owner.dart';

/// Immutable UI state for the Partner Salon Gallery screen.
class PartnerGalleryState extends Equatable {
  /// Creates a [PartnerGalleryState].
  const PartnerGalleryState({
    this.stagedImages = const <PartnerGalleryImage>[],
    this.isUploading = false,
    this.errorMessage,
  });

  /// Newly picked photos pending upload to `/api/qkaro/salon/add/gallery`.
  final List<PartnerGalleryImage> stagedImages;

  /// Whether gallery upload is currently in progress.
  final bool isUploading;

  /// Error message if upload fails.
  final String? errorMessage;

  /// Returns an updated copy of [PartnerGalleryState].
  PartnerGalleryState copyWith({
    List<PartnerGalleryImage>? stagedImages,
    bool? isUploading,
    String? errorMessage,
    bool clearError = false,
  }) {
    return PartnerGalleryState(
      stagedImages: stagedImages ?? this.stagedImages,
      isUploading: isUploading ?? this.isUploading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => <Object?>[
        stagedImages,
        isUploading,
        errorMessage,
      ];
}

/// ViewModel managing Base64 salon interior gallery uploads.
class PartnerGalleryViewModel extends Notifier<PartnerGalleryState> {
  @override
  PartnerGalleryState build() => const PartnerGalleryState();

  /// Stages a new [PartnerGalleryImage] for upload.
  void stageImage({
    required String name,
    required String imageBase64,
  }) {
    final trimmedName = name.trim().isEmpty
        ? 'Salon Interior ${state.stagedImages.length + 1}'
        : name.trim();
    state = state.copyWith(
      clearError: true,
      stagedImages: <PartnerGalleryImage>[
        ...state.stagedImages,
        PartnerGalleryImage(name: trimmedName, imageBase64: imageBase64),
      ],
    );
  }

  /// Updates the caption [name] for the staged photo at [index].
  void renameStagedImage(int index, String name) {
    if (index < 0 || index >= state.stagedImages.length) return;
    final next = List<PartnerGalleryImage>.from(state.stagedImages);
    next[index] = PartnerGalleryImage(
      name: name,
      imageBase64: next[index].imageBase64,
    );
    state = state.copyWith(stagedImages: next);
  }

  /// Removes a staged photo before upload.
  void removeStagedImage(int index) {
    if (index < 0 || index >= state.stagedImages.length) return;
    final next = List<PartnerGalleryImage>.from(state.stagedImages)
      ..removeAt(index);
    state = state.copyWith(stagedImages: next);
  }

  /// Uploads all [stagedImages] to `/api/qkaro/salon/add/gallery`.
  Future<bool> uploadGallery() async {
    final owner = ref.read(activePartnerOwnerProvider);
    if (owner == null || state.isUploading || state.stagedImages.isEmpty) {
      return false;
    }

    state = state.copyWith(isUploading: true, clearError: true);

    final sanitized = state.stagedImages
        .asMap()
        .entries
        .map(
          (entry) => PartnerGalleryImage(
            name: entry.value.name.trim().isEmpty
                ? 'Salon Interior ${entry.key + 1}'
                : entry.value.name.trim(),
            imageBase64: entry.value.imageBase64,
          ),
        )
        .toList();

    final result = await ref.read(partnerRepositoryProvider).addGalleryImages(
          account: owner,
          images: sanitized,
        );

    return result.when(
      onSuccess: (updatedAccount) {
        ref.read(activePartnerOwnerProvider.notifier).setOwner(updatedAccount);
        state = state.copyWith(
          isUploading: false,
          stagedImages: const <PartnerGalleryImage>[],
        );
        return true;
      },
      onFailure: (error) {
        state = state.copyWith(
          isUploading: false,
          errorMessage: error.message,
        );
        return false;
      },
    );
  }
}

/// Riverpod provider exposing [PartnerGalleryViewModel].
final partnerGalleryViewModelProvider =
    NotifierProvider<PartnerGalleryViewModel, PartnerGalleryState>(
  PartnerGalleryViewModel.new,
);
