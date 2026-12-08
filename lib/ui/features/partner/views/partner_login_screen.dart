import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/validators.dart';
import '../../../core/widgets/app_dialogs.dart';
import '../../../core/widgets/primary_cta_button.dart';
import '../../../core/widgets/qkaro_brand_logo.dart';
import '../../../core/widgets/responsive_frame.dart';
import '../view_models/partner_login_view_model.dart';

/// Partner Portal sign-in screen for salon owners and managers.
class PartnerLoginScreen extends ConsumerStatefulWidget {
  /// Creates the [PartnerLoginScreen].
  const PartnerLoginScreen({super.key});

  @override
  ConsumerState<PartnerLoginScreen> createState() => _PartnerLoginScreenState();
}

class _PartnerLoginScreenState extends ConsumerState<PartnerLoginScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  /// Validates credentials, authenticates via [PartnerLoginViewModel], and opens Dashboard.
  Future<void> _submitLogin() async {
    final isValid = _formKey.currentState?.validate() ?? false;
    if (!isValid) return;

    final account = await ref
        .read(partnerLoginViewModelProvider.notifier)
        .login(
          usernameOrMobile: _usernameController.text,
          password: _passwordController.text,
        );

    if (!mounted) return;
    if (account != null) {
      context.goNamed(AppRoutes.partnerDashboardName);
    } else {
      final error = ref.read(partnerLoginViewModelProvider).errorMessage;
      if (error != null && error.isNotEmpty) {
        await showServerMessageDialog(context, message: error);
      }
    }
  }

  /// Displays partner support & password recovery guidance dialog.
  Future<void> _showSupportDialog({String title = 'Partner Support'}) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: const Text(
          'Need help accessing your QKaro Partner Portal or resetting your password? Contact QKaro Partner Support at support@qkaro.in or +91 8200282067.',
        ),
        actions: <Widget>[
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Got It'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(partnerLoginViewModelProvider);

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: ResponsiveFrame(
        child: Scaffold(
          backgroundColor: AppColors.surface,
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    // Top Bar: Back, Partner Portal Pill, Support Icon
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        _CircleIconButton(
                          icon: Icons.arrow_back_rounded,
                          tooltip: 'Back',
                          onTap: () {
                            if (context.canPop()) {
                              context.pop();
                            } else {
                              context.goNamed(AppRoutes.welcomeName);
                            }
                          },
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primarySoftTint,
                            borderRadius: BorderRadius.circular(9999),
                            border: Border.all(color: AppColors.primaryFixed),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              const Icon(
                                Icons.storefront_outlined,
                                size: 15,
                                color: AppColors.primary,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'PARTNER PORTAL',
                                style: AppTypography.labelSm.copyWith(
                                  color: AppColors.primary,
                                  letterSpacing: 0.8,
                                ),
                              ),
                            ],
                          ),
                        ),
                        _CircleIconButton(
                          icon: Icons.help_outline_rounded,
                          tooltip: 'Partner Help',
                          onTap: () => _showSupportDialog(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 28),
                    // Brand Partner Icon + Wordmark
                    Center(
                      child: Container(
                        width: 76,
                        height: 76,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: AppTheme.primaryButtonGlow,
                        ),
                        child: const Center(
                          child: QKaroBrandIcon(size: 68),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Center(
                      child: QKaroBrandWordmark(height: 26),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Salon Owner Login',
                      textAlign: TextAlign.center,
                      style: AppTypography.headlineLg.copyWith(fontSize: 26),
                    ),
                    const SizedBox(height: 8),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        'Manage your live queues, stylists, and walk-in tokens in real-time.',
                        textAlign: TextAlign.center,
                        style: AppTypography.bodyMd,
                      ),
                    ),
                    const SizedBox(height: 26),
                    Text(
                      'Username / Mobile Number',
                      style: AppTypography.labelMd,
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _usernameController,
                      textInputAction: TextInputAction.next,
                      validator: Validators.usernameOrMobile,
                      onChanged: (_) => ref
                          .read(partnerLoginViewModelProvider.notifier)
                          .clearError(),
                      decoration: _inputDecoration(
                        hint: 'e.g. 9876543210 or salon_id',
                        prefixIcon: Icons.person_outline_rounded,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Text('Password', style: AppTypography.labelMd),
                        TextButton(
                          onPressed: () => _showSupportDialog(
                            title: 'Reset Partner Password',
                          ),
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.zero,
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: Text(
                            'Forgot Password?',
                            style: AppTypography.labelMd.copyWith(
                              color: AppColors.primary,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _passwordController,
                      obscureText: state.obscurePassword,
                      textInputAction: TextInputAction.done,
                      validator: (val) => (val == null || val.isEmpty)
                          ? 'Please enter your password.'
                          : null,
                      onChanged: (_) => ref
                          .read(partnerLoginViewModelProvider.notifier)
                          .clearError(),
                      onFieldSubmitted: (_) => _submitLogin(),
                      decoration: _inputDecoration(
                        hint: 'Enter your password',
                        prefixIcon: Icons.lock_outline_rounded,
                        suffixIcon: IconButton(
                          onPressed: () => ref
                              .read(partnerLoginViewModelProvider.notifier)
                              .togglePasswordVisibility(),
                          icon: Icon(
                            state.obscurePassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            color: AppColors.outline,
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Expanded(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () => ref
                                .read(partnerLoginViewModelProvider.notifier)
                                .toggleKeepRegistered(!state.keepRegistered),
                            child: Row(
                              children: <Widget>[
                                SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: Checkbox(
                                    value: state.keepRegistered,
                                    activeColor: AppColors.primary,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    onChanged: (val) => ref
                                        .read(partnerLoginViewModelProvider
                                            .notifier)
                                        .toggleKeepRegistered(val ?? true),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    'Keep this device registered',
                                    style: AppTypography.bodySm.copyWith(
                                      color: AppColors.onSurface,
                                      fontWeight: FontWeight.w500,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            const Icon(
                              Icons.verified_user_outlined,
                              size: 14,
                              color: AppColors.secondary,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '256-bit Secure',
                              style: AppTypography.labelSm.copyWith(
                                color: AppColors.secondary,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),
                    PrimaryCtaButton(
                      label: 'Login to Dashboard',
                      trailingIcon: Icons.arrow_forward_rounded,
                      isLoading: state.isSubmitting,
                      loadingLabel: 'Signing In...',
                      onPressed: _submitLogin,
                    ),
                    const SizedBox(height: 24),
                    Row(
                      children: <Widget>[
                        const Expanded(
                          child: Divider(
                            color: AppColors.surfaceHighest,
                            height: 1,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          child: Text(
                            'NEW TO QKARO',
                            style: AppTypography.labelSm.copyWith(
                              color: AppColors.outline,
                              letterSpacing: 1.0,
                            ),
                          ),
                        ),
                        const Expanded(
                          child: Divider(
                            color: AppColors.surfaceHighest,
                            height: 1,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      height: 50,
                      child: FilledButton.icon(
                        onPressed: () =>
                            context.pushNamed(AppRoutes.partnerRegisterName),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.surfaceLow,
                          foregroundColor: AppColors.primary,
                          elevation: 0,
                          shape: const StadiumBorder(),
                        ),
                        icon: const Icon(
                          Icons.add_business_outlined,
                          size: 19,
                        ),
                        label: Text(
                          'Salon Owner? Register your Salon',
                          style: AppTypography.labelMd.copyWith(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 4,
                      children: <Widget>[
                        Text(
                          'Looking to book a haircut instead?',
                          style: AppTypography.bodySm,
                        ),
                        GestureDetector(
                          onTap: () => context.goNamed(AppRoutes.scanQrName),
                          child: Text(
                            'Join a Queue',
                            style: AppTypography.labelMd.copyWith(
                              color: AppColors.primary,
                              fontSize: 12,
                              decoration: TextDecoration.underline,
                              decorationColor: AppColors.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    const LegalConsentText(
                      prefix: 'By logging in, you agree to our ',
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'QKaro Business ${AppConfig.appVersion} • Partner Edition',
                      textAlign: TextAlign.center,
                      style: AppTypography.labelSm.copyWith(
                        color: AppColors.outlineVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Shared input decoration matching the Partner Login design.
  InputDecoration _inputDecoration({
    required String hint,
    required IconData prefixIcon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: AppTypography.bodyLg.copyWith(color: AppColors.outlineVariant),
      filled: true,
      fillColor: AppColors.surfaceLowest,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
      prefixIcon: Icon(prefixIcon, color: AppColors.outline, size: 20),
      suffixIcon: suffixIcon,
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
    );
  }
}

/// Circular subtle icon button for the Partner Login top bar.
class _CircleIconButton extends StatelessWidget {
  const _CircleIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: AppColors.surfaceLowest,
        shape: const CircleBorder(),
        elevation: 1,
        shadowColor: const Color(0x120F172A),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(icon, size: 20, color: AppColors.onSurface),
          ),
        ),
      ),
    );
  }
}
