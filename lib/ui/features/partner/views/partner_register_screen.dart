import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/validators.dart';
import '../../../../domain/models/partner_owner.dart';
import '../../../core/widgets/app_dialogs.dart';
import '../../../core/widgets/operating_hours_field.dart';
import '../../../core/widgets/primary_cta_button.dart';
import '../../../core/widgets/qkaro_app_bar.dart';
import '../../../core/widgets/responsive_frame.dart';
import '../../../core/widgets/salon_image.dart';
import '../../../core/widgets/status_badge.dart';
import '../view_models/partner_register_view_model.dart';

/// 2-step Salon Profile Setup (Partner Registration) screen without OTP.
///
/// - Step 1: Banner photo, Store & Contact Details, Terms & Privacy -> `Submit & Next`
/// - Step 2: Operating Hours, Bank & Payout Details, and Salon Gallery -> `Submit Registration`
class PartnerRegisterScreen extends ConsumerStatefulWidget {
  /// Creates the [PartnerRegisterScreen].
  const PartnerRegisterScreen({super.key});

  @override
  ConsumerState<PartnerRegisterScreen> createState() =>
      _PartnerRegisterScreenState();
}

class _PartnerRegisterScreenState extends ConsumerState<PartnerRegisterScreen> {
  final GlobalKey<FormState> _step1FormKey = GlobalKey<FormState>();
  final GlobalKey<FormState> _step2FormKey = GlobalKey<FormState>();
  final ScrollController _scrollController = ScrollController();
  final ImagePicker _imagePicker = ImagePicker();

  final TextEditingController _salonNameController = TextEditingController();
  final TextEditingController _ownerNameController = TextEditingController();
  final TextEditingController _mobileController = TextEditingController();
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _cityController = TextEditingController();
  final TextEditingController _aboutSalonController = TextEditingController();
  final TextEditingController _weekdayHoursController =
      TextEditingController(text: '09:00 AM - 08:00 PM');
  final TextEditingController _saturdayHoursController =
      TextEditingController(text: '09:00 AM - 09:00 PM');
  final TextEditingController _sundayHoursController =
      TextEditingController(text: '10:00 AM - 06:00 PM');
  final TextEditingController _bankNameController = TextEditingController();
  final TextEditingController _bankAccountController = TextEditingController();
  final TextEditingController _ifscController = TextEditingController();

  @override
  void dispose() {
    _scrollController.dispose();
    _salonNameController.dispose();
    _ownerNameController.dispose();
    _mobileController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _addressController.dispose();
    _cityController.dispose();
    _aboutSalonController.dispose();
    _weekdayHoursController.dispose();
    _saturdayHoursController.dispose();
    _sundayHoursController.dispose();
    _bankNameController.dispose();
    _bankAccountController.dispose();
    _ifscController.dispose();
    super.dispose();
  }

  /// Picks a storefront banner photo from gallery or camera and encodes it as Base64.
  Future<void> _pickBannerImage(ImageSource source) async {
    try {
      final file = await _imagePicker.pickImage(
        source: source,
        maxWidth: 1200,
        imageQuality: 80,
      );
      if (file == null || !mounted) return;

      final bytes = await file.readAsBytes();
      ref
          .read(partnerRegisterViewModelProvider.notifier)
          .setBannerImageBase64(base64Encode(bytes));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to access photo picker on this device.'),
        ),
      );
    }
  }

  /// Picks a gallery photo during Step 2 and appends it to draft state.
  Future<void> _pickGalleryImage(ImageSource source) async {
    try {
      final file = await _imagePicker.pickImage(
        source: source,
        maxWidth: 1200,
        imageQuality: 80,
      );
      if (file == null || !mounted) return;

      final bytes = await file.readAsBytes();
      final count =
          ref.read(partnerRegisterViewModelProvider).galleryImages.length + 1;
      ref.read(partnerRegisterViewModelProvider.notifier).addGalleryImage(
            PartnerGalleryImage(
              name: 'Salon Photo $count',
              imageBase64: base64Encode(bytes),
            ),
          );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to access photo picker on this device.'),
        ),
      );
    }
  }

  /// Validates Step 1 inputs + User ID availability and transitions to Step 2.
  Future<void> _handleStep1Next() async {
    final isValid = _step1FormKey.currentState?.validate() ?? false;
    if (!isValid) return;

    final ok = await ref
        .read(partnerRegisterViewModelProvider.notifier)
        .advanceToNextStep(username: _usernameController.text);

    if (!mounted) return;
    if (!ok) {
      final error = ref.read(partnerRegisterViewModelProvider).errorMessage;
      if (error != null && error.isNotEmpty) {
        await showServerMessageDialog(context, message: error);
      }
      return;
    }

    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
  }

  /// Submits complete 2-step onboarding details (`POST /api/qkaro/salon/register`).
  Future<void> _submitFinalRegistration() async {
    final isValid = _step2FormKey.currentState?.validate() ?? false;
    if (!isValid) return;

    final account = await ref
        .read(partnerRegisterViewModelProvider.notifier)
        .submitRegistration(
          salonName: _salonNameController.text,
          ownerName: _ownerNameController.text,
          mobileNumber: _mobileController.text,
          username: _usernameController.text,
          password: _passwordController.text,
          address: _addressController.text,
          city: _cityController.text,
          aboutSalon: _aboutSalonController.text,
          weekdayHours: _weekdayHoursController.text,
          saturdayHours: _saturdayHoursController.text,
          sundayHours: _sundayHoursController.text,
          bankName: _bankNameController.text,
          bankAccountNumber: _bankAccountController.text,
          ifscCode: _ifscController.text,
        );

    if (!mounted) return;
    if (account == null) {
      final error = ref.read(partnerRegisterViewModelProvider).errorMessage;
      if (error != null && error.isNotEmpty) {
        await showServerMessageDialog(context, message: error);
      }
      return;
    }

    final awaitingApproval =
        account.accountState.toLowerCase() == 'waiting' &&
            account.authToken.isEmpty;
    if (awaitingApproval) {
      final msg = account.statusMessage.isNotEmpty
          ? account.statusMessage
          : 'Salon registered successfully and is waiting for approval. 24 hours it will be active.';
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text('Registration Pending Approval'),
          content: Text(
            account.username.isNotEmpty
                ? '$msg\n\nSalon ID: ${account.username}'
                : msg,
          ),
          actions: <Widget>[
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Back to Login'),
            ),
          ],
        ),
      );
      if (!mounted) return;
      context.goNamed(AppRoutes.partnerLoginName);
    } else {
      context.goNamed(AppRoutes.partnerDashboardName);
    }
  }

  void _handleBackAction(PartnerRegisterState state) {
    if (state.currentStep > 0) {
      ref.read(partnerRegisterViewModelProvider.notifier).previousStep();
      if (_scrollController.hasClients) {
        _scrollController.jumpTo(0);
      }
    } else {
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(partnerRegisterViewModelProvider);

    return PopScope(
      canPop: state.currentStep == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && state.currentStep > 0) {
          _handleBackAction(state);
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.surface,
        body: ResponsiveFrame(
          child: Scaffold(
            backgroundColor: AppColors.surface,
            appBar: QKaroAppBar(
              title: state.currentStep == 0
                  ? 'Salon Profile Setup'
                  : 'Hours, Bank & Gallery',
              onBack: () => _handleBackAction(state),
            ),
            body: SingleChildScrollView(
              controller: _scrollController,
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
              child: state.currentStep == 0
                  ? _buildStep1Form(context, state)
                  : _buildStep2Form(context, state),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStep1Form(BuildContext context, PartnerRegisterState state) {
    final uname = state.usernameDraft;
    final hasValidUnameLen = Validators.hasValidUsernameLength(uname);
    final hasNoSpaces = Validators.hasNoWhitespace(uname);
    final hasValidUnameFormat = Validators.hasValidUsernameFormat(uname);
    final pwd = state.passwordDraft;
    final hasMinLen = Validators.hasMinPasswordLength(pwd);
    final hasUpperNum = Validators.hasUppercaseAndNumber(pwd);
    final hasSpecial = Validators.hasSpecialCharacter(pwd);

    return Form(
      key: _step1FormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const Align(
            alignment: Alignment.centerLeft,
            child: StatusBadge(
              label: 'PARTNER ONBOARDING',
              icon: Icons.storefront_outlined,
              backgroundColor: AppColors.liveSubtle,
              textColor: AppColors.secondary,
            ),
          ),
          const SizedBox(height: 14),
          // Storefront Photo Uploader Card
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.surfaceLowest,
              borderRadius: BorderRadius.circular(20),
              boxShadow: AppTheme.cardShadow,
            ),
            child: Column(
              children: <Widget>[
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: SizedBox(
                    height: 140,
                    width: double.infinity,
                    child: Stack(
                      fit: StackFit.expand,
                      children: <Widget>[
                        state.bannerImageBase64.isNotEmpty
                            ? SalonImage(
                                imageUrl: state.bannerImageBase64,
                                fit: BoxFit.cover,
                              )
                            : Container(
                                decoration: const BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: <Color>[
                                      Color(0xFFD5DCE8),
                                      Color(0xFFBFC9DA),
                                    ],
                                  ),
                                ),
                              ),
                        Container(
                          color: Colors.black.withValues(alpha: 0.25),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: <Widget>[
                              Container(
                                width: 46,
                                height: 46,
                                decoration: const BoxDecoration(
                                  color: AppColors.primaryContainer,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.add_a_photo_outlined,
                                  color: Colors.white,
                                  size: 22,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Salon Banner or Storefront Photo',
                                style: AppTypography.labelMd.copyWith(
                                  color: Colors.white,
                                ),
                              ),
                              Text(
                                'Supports JPG, PNG up to 10MB',
                                style: AppTypography.bodySm.copyWith(
                                  color: Colors.white70,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    _UploadActionPill(
                      icon: Icons.photo_library_outlined,
                      label: 'Browse Photos',
                      onTap: () => _pickBannerImage(ImageSource.gallery),
                    ),
                    const SizedBox(width: 10),
                    _UploadActionPill(
                      icon: Icons.camera_alt_outlined,
                      label: 'Camera',
                      onTap: () => _pickBannerImage(ImageSource.camera),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          // Store & Contact Details Form Card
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
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        'Store & Contact Details',
                        style: AppTypography.headlineSm,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primarySoftTint,
                        borderRadius: BorderRadius.circular(9999),
                      ),
                      child: Text(
                        'Step 1 of 2',
                        style: AppTypography.labelSm.copyWith(
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const _RequiredLabel('Salon Name'),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _salonNameController,
                  textInputAction: TextInputAction.next,
                  validator: (v) => (v == null || v.trim().length < 2)
                      ? 'Enter your salon name.'
                      : null,
                  decoration: _fieldDecoration('e.g., Looks Unisex Salon & Spa'),
                ),
                const SizedBox(height: 14),
                const _RequiredLabel('Owner / Manager Full Name'),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _ownerNameController,
                  textInputAction: TextInputAction.next,
                  validator: Validators.fullName,
                  decoration: _fieldDecoration('e.g., Rajesh Patel'),
                ),
                const SizedBox(height: 14),
                const _RequiredLabel('Mobile Number'),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _mobileController,
                  keyboardType: TextInputType.phone,
                  maxLength: 10,
                  textInputAction: TextInputAction.next,
                  validator: Validators.mobileNumber,
                  decoration: _fieldDecoration('9898012345').copyWith(
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 14),
                const _RequiredLabel('User Name'),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _usernameController,
                  textInputAction: TextInputAction.next,
                  validator: Validators.username,
                  onChanged: (val) => ref
                      .read(partnerRegisterViewModelProvider.notifier)
                      .updateUsernameDraft(val),
                  decoration: _fieldDecoration('e.g., rajesh_salon'),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceLow,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          const Icon(
                            Icons.info_outline_rounded,
                            size: 14,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Username Requirements',
                            style: AppTypography.labelSm.copyWith(
                              color: AppColors.onSurface,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      _PasswordRuleRow(
                        label: '3 to 30 characters',
                        met: hasValidUnameLen,
                      ),
                      const SizedBox(height: 4),
                      _PasswordRuleRow(
                        label: 'No spaces or whitespace allowed',
                        met: hasNoSpaces,
                      ),
                      const SizedBox(height: 4),
                      _PasswordRuleRow(
                        label: 'Start with a letter (letters, numbers, _ or .)',
                        met: hasValidUnameFormat,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                const _RequiredLabel('Password'),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _passwordController,
                  obscureText: state.obscurePassword,
                  textInputAction: TextInputAction.next,
                  validator: Validators.strongPassword,
                  onChanged: (val) => ref
                      .read(partnerRegisterViewModelProvider.notifier)
                      .updatePasswordDraft(val),
                  decoration: _fieldDecoration('Create secure password').copyWith(
                    suffixIcon: IconButton(
                      onPressed: () => ref
                          .read(partnerRegisterViewModelProvider.notifier)
                          .togglePasswordVisibility(),
                      icon: Icon(
                        state.obscurePassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        size: 20,
                        color: AppColors.outline,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceLow,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          const Icon(
                            Icons.info_outline_rounded,
                            size: 14,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Password Requirements',
                            style: AppTypography.labelSm.copyWith(
                              color: AppColors.onSurface,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      _PasswordRuleRow(
                        label: 'Minimum 8 characters',
                        met: hasMinLen,
                      ),
                      const SizedBox(height: 4),
                      _PasswordRuleRow(
                        label: 'At least 1 uppercase letter & 1 number',
                        met: hasUpperNum,
                      ),
                      const SizedBox(height: 4),
                      _PasswordRuleRow(
                        label: 'At least 1 special character',
                        met: hasSpecial,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                const _RequiredLabel('Confirm Password'),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _confirmPasswordController,
                  obscureText: state.obscureConfirmPassword,
                  textInputAction: TextInputAction.next,
                  validator: (v) => Validators.confirmPassword(
                    v,
                    _passwordController.text,
                  ),
                  decoration:
                      _fieldDecoration('Confirm your password').copyWith(
                    suffixIcon: IconButton(
                      onPressed: () => ref
                          .read(partnerRegisterViewModelProvider.notifier)
                          .toggleConfirmPasswordVisibility(),
                      icon: Icon(
                        state.obscureConfirmPassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        size: 20,
                        color: AppColors.outline,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const _RequiredLabel('Salon Physical Address'),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _addressController,
                  maxLines: 2,
                  textInputAction: TextInputAction.next,
                  validator: Validators.salonAddress,
                  decoration: _fieldDecoration(
                    'Shop / Unit No., Building Name, Street, Landmark, Area & PIN code',
                  ),
                ),
                const SizedBox(height: 14),
                const _RequiredLabel('City'),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _cityController,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  validator: Validators.city,
                  decoration: _fieldDecoration('e.g., Ahmedabad'),
                ),
                const SizedBox(height: 14),
                Text('About Salon', style: AppTypography.labelMd),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _aboutSalonController,
                  maxLines: 2,
                  textInputAction: TextInputAction.done,
                  decoration: _fieldDecoration(
                    'e.g., Unisex hair & beauty salon.',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          // Clickable Terms & Privacy Policy checkbox
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Checkbox(
                value: state.acceptedTerms,
                activeColor: AppColors.primary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(5),
                ),
                onChanged: (val) => ref
                    .read(partnerRegisterViewModelProvider.notifier)
                    .toggleAcceptedTerms(val ?? false),
              ),
              Expanded(
                child: LegalConsentText(
                  prefix: "I agree to QKaro's ",
                  textAlign: TextAlign.left,
                  style: AppTypography.bodySm.copyWith(
                    color: AppColors.onSurface,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          PrimaryCtaButton(
            label: 'Submit & Next',
            trailingIcon: Icons.arrow_forward_rounded,
            isLoading: state.isCheckingStep,
            loadingLabel: 'Checking...',
            onPressed: _handleStep1Next,
          ),
          const SizedBox(height: 14),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 4,
            children: <Widget>[
              Text(
                'Already registered your salon?',
                style: AppTypography.bodySm,
              ),
              GestureDetector(
                onTap: () => context.pop(),
                child: Text(
                  'Login here',
                  style: AppTypography.labelMd.copyWith(
                    color: AppColors.primary,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStep2Form(BuildContext context, PartnerRegisterState state) {
    return Form(
      key: _step2FormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              const StatusBadge(
                label: 'FINAL SETUP',
                icon: Icons.schedule_rounded,
                backgroundColor: AppColors.liveSubtle,
                textColor: AppColors.secondary,
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.primarySoftTint,
                  borderRadius: BorderRadius.circular(9999),
                ),
                child: Text(
                  'Step 2 of 2',
                  style: AppTypography.labelSm.copyWith(
                    color: AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // Operating Hours Card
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
                const SizedBox(height: 12),
                OperatingHoursField(
                  label: 'Mon - Fri Hours',
                  controller: _weekdayHoursController,
                  defaultFrom: const TimeOfDay(hour: 9, minute: 0),
                  defaultTo: const TimeOfDay(hour: 20, minute: 0),
                ),
                const SizedBox(height: 12),
                OperatingHoursField(
                  label: 'Saturday Hours',
                  controller: _saturdayHoursController,
                  defaultFrom: const TimeOfDay(hour: 9, minute: 0),
                  defaultTo: const TimeOfDay(hour: 21, minute: 0),
                ),
                const SizedBox(height: 12),
                OperatingHoursField(
                  label: 'Sunday Hours',
                  controller: _sundayHoursController,
                  defaultFrom: const TimeOfDay(hour: 10, minute: 0),
                  defaultTo: const TimeOfDay(hour: 18, minute: 0),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          // Bank & Payout Details Card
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
                const SizedBox(height: 12),
                Text('Bank Name', style: AppTypography.labelMd),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _bankNameController,
                  textInputAction: TextInputAction.next,
                  decoration: _fieldDecoration('e.g., HDFC Bank'),
                ),
                const SizedBox(height: 12),
                Text('Bank Account Number', style: AppTypography.labelMd),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _bankAccountController,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.next,
                  decoration: _fieldDecoration('e.g., 123456789012'),
                ),
                const SizedBox(height: 12),
                Text('IFSC Code', style: AppTypography.labelMd),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _ifscController,
                  textCapitalization: TextCapitalization.characters,
                  textInputAction: TextInputAction.done,
                  decoration: _fieldDecoration('e.g., HDFC0001234'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          // Optional Salon Gallery Card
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
                  'Salon Gallery (Optional)',
                  style: AppTypography.headlineSm,
                ),
                const SizedBox(height: 4),
                Text(
                  'Add interior or workspace photos so customers recognise your salon.',
                  style: AppTypography.bodySm,
                ),
                const SizedBox(height: 12),
                if (state.galleryImages.isNotEmpty) ...<Widget>[
                  SizedBox(
                    height: 92,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: state.galleryImages.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 10),
                      itemBuilder: (context, index) {
                        final item = state.galleryImages[index];
                        return Stack(
                          children: <Widget>[
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: SizedBox(
                                width: 92,
                                height: 92,
                                child: SalonImage(
                                  imageUrl: item.imageBase64,
                                  fit: BoxFit.cover,
                                ),
                              ),
                            ),
                            Positioned(
                              top: 4,
                              right: 4,
                              child: GestureDetector(
                                onTap: () => ref
                                    .read(partnerRegisterViewModelProvider
                                        .notifier)
                                    .removeGalleryImage(index),
                                child: Container(
                                  width: 22,
                                  height: 22,
                                  decoration: const BoxDecoration(
                                    color: Colors.black54,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.close_rounded,
                                    size: 14,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                Row(
                  children: <Widget>[
                    Expanded(
                      child: _UploadActionPill(
                        icon: Icons.photo_library_outlined,
                        label: 'Add Photo',
                        onTap: () => _pickGalleryImage(ImageSource.gallery),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _UploadActionPill(
                        icon: Icons.camera_alt_outlined,
                        label: 'Camera',
                        onTap: () => _pickGalleryImage(ImageSource.camera),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          PrimaryCtaButton(
            label: 'Submit Registration',
            trailingIcon: Icons.check_circle_outline_rounded,
            isLoading: state.isSubmitting,
            loadingLabel: 'Submitting...',
            onPressed: _submitFinalRegistration,
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: state.isSubmitting
                ? null
                : () => _handleBackAction(state),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.onSurface,
              side: const BorderSide(color: AppColors.surfaceHighest),
              padding: const EdgeInsets.symmetric(vertical: 13),
              shape: const StadiumBorder(),
            ),
            icon: const Icon(Icons.arrow_back_rounded, size: 18),
            label: const Text('Back to Store Details'),
          ),
        ],
      ),
    );
  }

  /// Soft surface fill input decoration matching the Partner Onboarding form.
  InputDecoration _fieldDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: AppTypography.bodyMd.copyWith(color: AppColors.outlineVariant),
      filled: true,
      fillColor: AppColors.surfaceLow,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.8),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.error, width: 1.5),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.error, width: 1.8),
      ),
    );
  }
}

/// Required field label with red asterisk.
class _RequiredLabel extends StatelessWidget {
  const _RequiredLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return RichText(
      text: TextSpan(
        style: AppTypography.labelMd,
        children: <InlineSpan>[
          TextSpan(text: '$label '),
          const TextSpan(
            text: '*',
            style: TextStyle(color: AppColors.error),
          ),
        ],
      ),
    );
  }
}

/// Compact pill button for Browse Photos / Camera triggers.
class _UploadActionPill extends StatelessWidget {
  const _UploadActionPill({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.primary,
        backgroundColor: AppColors.surfaceLow,
        side: const BorderSide(color: AppColors.surfaceHigh),
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      ),
      icon: Icon(icon, size: 16),
      label: Text(
        label,
        style: AppTypography.labelSm.copyWith(color: AppColors.primary),
      ),
    );
  }
}

/// Single requirement check row inside the Password Requirements box.
class _PasswordRuleRow extends StatelessWidget {
  const _PasswordRuleRow({required this.label, required this.met});

  final String label;
  final bool met;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Icon(
          met ? Icons.check_circle_rounded : Icons.check_circle_outline_rounded,
          size: 15,
          color: met ? AppColors.secondary : AppColors.outline,
        ),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            label,
            style: AppTypography.bodySm.copyWith(
              color: met ? AppColors.secondary : AppColors.onSurfaceVariant,
              fontWeight: met ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ),
      ],
    );
  }
}
