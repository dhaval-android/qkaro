import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/di/providers.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/validators.dart';
import '../../../core/widgets/app_dialogs.dart';
import '../../../core/widgets/operating_hours_field.dart';
import '../../../core/widgets/primary_cta_button.dart';
import '../../../core/widgets/qkaro_app_bar.dart';
import '../../../core/widgets/responsive_frame.dart';
import '../../../core/widgets/salon_image.dart';
import '../view_models/partner_edit_salon_view_model.dart';

/// Partner screen allowing Salon Owners to update salon profile, banner photo,
/// address, contact, operating hours, and advance token fees.
class PartnerEditSalonScreen extends ConsumerStatefulWidget {
  /// Creates the [PartnerEditSalonScreen].
  const PartnerEditSalonScreen({super.key});

  @override
  ConsumerState<PartnerEditSalonScreen> createState() =>
      _PartnerEditSalonScreenState();
}

class _PartnerEditSalonScreenState
    extends ConsumerState<PartnerEditSalonScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final ImagePicker _imagePicker = ImagePicker();

  late final TextEditingController _salonNameCtrl;
  late final TextEditingController _mobileCtrl;
  late final TextEditingController _ownerNameCtrl;
  late final TextEditingController _taglineCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _cityCtrl;
  late final TextEditingController _bankNameCtrl;
  late final TextEditingController _bankAccountCtrl;
  late final TextEditingController _ifscCtrl;
  late final TextEditingController _weekdayHoursCtrl;
  late final TextEditingController _saturdayHoursCtrl;
  late final TextEditingController _sundayHoursCtrl;

  @override
  void initState() {
    super.initState();
    final owner = ref.read(activePartnerOwnerProvider);
    _salonNameCtrl = TextEditingController(text: owner?.salonName ?? '');
    _mobileCtrl = TextEditingController(text: owner?.mobileNumber ?? '');
    _ownerNameCtrl = TextEditingController(text: owner?.ownerName ?? '');
    _taglineCtrl = TextEditingController(text: owner?.tagline ?? '');
    _phoneCtrl = TextEditingController(text: owner?.emergencyPhone ?? '');
    _addressCtrl = TextEditingController(text: owner?.address ?? '');
    _cityCtrl = TextEditingController(text: owner?.city ?? '');
    _bankNameCtrl = TextEditingController(text: owner?.bankName ?? '');
    _bankAccountCtrl =
        TextEditingController(text: owner?.bankAccountNumber ?? '');
    _ifscCtrl = TextEditingController(text: owner?.ifscCode ?? '');
    _weekdayHoursCtrl =
        TextEditingController(text: owner?.weekdayHours ?? '09:00 AM - 08:00 PM');
    _saturdayHoursCtrl =
        TextEditingController(text: owner?.saturdayHours ?? '09:00 AM - 09:00 PM');
    _sundayHoursCtrl =
        TextEditingController(text: owner?.sundayHours ?? '10:00 AM - 06:00 PM');
  }

  @override
  void dispose() {
    _salonNameCtrl.dispose();
    _mobileCtrl.dispose();
    _ownerNameCtrl.dispose();
    _taglineCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    _cityCtrl.dispose();
    _bankNameCtrl.dispose();
    _bankAccountCtrl.dispose();
    _ifscCtrl.dispose();
    _weekdayHoursCtrl.dispose();
    _saturdayHoursCtrl.dispose();
    _sundayHoursCtrl.dispose();
    super.dispose();
  }

  /// Picks a new salon banner image and encodes it as Base64.
  Future<void> _pickBanner(ImageSource source) async {
    try {
      final file = await _imagePicker.pickImage(
        source: source,
        maxWidth: 1200,
        imageQuality: 80,
      );
      if (file == null || !mounted) return;
      final bytes = await file.readAsBytes();
      ref
          .read(partnerEditSalonViewModelProvider.notifier)
          .setBannerImageBase64(base64Encode(bytes));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Photo picker unavailable on this device.')),
      );
    }
  }

  /// Validates inputs and persists updated salon details via [PartnerEditSalonViewModel].
  Future<void> _saveChanges() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final updated = await ref
        .read(partnerEditSalonViewModelProvider.notifier)
        .saveDetails(
          salonName: _salonNameCtrl.text,
          mobileNumber: _mobileCtrl.text,
          ownerName: _ownerNameCtrl.text,
          tagline: _taglineCtrl.text,
          emergencyPhone: _phoneCtrl.text,
          address: _addressCtrl.text,
          city: _cityCtrl.text,
          bankName: _bankNameCtrl.text,
          bankAccountNumber: _bankAccountCtrl.text,
          ifscCode: _ifscCtrl.text,
          weekdayHours: _weekdayHoursCtrl.text,
          saturdayHours: _saturdayHoursCtrl.text,
          sundayHours: _sundayHoursCtrl.text,
        );

    if (!mounted) return;
    if (updated != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Salon details updated successfully!')),
      );
      context.pop();
    } else {
      final error = ref.read(partnerEditSalonViewModelProvider).errorMessage;
      if (error != null && error.isNotEmpty) {
        await showServerMessageDialog(context, message: error);
      }
    }
  }

  InputDecoration _inputDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: AppTypography.bodyMd.copyWith(color: AppColors.outlineVariant),
      filled: true,
      fillColor: AppColors.surfaceLow,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.8),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(partnerEditSalonViewModelProvider);

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: ResponsiveFrame(
        child: Scaffold(
          backgroundColor: AppColors.surface,
          appBar: const QKaroAppBar(title: 'Edit Salon Details'),
          body: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 64),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  // Banner Photo Card
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceLowest,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: AppTheme.cardShadow,
                    ),
                    child: Column(
                      children: <Widget>[
                        SalonImage(
                          imageUrl: state.bannerImageBase64,
                          height: 140,
                          width: double.infinity,
                          borderRadius: 16,
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => _pickBanner(ImageSource.gallery),
                                icon: const Icon(
                                  Icons.photo_library_outlined,
                                  size: 16,
                                ),
                                label: const Text('Change Photo'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => _pickBanner(ImageSource.camera),
                                icon: const Icon(
                                  Icons.camera_alt_outlined,
                                  size: 16,
                                ),
                                label: const Text('Camera'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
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
                        Text('Store Information', style: AppTypography.headlineSm),
                        const SizedBox(height: 14),
                        Text('Salon Name *', style: AppTypography.labelMd),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: _salonNameCtrl,
                          validator: (v) => (v == null || v.trim().length < 2)
                              ? 'Enter your salon name.'
                              : null,
                          decoration: _inputDecoration('Salon Name'),
                        ),
                        const SizedBox(height: 12),
                        Text('Registered Mobile Number *',
                            style: AppTypography.labelMd),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: _mobileCtrl,
                          keyboardType: TextInputType.phone,
                          maxLength: 10,
                          validator: Validators.mobileNumber,
                          decoration: _inputDecoration('9876543210').copyWith(
                            counterText: '',
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text('Owner / Manager Name *', style: AppTypography.labelMd),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: _ownerNameCtrl,
                          validator: Validators.fullName,
                          decoration: _inputDecoration('Owner Name'),
                        ),
                        const SizedBox(height: 12),
                        Text('Welcome Tagline', style: AppTypography.labelMd),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: _taglineCtrl,
                          decoration: _inputDecoration('e.g., Welcome to Salon'),
                        ),
                        const SizedBox(height: 12),
                        Text('Front Desk / Emergency Phone *',
                            style: AppTypography.labelMd),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: _phoneCtrl,
                          keyboardType: TextInputType.phone,
                          validator: (v) => (v == null || v.trim().length < 6)
                              ? 'Enter a contact phone number.'
                              : null,
                          decoration: _inputDecoration('+91 8200282067'),
                        ),
                        const SizedBox(height: 12),
                        Text('Salon Address *', style: AppTypography.labelMd),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: _addressCtrl,
                          maxLines: 2,
                          validator: Validators.salonAddress,
                          decoration: _inputDecoration('Full Salon Address'),
                        ),
                        const SizedBox(height: 12),
                        Text('City *', style: AppTypography.labelMd),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: _cityCtrl,
                          textCapitalization: TextCapitalization.words,
                          validator: Validators.city,
                          decoration: _inputDecoration('e.g., Ahmedabad'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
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
                          'Bank & Payout Details',
                          style: AppTypography.headlineSm,
                        ),
                        const SizedBox(height: 14),
                        Text('Bank Name', style: AppTypography.labelMd),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: _bankNameCtrl,
                          decoration: _inputDecoration('e.g., HDFC Bank'),
                        ),
                        const SizedBox(height: 12),
                        Text('Bank Account Number', style: AppTypography.labelMd),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: _bankAccountCtrl,
                          keyboardType: TextInputType.number,
                          decoration: _inputDecoration('e.g., 123456789012'),
                        ),
                        const SizedBox(height: 12),
                        Text('IFSC Code', style: AppTypography.labelMd),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: _ifscCtrl,
                          textCapitalization: TextCapitalization.characters,
                          decoration: _inputDecoration('e.g., HDFC0001234'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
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
                        Text('Operating Hours', style: AppTypography.headlineSm),
                        const SizedBox(height: 14),
                        OperatingHoursField(
                          label: 'Mon - Fri Hours',
                          controller: _weekdayHoursCtrl,
                          defaultFrom: const TimeOfDay(hour: 9, minute: 0),
                          defaultTo: const TimeOfDay(hour: 20, minute: 0),
                        ),
                        const SizedBox(height: 12),
                        OperatingHoursField(
                          label: 'Saturday Hours',
                          controller: _saturdayHoursCtrl,
                          defaultFrom: const TimeOfDay(hour: 9, minute: 0),
                          defaultTo: const TimeOfDay(hour: 21, minute: 0),
                        ),
                        const SizedBox(height: 12),
                        OperatingHoursField(
                          label: 'Sunday Hours',
                          controller: _sundayHoursCtrl,
                          defaultFrom: const TimeOfDay(hour: 10, minute: 0),
                          defaultTo: const TimeOfDay(hour: 18, minute: 0),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  PrimaryCtaButton(
                    label: 'Save Salon Details',
                    leadingIcon: Icons.save_outlined,
                    isLoading: state.isSaving,
                    loadingLabel: 'Saving...',
                    onPressed: _saveChanges,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
