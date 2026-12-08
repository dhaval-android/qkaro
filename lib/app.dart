import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/di/providers.dart';
import 'core/notifications/fcm_notification_service.dart';
import 'core/router/app_router.dart';
import 'core/router/app_routes.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/app_typography.dart';
import 'ui/features/live_token_status/view_models/live_token_status_view_model.dart';
import 'ui/features/partner/view_models/partner_tokens_view_model.dart';

/// Root widget configuring [MaterialApp.router] and custom FCM notifications.
class QKaroSalonApp extends ConsumerStatefulWidget {
  /// Creates a [QKaroSalonApp].
  const QKaroSalonApp({super.key});

  @override
  ConsumerState<QKaroSalonApp> createState() => _QKaroSalonAppState();
}

class _QKaroSalonAppState extends ConsumerState<QKaroSalonApp> {
  final GlobalKey<ScaffoldMessengerState> _scaffoldMessengerKey =
      GlobalKey<ScaffoldMessengerState>();
  StreamSubscription<RemoteMessage>? _fcmSub;
  StreamSubscription<FcmNotificationPayload>? _tapSub;

  @override
  void initState() {
    super.initState();
    final fcmService = ref.read(fcmServiceProvider);
    _fcmSub = fcmService.onForegroundMessage.listen(_showForegroundNotification);
    _tapSub = fcmService.onNotificationTap.listen(_handleNotificationTap);

    final launchPayload = fcmService.takePendingLaunchPayload();
    if (launchPayload != null) {
      Future<void>.delayed(const Duration(milliseconds: 900), () {
        if (mounted) {
          _handleNotificationTap(launchPayload);
        }
      });
    }
  }

  void _handleNotificationTap(FcmNotificationPayload payload) {
    final router = ref.read(appRouterProvider);
    final partner = ref.read(activePartnerOwnerProvider);
    if (partner != null) {
      ref
          .read(partnerTokensViewModelProvider.notifier)
          .loadTokens(forceRefresh: true);
      router.goNamed(AppRoutes.partnerDashboardName);
      return;
    }

    final salon = ref.read(activeSalonProvider);
    if (salon != null) {
      ref.read(liveTokenStatusViewModelProvider.notifier).refreshStatus();
      final activeBooking = ref.read(activeTokenBookingProvider);
      final targetId = payload.orderId.isNotEmpty
          ? payload.orderId
          : (activeBooking?.tokenRouteId ?? salon.preferredRouteCode);
      router.pushNamed(
        AppRoutes.liveTokenStatusName,
        pathParameters: <String, String>{'tokenId': targetId},
      );
    }
  }

  void _showForegroundNotification(RemoteMessage message) {
    final payload = FcmNotificationPayload.fromRemoteMessage(message);
    if (!payload.hasDisplayContent) return;

    _scaffoldMessengerKey.currentState
      ?..removeCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: AppColors.primary,
          duration: const Duration(seconds: 5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          action: (ref.read(activeSalonProvider) != null ||
                  ref.read(activePartnerOwnerProvider) != null)
              ? SnackBarAction(
                  label: 'View',
                  textColor: const Color(0xFF6FFBBE),
                  onPressed: () => _handleNotificationTap(payload),
                )
              : null,
          content: Row(
            children: <Widget>[
              const Icon(
                Icons.notifications_active_rounded,
                color: Colors.white,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      payload.title,
                      style: AppTypography.labelMd.copyWith(color: Colors.white),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      payload.body,
                      style: AppTypography.bodySm.copyWith(
                        color: Colors.white.withValues(alpha: 0.92),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
  }

  @override
  void dispose() {
    _fcmSub?.cancel();
    _tapSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: 'QKaro - Salon Token Management',
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: _scaffoldMessengerKey,
      theme: AppTheme.lightTheme,
      routerConfig: router,
    );
  }
}
