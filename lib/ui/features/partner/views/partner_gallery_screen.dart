import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/di/providers.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../domain/models/partner_owner.dart';
import '../../../core/widgets/primary_cta_button.dart';
import '../../../core/widgets/qkaro_app_bar.dart';
import '../../../core/widgets/responsive_frame.dart';
import '../../../core/widgets/salon_image.dart';
import '../view_models/partner_gallery_view_model.dart';

/// Partner screen allowing Salon Owners to stage and upload Base64 interior/gallery
/// photos via `POST /api/qkaro/salon/add/gallery`.
class PartnerGalleryScreen extends ConsumerStatefulWidget {
  /// Creates the [PartnerGalleryScreen].
  const PartnerGalleryScreen({super.key});

  @override
  ConsumerState<PartnerGalleryScreen> createState() =>
      _PartnerGalleryScreenState();
}

class _PartnerGalleryScreenState extends ConsumerState<PartnerGalleryScreen> {
  final ImagePicker _imagePicker = ImagePicker();

  /// Opens the gallery/camera picker and stages the encoded Base64 photo.
  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final file = await _imagePicker.pickImage(
        source: source,
        maxWidth: 1200,
        imageQuality: 80,
      );
      if (file == null || !mounted) return;
      final bytes = await file.readAsBytes();
      final existingCount =
          (ref.read(activePartnerOwnerProvider)?.galleryImages.length ?? 0) +
              ref.read(partnerGalleryViewModelProvider).stagedImages.length +
              1;
      ref.read(partnerGalleryViewModelProvider.notifier).stageImage(
            name: 'Salon Interior $existingCount',
            imageBase64: base64Encode(bytes),
          );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Photo picker is unavailable on this device.'),
          ),
        );
    }
  }

  /// Uploads staged gallery photos to the backend.
  Future<void> _upload() async {
    final ok =
        await ref.read(partnerGalleryViewModelProvider.notifier).uploadGallery();
    if (!mounted) return;
    if (ok) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Gallery photos uploaded successfully!')),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final owner = ref.watch(activePartnerOwnerProvider);
    final state = ref.watch(partnerGalleryViewModelProvider);
    final vm = ref.read(partnerGalleryViewModelProvider.notifier);
    final uploadedImages = owner?.galleryImages ?? const <PartnerGalleryImage>[];

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: ResponsiveFrame(
        child: Scaffold(
          backgroundColor: AppColors.surface,
          appBar: const QKaroAppBar(title: 'Salon Gallery'),
          body: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 48),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                // Add Photo Picker Card
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceLowest,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: AppTheme.cardShadow,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Text(
                        'Showcase Your Salon',
                        style: AppTypography.headlineSm,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Add high-resolution interior, chair, and hygiene photos for walk-in customers.',
                        style: AppTypography.bodySm,
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => _pickPhoto(ImageSource.gallery),
                              icon: const Icon(
                                Icons.photo_library_outlined,
                                size: 18,
                              ),
                              label: const Text('Add Photo'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => _pickPhoto(ImageSource.camera),
                              icon: const Icon(
                                Icons.camera_alt_outlined,
                                size: 18,
                              ),
                              label: const Text('Camera'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (state.stagedImages.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 18),
                  Text(
                    'Ready to Upload (${state.stagedImages.length})',
                    style: AppTypography.labelLg,
                  ),
                  const SizedBox(height: 10),
                  ...state.stagedImages.asMap().entries.map((entry) {
                    final index = entry.key;
                    final img = entry.value;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceLowest,
                        borderRadius: BorderRadius.circular(18),
                        boxShadow: AppTheme.cardShadow,
                      ),
                      child: Row(
                        children: <Widget>[
                          SalonImage(
                            imageUrl: img.imageBase64,
                            height: 68,
                            width: 68,
                            borderRadius: 12,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              initialValue: img.name,
                              onChanged: (v) => vm.renameStagedImage(index, v),
                              decoration: InputDecoration(
                                labelText: 'Photo Title',
                                filled: true,
                                fillColor: AppColors.surfaceLow,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Remove Photo',
                            onPressed: () => vm.removeStagedImage(index),
                            icon: const Icon(
                              Icons.close_rounded,
                              color: AppColors.error,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                  if (state.errorMessage != null) ...<Widget>[
                    const SizedBox(height: 8),
                    Text(
                      state.errorMessage!,
                      textAlign: TextAlign.center,
                      style: AppTypography.bodySm.copyWith(
                        color: AppColors.error,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  PrimaryCtaButton(
                    label: 'Upload Gallery Photos',
                    leadingIcon: Icons.cloud_upload_outlined,
                    isLoading: state.isUploading,
                    loadingLabel: 'Uploading...',
                    onPressed: _upload,
                  ),
                ],
                const SizedBox(height: 22),
                Text(
                  'Uploaded Gallery (${uploadedImages.length})',
                  style: AppTypography.labelLg,
                ),
                const SizedBox(height: 10),
                if (uploadedImages.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceLowest,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: AppTheme.cardShadow,
                    ),
                    child: Column(
                      children: <Widget>[
                        const Icon(
                          Icons.collections_outlined,
                          size: 40,
                          color: AppColors.outline,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'No gallery photos uploaded yet',
                          style: AppTypography.headlineSm.copyWith(fontSize: 16),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Select photos above to add them to your salon gallery.',
                          textAlign: TextAlign.center,
                          style: AppTypography.bodySm,
                        ),
                      ],
                    ),
                  )
                else
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: uploadedImages.length,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                      childAspectRatio: 0.95,
                    ),
                    itemBuilder: (context, index) {
                      final img = uploadedImages[index];
                      return Container(
                        decoration: BoxDecoration(
                          color: AppColors.surfaceLowest,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: AppTheme.cardShadow,
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Expanded(
                              child: SalonImage(
                                imageUrl: img.imageBase64,
                                width: double.infinity,
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(8),
                              child: Text(
                                img.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.labelSm,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
