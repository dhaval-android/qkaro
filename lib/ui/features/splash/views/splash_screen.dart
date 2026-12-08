import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/di/providers.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../core/widgets/primary_cta_button.dart';
import '../../../core/widgets/qkaro_brand_logo.dart';
import '../../../core/widgets/responsive_frame.dart';

/// Default QKaro startup splash screen shown briefly while restoring any
/// cached customer or partner session before entering [WelcomeScreen].
class SplashScreen extends ConsumerStatefulWidget {
  /// Creates the default [SplashScreen].
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  bool _hasRedirected = false;

  @override
  void initState() {
    super.initState();
    _bootstrapAndRoute();
  }

  /// Waits for local session bootstrap plus a short brand display window, then
  /// opens the active session or advances to the custom welcome splash.
  Future<void> _bootstrapAndRoute() async {
    final results = await Future.wait<dynamic>(<Future<dynamic>>[
      ref.read(bootstrapSessionProvider.future),
      Future<void>.delayed(const Duration(milliseconds: 500)),
    ]);
    if (!mounted || _hasRedirected) return;

    final session = results.first as BootstrapSessionResult;
    _hasRedirected = true;

    if (session.partnerOwner != null) {
      context.goNamed(AppRoutes.partnerDashboardName);
      return;
    }

    if (session.customerSalon != null) {
      context.goNamed(
        AppRoutes.salonDetailName,
        pathParameters: <String, String>{
          'salonCode': session.customerSalon!.preferredRouteCode,
        },
      );
      return;
    }

    context.goNamed(AppRoutes.welcomeName);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      body: ResponsiveFrame(
        backgroundColor: AppColors.surface,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 28,
                    vertical: 24,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: AppTheme.floatingShadow,
                  ),
                  child: const Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      QKaroBrandIcon(size: 72),
                      SizedBox(height: 14),
                      QKaroBrandWordmark(height: 46),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                Text(
                  'Smart Walk-In Salon Queue',
                  textAlign: TextAlign.center,
                  style: AppTypography.headlineSm.copyWith(
                    color: AppColors.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Your salon, Just a Tap Away',
                  textAlign: TextAlign.center,
                  style: AppTypography.bodyMd.copyWith(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 28),
                const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Custom QKaro splash / role selection screen offering Customer (`Find a Salon`)
/// and Salon Owner (`Salon Owner? Register Here`) flows.
class WelcomeScreen extends StatelessWidget {
  /// Creates the [WelcomeScreen].
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    const sageBackdrop = Color(0xFFD5DFD7);
    const bottomFade = Color(0xFFEBF0ED);

    return Scaffold(
      backgroundColor: sageBackdrop,
      body: ResponsiveFrame(
        backgroundColor: sageBackdrop,
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            // Full-bleed minimalist salon interior photo background.
            Image.asset(
              'assets/images/splash_salon_bg.jpg',
              fit: BoxFit.cover,
              alignment: Alignment.center,
              errorBuilder: (context, error, stackTrace) => Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[
                      Color(0xFFEAF4EE),
                      Color(0xFFD2E7DB),
                    ],
                  ),
                ),
              ),
            ),
            // Smooth bottom mist fade so CTAs and version footer stay crisp.
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 270,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const <double>[0.0, 0.35, 0.72, 1.0],
                    colors: <Color>[
                      bottomFade.withValues(alpha: 0.0),
                      bottomFade.withValues(alpha: 0.55),
                      bottomFade.withValues(alpha: 0.88),
                      bottomFade.withValues(alpha: 0.96),
                    ],
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
                child: Column(
                  children: <Widget>[
                    // Top white QKaro pill displaying our brand icon + wordmark.
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 22,
                        vertical: 14,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: AppTheme.floatingShadow,
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          QKaroBrandIcon(size: 40),
                          SizedBox(width: 12),
                          QKaroBrandWordmark(height: 30),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Your salon, Just a Tap Away',
                      textAlign: TextAlign.center,
                      style: AppTypography.headlineSm.copyWith(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primary,
                        shadows: <Shadow>[
                          Shadow(
                            color: Colors.white.withValues(alpha: 0.85),
                            blurRadius: 8,
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    // Customer flow entry button -> Scan Salon screen
                    PrimaryCtaButton(
                      label: 'Find a Salon',
                      borderRadius: 16,
                      backgroundColor: AppColors.primary,
                      onPressed: () => context.pushNamed(AppRoutes.scanQrName),
                    ),
                    const SizedBox(height: 14),
                    // Salon Owner / Partner entry button -> Partner Login screen
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: OutlinedButton(
                        onPressed: () => context.pushNamed(
                          AppRoutes.partnerLoginName,
                        ),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: AppColors.primary,
                          elevation: 2,
                          shadowColor: const Color(0x1813201B),
                          side: const BorderSide(
                            color: AppColors.primary,
                            width: 1.5,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: Text(
                          'Salon Owner? Register Here',
                          style: AppTypography.labelLg.copyWith(
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'App Version ${AppConfig.appVersion}',
                      style: AppTypography.bodySm.copyWith(
                        color: AppColors.onSurfaceVariant,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
