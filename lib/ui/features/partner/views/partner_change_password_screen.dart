import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/validators.dart';
import '../../../core/widgets/primary_cta_button.dart';
import '../../../core/widgets/qkaro_app_bar.dart';
import '../../../core/widgets/responsive_frame.dart';
import '../view_models/partner_change_password_view_model.dart';

/// Partner screen allowing Salon Owners to update their account password.
class PartnerChangePasswordScreen extends ConsumerStatefulWidget {
  /// Creates the [PartnerChangePasswordScreen].
  const PartnerChangePasswordScreen({super.key});

  @override
  ConsumerState<PartnerChangePasswordScreen> createState() =>
      _PartnerChangePasswordScreenState();
}

class _PartnerChangePasswordScreenState
    extends ConsumerState<PartnerChangePasswordScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _oldCtrl = TextEditingController();
  final TextEditingController _newCtrl = TextEditingController();
  final TextEditingController _confirmCtrl = TextEditingController();

  @override
  void dispose() {
    _oldCtrl.dispose();
    _newCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  /// Validates and calls `POST /api/qkaro/salon/change/password`.
  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final ok =
        await ref.read(partnerChangePasswordViewModelProvider.notifier).submit(
              oldPassword: _oldCtrl.text,
              newPassword: _newCtrl.text,
              confirmPassword: _confirmCtrl.text,
            );

    if (!mounted) return;
    if (ok) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Password updated successfully!')),
        );
      context.pop();
    }
  }

  InputDecoration _fieldDecoration({
    required String hint,
    required bool obscure,
    required VoidCallback onToggle,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: AppTypography.bodyMd.copyWith(color: AppColors.outlineVariant),
      filled: true,
      fillColor: AppColors.surfaceLow,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      suffixIcon: IconButton(
        onPressed: onToggle,
        icon: Icon(
          obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
          size: 20,
          color: AppColors.outline,
        ),
      ),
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
    final state = ref.watch(partnerChangePasswordViewModelProvider);
    final vm = ref.read(partnerChangePasswordViewModelProvider.notifier);

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: ResponsiveFrame(
        child: Scaffold(
          backgroundColor: AppColors.surface,
          appBar: const QKaroAppBar(title: 'Change Password'),
          body: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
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
                          'Account Security',
                          style: AppTypography.headlineSm,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Update your salon owner portal password regularly to keep your store secure.',
                          style: AppTypography.bodySm,
                        ),
                        const SizedBox(height: 16),
                        Text('Current Password *', style: AppTypography.labelMd),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: _oldCtrl,
                          obscureText: state.obscureOld,
                          textInputAction: TextInputAction.next,
                          validator: (v) => (v == null || v.isEmpty)
                              ? 'Enter your current password.'
                              : null,
                          decoration: _fieldDecoration(
                            hint: 'Enter current password',
                            obscure: state.obscureOld,
                            onToggle: vm.toggleOldVisibility,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text('New Password *', style: AppTypography.labelMd),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: _newCtrl,
                          obscureText: state.obscureNew,
                          textInputAction: TextInputAction.next,
                          validator: (v) => (v == null || v.length < 3)
                              ? 'Enter a new password (min 3 chars).'
                              : null,
                          decoration: _fieldDecoration(
                            hint: 'Enter new password',
                            obscure: state.obscureNew,
                            onToggle: vm.toggleNewVisibility,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'Confirm New Password *',
                          style: AppTypography.labelMd,
                        ),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: _confirmCtrl,
                          obscureText: state.obscureConfirm,
                          textInputAction: TextInputAction.done,
                          validator: (v) =>
                              Validators.confirmPassword(v, _newCtrl.text),
                          decoration: _fieldDecoration(
                            hint: 'Confirm new password',
                            obscure: state.obscureConfirm,
                            onToggle: vm.toggleConfirmVisibility,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (state.errorMessage != null) ...<Widget>[
                    const SizedBox(height: 12),
                    Text(
                      state.errorMessage!,
                      textAlign: TextAlign.center,
                      style: AppTypography.bodySm.copyWith(
                        color: AppColors.error,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  PrimaryCtaButton(
                    label: 'Update Password',
                    leadingIcon: Icons.lock_reset_rounded,
                    isLoading: state.isSubmitting,
                    loadingLabel: 'Updating...',
                    onPressed: _submit,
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
