import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/di/providers.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/validators.dart';
import '../../../../domain/models/customer_details.dart';
import '../../../../domain/models/salon.dart';
import '../../../../domain/models/salon_service.dart';
import '../../../core/widgets/app_dialogs.dart';
import '../../../core/widgets/primary_cta_button.dart';
import '../../../core/widgets/qkaro_app_bar.dart';
import '../../../core/widgets/responsive_frame.dart';
import '../../../core/widgets/salon_image.dart';
import '../../../core/widgets/status_badge.dart';
import '../../salon_detail/view_models/salon_detail_view_model.dart';
import '../../select_services/view_models/select_services_view_model.dart';
import '../view_models/customer_details_view_model.dart';

/// Customer input screen collecting patron info and showing `about_data` fee summary.
class CustomerDetailsScreen extends ConsumerStatefulWidget {
  /// Creates the [CustomerDetailsScreen] for [salonCode].
  const CustomerDetailsScreen({super.key, required this.salonCode});

  /// Salon sequence code from the route path.
  final String salonCode;

  @override
  ConsumerState<CustomerDetailsScreen> createState() =>
      _CustomerDetailsScreenState();
}

class _CustomerDetailsScreenState extends ConsumerState<CustomerDetailsScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _mobileController = TextEditingController();
  final TextEditingController _ageController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();
  String? _servicesLoadedForKey;

  void _ensureServicesLoaded(Salon salon) {
    final key = '${salon.profileId}:${salon.salonUserId}:${salon.sequenceNo}';
    if (_servicesLoadedForKey == key) return;
    _servicesLoadedForKey = key;
    Future<void>.microtask(
      () => ref.read(selectServicesViewModelProvider.notifier).loadServices(salon),
    );
  }

  Future<void> _openAddServiceSheet(Salon salon) async {
    _ensureServicesLoaded(salon);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surfaceLowest,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => _AddServicePickerSheet(salon: salon),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _mobileController.dispose();
    _ageController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  /// Validates the form, submits `/book_token` or `/book_token/with/payment`,
  /// and navigates to the token confirmation slip.
  Future<void> _submitBooking(
    Salon salon,
    List<SalonService> selectedServices,
  ) async {
    final isValid = _formKey.currentState?.validate() ?? false;
    if (!isValid) return;

    final age = int.tryParse(_ageController.text.trim()) ?? 25;
    final userNote = _noteController.text.trim();
    final serviceNote = selectedServices.map((s) => s.name).join(', ');
    final combinedNote = userNote.isNotEmpty ? userNote : serviceNote;

    final booking =
        await ref.read(customerDetailsViewModelProvider.notifier).submitBooking(
              salon: salon,
              fullName: _nameController.text,
              mobileNumber: _mobileController.text,
              age: age,
              note: combinedNote,
              selectedServices: selectedServices,
            );

    if (!mounted) return;
    final viewState = ref.read(customerDetailsViewModelProvider);
    if (booking != null) {
      final confirmationNote =
          (viewState.statusMessage ?? '').trim().isNotEmpty
              ? viewState.statusMessage!.trim()
              : 'Token Generated! Assigned Slot: ${booking.queuNumber}';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(confirmationNote),
        ),
      );
      context.pushNamed(
        AppRoutes.tokenConfirmationName,
        pathParameters: <String, String>{'tokenId': booking.tokenRouteId},
      );
    } else {
      final error = viewState.errorMessage;
      if (error != null && error.isNotEmpty) {
        await showServerMessageDialog(
          context,
          title: 'Payment & Booking Status',
          message: error,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final salonAsync = ref.watch(salonByCodeProvider(widget.salonCode));
    final activeSalon = ref.watch(activeSalonProvider);
    final selectedServices =
        ref.watch(selectServicesViewModelProvider).selectedServices;
    final formState = ref.watch(customerDetailsViewModelProvider);
    final progressMessage = formState.progressMessage;

    return PopScope(
      canPop: progressMessage == null,
      child: Stack(
        children: <Widget>[
          Scaffold(
      backgroundColor: AppColors.surface,
      body: ResponsiveFrame(
        child: Scaffold(
          backgroundColor: AppColors.surface,
          appBar: const QKaroAppBar(title: 'Book Token'),
          body: salonAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => Center(
              child: Text(error.toString(), style: AppTypography.bodyMd),
            ),
            data: (fetchedSalon) {
              final salon = (activeSalon != null &&
                      (activeSalon.profileId == fetchedSalon.profileId ||
                          (activeSalon.salonUserId.isNotEmpty &&
                              activeSalon.salonUserId ==
                                  fetchedSalon.salonUserId)))
                  ? activeSalon
                  : fetchedSalon;
              _ensureServicesLoaded(salon);
              final totalLabel =
                  Formatters.inr(salon.totalAmount, showDecimals: true);

              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Container(
                                width: 24,
                                height: 24,
                                decoration: const BoxDecoration(
                                  color: AppColors.primaryContainer,
                                  shape: BoxShape.circle,
                                ),
                                child: Center(
                                  child: Text(
                                    '2',
                                    style: AppTypography.labelSm.copyWith(
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text('Step 2 of 2', style: AppTypography.labelMd),
                            ],
                          ),
                          const StatusBadge(
                            label: 'Direct Walk-In',
                            backgroundColor: AppColors.liveSubtle,
                            textColor: AppColors.secondary,
                            dotColor: AppColors.secondary,
                            pulsing: true,
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      _BookingTicketSummaryCard(
                        salon: salon,
                        selectedServices: selectedServices,
                      ),
                      const SizedBox(height: 16),
                      _BookingServicesSection(
                        selectedServices: selectedServices,
                        onAddServiceTap: () => _openAddServiceSheet(salon),
                        onRemoveServiceTap: (serviceId) => ref
                            .read(selectServicesViewModelProvider.notifier)
                            .removeService(serviceId),
                      ),
                      const SizedBox(height: 20),
                      const _FieldLabel(label: 'Full Name'),
                      const SizedBox(height: 6),
                      _RoundedFormInput(
                        controller: _nameController,
                        hintText: 'Enter full name',
                        prefixIcon: Icons.person_outline_rounded,
                        textInputAction: TextInputAction.next,
                        validator: Validators.fullName,
                      ),
                      const SizedBox(height: 16),
                      const _FieldLabel(label: 'Mobile Number'),
                      const SizedBox(height: 6),
                      _RoundedFormInput(
                        controller: _mobileController,
                        hintText: 'Enter 10-digit mobile number',
                        prefixIcon: Icons.phone_outlined,
                        keyboardType: TextInputType.phone,
                        textInputAction: TextInputAction.next,
                        maxLength: 10,
                        leadingChipText: AppConstants.defaultCountryCode,
                        validator: Validators.mobileNumber,
                      ),
                      const SizedBox(height: 6),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Text(
                          'Token live tracking link will be sent to this number.',
                          style: AppTypography.bodySm.copyWith(
                            color: AppColors.outline,
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: <Widget>[
                          const _FieldLabel(label: 'Select Gender'),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'For stylist allocation',
                              style: AppTypography.bodySm.copyWith(
                                color: AppColors.outline,
                                fontWeight: FontWeight.w600,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: Gender.values.map((gender) {
                          final isSelected = formState.selectedGender == gender;
                          return Expanded(
                            child: Padding(
                              padding: EdgeInsets.only(
                                right: gender == Gender.other ? 0 : 10,
                              ),
                              child: _GenderPill(
                                label: gender.label,
                                isSelected: isSelected,
                                onTap: () => ref
                                    .read(customerDetailsViewModelProvider
                                        .notifier)
                                    .selectGender(gender),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 18),
                      const _FieldLabel(label: 'Age Details'),
                      const SizedBox(height: 8),
                      _RoundedFormInput(
                        controller: _ageController,
                        hintText: 'Age (e.g. 28 Years)',
                        prefixIcon: Icons.cake_outlined,
                        keyboardType: TextInputType.number,
                        textInputAction: TextInputAction.next,
                        maxLength: 3,
                        suffixBadgeText: 'YEARS',
                        validator: Validators.age,
                      ),
                      const SizedBox(height: 18),
                      Text('Note / Preferences (Optional)',
                          style: AppTypography.labelMd),
                      const SizedBox(height: 8),
                      _RoundedFormInput(
                        controller: _noteController,
                        hintText: 'e.g., Haircut + beard trim preferences',
                        prefixIcon: Icons.notes_rounded,
                        textInputAction: TextInputAction.done,
                        validator: (_) => null,
                      ),
                      const SizedBox(height: 22),
                      _AdvancePaymentSummaryCard(salon: salon),
                      const SizedBox(height: 18),
                      PrimaryCtaButton(
                        label: salon.totalAmount > 0
                            ? 'Pay $totalLabel & Book Token'
                            : 'Confirm & Book Token',
                        leadingIcon: salon.totalAmount > 0
                            ? Icons.lock_open_rounded
                            : Icons.check_circle_outline_rounded,
                        isLoading: formState.isSubmitting,
                        loadingLabel: salon.totalAmount > 0
                            ? 'Processing Payment...'
                            : 'Booking Token...',
                        onPressed: () =>
                            _submitBooking(salon, selectedServices),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        salon.totalAmount > 0
                            ? 'By tapping "Pay $totalLabel & Book Token", you confirm your walk-in token request & QKaro terms.'
                            : 'No advance payment required. Tap "Confirm & Book Token" to join the live queue.',
                        textAlign: TextAlign.center,
                        style: AppTypography.bodySm.copyWith(
                          color: AppColors.outline,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    ),
          if (progressMessage != null)
            _BookingProgressDialog(message: progressMessage),
        ],
      ),
    );
  }
}

/// Non-dismissible progress dialog shown while contacting the booking server
/// before opening Razorpay Checkout and while updating payment status after.
class _BookingProgressDialog extends StatelessWidget {
  const _BookingProgressDialog({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: <Widget>[
        const ModalBarrier(dismissible: false, color: Colors.black54),
        Center(
          child: Dialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 22),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const SizedBox(
                    width: 26,
                    height: 26,
                    child: CircularProgressIndicator(strokeWidth: 2.8),
                  ),
                  const SizedBox(width: 18),
                  Flexible(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Please Wait',
                          style: AppTypography.headlineSm,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          message,
                          style: AppTypography.bodySm.copyWith(
                            color: AppColors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Ticket-style salon & service summary card with perforated side cutouts.
class _BookingTicketSummaryCard extends StatelessWidget {
  const _BookingTicketSummaryCard({
    required this.salon,
    required this.selectedServices,
  });

  final Salon salon;
  final List<SalonService> selectedServices;

  @override
  Widget build(BuildContext context) {
    final serviceSummary = selectedServices.isEmpty
        ? 'Direct Walk-in Token'
        : selectedServices.map((s) => s.name).join(', ');

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceLowest,
        borderRadius: BorderRadius.circular(18),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
            child: Row(
              children: <Widget>[
                SalonImage(
                  imageUrl: salon.imageUrl,
                  width: 56,
                  height: 56,
                  borderRadius: 14,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          const Icon(
                            Icons.storefront_rounded,
                            size: 18,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              salon.name,
                              style: AppTypography.headlineSm,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        serviceSummary,
                        style: AppTypography.bodyMd,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Row(
            children: <Widget>[
              Container(
                width: 8,
                height: 16,
                decoration: const BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.horizontal(
                    right: Radius.circular(9999),
                  ),
                ),
              ),
              const Expanded(
                child: Divider(
                  height: 1,
                  color: AppColors.surfaceHighest,
                ),
              ),
              Container(
                width: 8,
                height: 16,
                decoration: const BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.horizontal(
                    left: Radius.circular(9999),
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Expanded(
                  child: Row(
                    children: <Widget>[
                      const Icon(
                        Icons.verified_outlined,
                        size: 16,
                        color: AppColors.secondary,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'Live Token Slot Ready',
                          style: AppTypography.bodySm,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (salon.salonUserId.isNotEmpty)
                  Text(
                    salon.salonUserId,
                    style: AppTypography.labelSm.copyWith(
                      color: AppColors.primary,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Required field label with red asterisk indicator.
class _FieldLabel extends StatelessWidget {
  const _FieldLabel({required this.label});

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

/// Rounded white text field matching the Electric Queue form input style.
class _RoundedFormInput extends StatelessWidget {
  const _RoundedFormInput({
    required this.controller,
    required this.hintText,
    required this.prefixIcon,
    required this.validator,
    this.keyboardType,
    this.textInputAction,
    this.maxLength,
    this.leadingChipText,
    this.suffixBadgeText,
  });

  final TextEditingController controller;
  final String hintText;
  final IconData prefixIcon;
  final String? Function(String?) validator;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final int? maxLength;
  final String? leadingChipText;
  final String? suffixBadgeText;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      maxLength: maxLength,
      validator: validator,
      style: AppTypography.bodyLg,
      decoration: InputDecoration(
        counterText: '',
        hintText: hintText,
        hintStyle: AppTypography.bodyLg.copyWith(
          color: AppColors.outlineVariant,
        ),
        filled: true,
        fillColor: AppColors.surfaceLowest,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 15,
        ),
        prefixIcon: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const SizedBox(width: 14),
            Icon(prefixIcon, size: 20, color: AppColors.outline),
            if (leadingChipText != null) ...<Widget>[
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.surfaceLow,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  leadingChipText!,
                  style: AppTypography.labelMd,
                ),
              ),
            ],
            const SizedBox(width: 8),
          ],
        ),
        suffixIcon: suffixBadgeText != null
            ? Padding(
                padding: const EdgeInsets.only(right: 14),
                child: Center(
                  widthFactor: 1.0,
                  child: Text(
                    suffixBadgeText!,
                    style: AppTypography.labelSm.copyWith(
                      color: AppColors.outline,
                    ),
                  ),
                ),
              )
            : null,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.surfaceHighest),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.surfaceHighest),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.error, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.error, width: 2),
        ),
      ),
    );
  }
}

/// Interactive pill selector button for customer gender.
class _GenderPill extends StatelessWidget {
  const _GenderPill({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      height: 48,
      decoration: BoxDecoration(
        color: isSelected ? AppColors.primary : AppColors.surfaceLowest,
        borderRadius: BorderRadius.circular(9999),
        boxShadow: isSelected
            ? const <BoxShadow>[
                BoxShadow(
                  color: Color(0x400050CB),
                  blurRadius: 14,
                  offset: Offset(0, 4),
                ),
              ]
            : AppTheme.cardShadow,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(9999),
          onTap: onTap,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              if (isSelected) ...<Widget>[
                const Icon(Icons.check_rounded, size: 17, color: Colors.white),
                const SizedBox(width: 5),
              ],
              Text(
                label,
                style: AppTypography.labelMd.copyWith(
                  color: isSelected ? Colors.white : AppColors.onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Itemized advance payment breakdown card driven by `about_data` fields.
class _AdvancePaymentSummaryCard extends StatelessWidget {
  const _AdvancePaymentSummaryCard({required this.salon});

  final Salon salon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceLowest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.outlineVariant.withValues(alpha: 0.45),
        ),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Column(
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Expanded(
                child: Row(
                  children: <Widget>[
                    const Icon(
                      Icons.verified_user_outlined,
                      size: 20,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'Advance Payment Summary',
                        style: AppTypography.headlineSm,
                      ),
                    ),
                  ],
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const Icon(
                    Icons.lock_outline_rounded,
                    size: 15,
                    color: AppColors.secondary,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'Instant Confirm',
                    style: AppTypography.labelSm.copyWith(
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const Divider(height: 22, color: AppColors.surfaceHighest),
          _FeeRow(
            label: 'Advance Amount',
            amount: salon.advanceAmount,
          ),
          const SizedBox(height: 8),
          _FeeRow(
            label: 'Tax Amount',
            amount: salon.taxAmount,
          ),
          const SizedBox(height: 8),
          _FeeRow(
            label: 'Platform Fee',
            amount: salon.platformFee,
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color: AppColors.surfaceLow,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Total Payable Amount:',
                    style: AppTypography.labelLg.copyWith(
                      color: AppColors.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  Formatters.inr(salon.totalAmount, showDecimals: true),
                  style: AppTypography.headlineSm.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Single fee line item inside [_AdvancePaymentSummaryCard].
class _FeeRow extends StatelessWidget {
  const _FeeRow({required this.label, required this.amount});

  final String label;
  final double amount;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Expanded(child: Text(label, style: AppTypography.bodyMd)),
        const SizedBox(width: 8),
        Text(
          Formatters.inr(amount, showDecimals: true),
          style: AppTypography.labelMd.copyWith(color: AppColors.onSurface),
        ),
      ],
    );
  }
}

/// Form section listing selected services with delete actions and an Add Service
/// button for both direct walk-in and service-first booking flows.
class _BookingServicesSection extends StatelessWidget {
  const _BookingServicesSection({
    required this.selectedServices,
    required this.onAddServiceTap,
    required this.onRemoveServiceTap,
  });

  final List<SalonService> selectedServices;
  final VoidCallback onAddServiceTap;
  final ValueChanged<String> onRemoveServiceTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surfaceLowest,
        borderRadius: BorderRadius.circular(18),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(
                Icons.content_cut_rounded,
                size: 18,
                color: AppColors.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Row(
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        'Selected Services',
                        style: AppTypography.labelLg.copyWith(
                          color: AppColors.onSurface,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (selectedServices.isNotEmpty) ...<Widget>[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primarySoftTint,
                          borderRadius: BorderRadius.circular(9999),
                        ),
                        child: Text(
                          '${selectedServices.length}',
                          style: AppTypography.labelSm.copyWith(
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: onAddServiceTap,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  minimumSize: const Size(0, 34),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  shape: const StadiumBorder(),
                ),
                icon: const Icon(Icons.add_rounded, size: 17),
                label: Text(
                  'Add Service',
                  style: AppTypography.labelSm.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (selectedServices.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.surfaceLow,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'No services selected (Direct Walk-In). Tap "Add Service" to pick services.',
                style: AppTypography.bodySm.copyWith(
                  color: AppColors.onSurfaceVariant,
                ),
              ),
            )
          else
            Column(
              children: selectedServices.map((service) {
                final metaParts = <String>[
                  if ((service.durationMinutes ?? 0) > 0)
                    '~${service.durationMinutes} mins',
                  if ((service.priceInr ?? 0) > 0)
                    Formatters.inr(service.priceInr!),
                ];
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceLow,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.surfaceHigh),
                    ),
                    child: Row(
                      children: <Widget>[
                        const Icon(
                          Icons.check_circle_rounded,
                          size: 18,
                          color: AppColors.secondary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                service.name,
                                style: AppTypography.labelMd.copyWith(
                                  color: AppColors.onSurface,
                                ),
                              ),
                              if (metaParts.isNotEmpty)
                                Text(
                                  metaParts.join(' • '),
                                  style: AppTypography.bodySm.copyWith(
                                    color: AppColors.onSurfaceVariant,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Remove service',
                          visualDensity: VisualDensity.compact,
                          onPressed: () => onRemoveServiceTap(service.id),
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            size: 20,
                            color: AppColors.error,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }
}

/// Modal bottom sheet allowing customers to add or toggle salon services during booking.
class _AddServicePickerSheet extends ConsumerWidget {
  const _AddServicePickerSheet({required this.salon});

  final Salon salon;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final servicesState = ref.watch(selectServicesViewModelProvider);
    final selectedCount = servicesState.selectedIds.length;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.72,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.surfaceHighest,
                    borderRadius: BorderRadius.circular(9999),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text('Select Services', style: AppTypography.headlineSm),
                        const SizedBox(height: 2),
                        Text(
                          'Tap services to add or remove from your booking',
                          style: AppTypography.bodySm,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (servicesState.isLoading && servicesState.services.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 36),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (servicesState.errorMessage != null &&
                  servicesState.services.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 28),
                  child: Column(
                    children: <Widget>[
                      Text(
                        servicesState.errorMessage!,
                        textAlign: TextAlign.center,
                        style: AppTypography.bodyMd.copyWith(
                          color: AppColors.error,
                        ),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton(
                        onPressed: () => ref
                            .read(selectServicesViewModelProvider.notifier)
                            .loadServices(salon, forceRefresh: true),
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                )
              else if (servicesState.services.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 28),
                  child: Text(
                    'No services listed for this salon yet. You can continue with a Direct Walk-In booking.',
                    textAlign: TextAlign.center,
                    style: AppTypography.bodyMd,
                  ),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: servicesState.services.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final service = servicesState.services[index];
                      final isSelected =
                          servicesState.selectedIds.contains(service.id);
                      final meta = <String>[
                        if ((service.durationMinutes ?? 0) > 0)
                          '~${service.durationMinutes} mins',
                        if ((service.priceInr ?? 0) > 0)
                          Formatters.inr(service.priceInr!),
                      ].join(' • ');

                      return InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () => ref
                            .read(selectServicesViewModelProvider.notifier)
                            .toggleService(service.id),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? AppColors.primarySoftTint
                                : AppColors.surfaceLow,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isSelected
                                  ? AppColors.primary
                                  : AppColors.surfaceHigh,
                            ),
                          ),
                          child: Row(
                            children: <Widget>[
                              Icon(
                                isSelected
                                    ? Icons.check_box_rounded
                                    : Icons.check_box_outline_blank_rounded,
                                color: isSelected
                                    ? AppColors.primary
                                    : AppColors.outline,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      service.name,
                                      style: AppTypography.labelMd.copyWith(
                                        color: AppColors.onSurface,
                                      ),
                                    ),
                                    if (meta.isNotEmpty)
                                      Text(
                                        meta,
                                        style: AppTypography.bodySm.copyWith(
                                          color: AppColors.onSurfaceVariant,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              const SizedBox(height: 14),
              PrimaryCtaButton(
                label: selectedCount > 0
                    ? 'Done ($selectedCount Selected)'
                    : 'Done',
                borderRadius: 14,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
