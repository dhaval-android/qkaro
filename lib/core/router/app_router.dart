import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../ui/features/customer_details/views/customer_details_screen.dart';
import '../../ui/features/live_token_status/views/live_token_status_screen.dart';
import '../../ui/features/partner/views/partner_billing_screen.dart';
import '../../ui/features/partner/views/partner_change_password_screen.dart';
import '../../ui/features/partner/views/partner_dashboard_screen.dart';
import '../../ui/features/partner/views/partner_edit_salon_screen.dart';
import '../../ui/features/partner/views/partner_gallery_screen.dart';
import '../../ui/features/partner/views/partner_login_screen.dart';
import '../../ui/features/partner/views/partner_manage_services_screen.dart';
import '../../ui/features/partner/views/partner_qr_screen.dart';
import '../../ui/features/partner/views/partner_register_screen.dart';
import '../../ui/features/partner/views/partner_tokens_screen.dart';
import '../../ui/features/salon_detail/views/about_salon_screen.dart';
import '../../ui/features/salon_detail/views/salon_detail_screen.dart';
import '../../ui/features/scan_qr/views/scan_qr_screen.dart';
import '../../ui/features/select_services/views/select_services_screen.dart';
import '../../ui/features/splash/views/splash_screen.dart';
import '../../ui/features/token_confirmation/views/token_confirmation_screen.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import 'app_routes.dart';

/// Provides the central [GoRouter] instance supporting Android, iOS, and Web URLs.
final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: AppRoutes.splashPath,
    routes: <RouteBase>[
      GoRoute(
        path: AppRoutes.splashPath,
        name: AppRoutes.splashName,
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: AppRoutes.welcomePath,
        name: AppRoutes.welcomeName,
        builder: (context, state) => const WelcomeScreen(),
      ),
      GoRoute(
        path: AppRoutes.scanQrPath,
        name: AppRoutes.scanQrName,
        builder: (context, state) => const ScanQrScreen(),
      ),
      GoRoute(
        path: AppRoutes.salonDetailPath,
        name: AppRoutes.salonDetailName,
        builder: (context, state) {
          final salonCode = state.pathParameters['salonCode'] ?? '';
          return SalonDetailScreen(salonCode: salonCode);
        },
      ),
      GoRoute(
        path: AppRoutes.aboutSalonPath,
        name: AppRoutes.aboutSalonName,
        builder: (context, state) {
          final salonCode = state.pathParameters['salonCode'] ?? '';
          return AboutSalonScreen(salonCode: salonCode);
        },
      ),
      GoRoute(
        path: AppRoutes.selectServicesPath,
        name: AppRoutes.selectServicesName,
        builder: (context, state) {
          final salonCode = state.pathParameters['salonCode'] ?? '';
          return SelectServicesScreen(salonCode: salonCode);
        },
      ),
      GoRoute(
        path: AppRoutes.customerDetailsPath,
        name: AppRoutes.customerDetailsName,
        builder: (context, state) {
          final salonCode = state.pathParameters['salonCode'] ?? '';
          return CustomerDetailsScreen(salonCode: salonCode);
        },
      ),
      GoRoute(
        path: AppRoutes.tokenConfirmationPath,
        name: AppRoutes.tokenConfirmationName,
        builder: (context, state) {
          final tokenId = state.pathParameters['tokenId'] ?? '';
          return TokenConfirmationScreen(tokenId: tokenId);
        },
      ),
      GoRoute(
        path: AppRoutes.liveTokenStatusPath,
        name: AppRoutes.liveTokenStatusName,
        builder: (context, state) {
          final tokenId = state.pathParameters['tokenId'] ?? '';
          return LiveTokenStatusScreen(tokenId: tokenId);
        },
      ),
      GoRoute(
        path: AppRoutes.partnerLoginPath,
        name: AppRoutes.partnerLoginName,
        builder: (context, state) => const PartnerLoginScreen(),
      ),
      GoRoute(
        path: AppRoutes.partnerRegisterPath,
        name: AppRoutes.partnerRegisterName,
        builder: (context, state) => const PartnerRegisterScreen(),
      ),
      GoRoute(
        path: AppRoutes.partnerDashboardPath,
        name: AppRoutes.partnerDashboardName,
        builder: (context, state) => const PartnerDashboardScreen(),
      ),
      GoRoute(
        path: AppRoutes.partnerManageServicesPath,
        name: AppRoutes.partnerManageServicesName,
        builder: (context, state) => const PartnerManageServicesScreen(),
      ),
      GoRoute(
        path: AppRoutes.partnerEditSalonPath,
        name: AppRoutes.partnerEditSalonName,
        builder: (context, state) => const PartnerEditSalonScreen(),
      ),
      GoRoute(
        path: AppRoutes.partnerGalleryPath,
        name: AppRoutes.partnerGalleryName,
        builder: (context, state) => const PartnerGalleryScreen(),
      ),
      GoRoute(
        path: AppRoutes.partnerChangePasswordPath,
        name: AppRoutes.partnerChangePasswordName,
        builder: (context, state) => const PartnerChangePasswordScreen(),
      ),
      GoRoute(
        path: AppRoutes.partnerBillingPath,
        name: AppRoutes.partnerBillingName,
        builder: (context, state) => const PartnerBillingScreen(),
      ),
      GoRoute(
        path: AppRoutes.partnerTokensPath,
        name: AppRoutes.partnerTokensName,
        builder: (context, state) => const PartnerTokensScreen(),
      ),
      GoRoute(
        path: AppRoutes.partnerQrPath,
        name: AppRoutes.partnerQrName,
        builder: (context, state) => const PartnerQrScreen(),
      ),
    ],
    errorBuilder: (context, state) => _RouteErrorScreen(
      message: state.error?.toString() ?? 'Page not found.',
    ),
  );
});

/// Graceful fallback view displayed when a deep link or unknown route fails.
class _RouteErrorScreen extends StatelessWidget {
  const _RouteErrorScreen({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(
                Icons.explore_off_rounded,
                size: 56,
                color: AppColors.primaryContainer,
              ),
              const SizedBox(height: 16),
              Text('Route Not Found', style: AppTypography.headlineMd),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: AppTypography.bodyMd,
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: () => context.goNamed(AppRoutes.welcomeName),
                child: const Text('Return to QKaro Home'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
