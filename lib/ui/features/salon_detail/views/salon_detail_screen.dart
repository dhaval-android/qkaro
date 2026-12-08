import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/di/providers.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../domain/models/salon.dart';
import '../../../core/widgets/app_dialogs.dart';
import '../../../core/widgets/qkaro_app_bar.dart';
import '../../../core/widgets/responsive_frame.dart';
import '../../../core/widgets/salon_image.dart';
import '../../../core/widgets/status_badge.dart';
import '../view_models/salon_detail_view_model.dart';

/// Home hub screen displaying the saved salon overview and 4 quick action cards.
class SalonDetailScreen extends ConsumerWidget {
  /// Creates the [SalonDetailScreen] for [salonCode].
  const SalonDetailScreen({super.key, required this.salonCode});

  /// Sequence code from the route path (e.g., `QK-00002`).
  final String salonCode;

  /// Builds the formatted text containing core salon details and Salon ID.
  static String buildShareText(Salon salon) {
    final salonId = salon.displayId.isNotEmpty
        ? salon.displayId
        : salon.sequenceNo;
    final buffer = StringBuffer()
      ..writeln('${salon.name} - QKaro Walk-In Token Booking');
    if (salonId.isNotEmpty) {
      buffer.writeln('Salon ID: $salonId');
    }
    if (salon.sequenceNo.isNotEmpty && salon.sequenceNo != salonId) {
      buffer.writeln('Reference No: ${salon.sequenceNo}');
    }
    if (salon.tagline.isNotEmpty) {
      buffer.writeln(salon.tagline);
    }
    if (salon.shortAddress.isNotEmpty) {
      buffer.writeln('Address: ${salon.shortAddress}');
    }
    if (salon.emergencyPhone.isNotEmpty) {
      buffer.writeln('Contact: ${salon.emergencyPhone}');
    }
    buffer.writeln('Status: ${salon.openStatusAt().label}');
    if (salon.todayHours.isNotEmpty) {
      buffer.writeln('Hours: ${salon.todayHours}');
    }
    if (salonId.isNotEmpty) {
      buffer.write(
        'Open QKaro and search Salon ID "$salonId" to book your live token!',
      );
    }

    return buffer.toString().trim();
  }

  /// Copies [shareText] to the clipboard and shows feedback when native
  /// sharing is unavailable.
  Future<void> _copyShareFallback(
    BuildContext context,
    String salonName,
    String shareText,
  ) async {
    await Clipboard.setData(ClipboardData(text: shareText));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Copied $salonName details to clipboard'),
      ),
    );
  }

  /// Shares core salon details (including Salon ID, address, contact, and status)
  /// via the native share sheet with clipboard fallback.
  Future<void> _shareSalon(BuildContext anchorContext, Salon salon) async {
    final shareText = buildShareText(salon);
    Rect? sharePositionOrigin;
    final renderObject = anchorContext.findRenderObject();
    if (renderObject is RenderBox &&
        renderObject.hasSize &&
        renderObject.size.width > 0 &&
        renderObject.size.height > 0) {
      final offset = renderObject.localToGlobal(Offset.zero);
      sharePositionOrigin = offset & renderObject.size;
    }

    try {
      final result = await SharePlus.instance.share(
        ShareParams(
          text: shareText,
          subject: '${salon.name} • QKaro Salon Details',
          sharePositionOrigin: sharePositionOrigin,
        ),
      );
      if (result.status == ShareResultStatus.unavailable &&
          anchorContext.mounted) {
        await _copyShareFallback(anchorContext, salon.name, shareText);
      }
    } catch (_) {
      if (!anchorContext.mounted) return;
      await _copyShareFallback(anchorContext, salon.name, shareText);
    }
  }

  /// Navigates to the Live Token Status screen for the active salon.
  void _openLiveStatus(BuildContext context, WidgetRef ref, Salon salon) {
    final activeBooking = ref.read(activeTokenBookingProvider);
    final matchesSalon = activeBooking != null &&
        (activeBooking.profileId <= 0 ||
            salon.profileId <= 0 ||
            activeBooking.profileId == salon.profileId);
    final tokenId = matchesSalon
        ? activeBooking.tokenRouteId
        : salon.preferredRouteCode;

    context.pushNamed(
      AppRoutes.liveTokenStatusName,
      pathParameters: <String, String>{'tokenId': tokenId},
    );
  }

  /// Opens a Salon Settings sheet allowing the user to reset and scan a new salon.
  Future<void> _openSalonSettingsSheet(
    BuildContext context,
    WidgetRef ref,
    Salon salon,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surfaceLowest,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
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
                const SizedBox(height: 16),
                Text('Saved Salon Settings', style: AppTypography.headlineSm),
                const SizedBox(height: 6),
                Text(
                  '${salon.name} is saved locally so you land straight on Home.',
                  style: AppTypography.bodyMd,
                ),
                const SizedBox(height: 18),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.error,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: const StadiumBorder(),
                  ),
                  onPressed: () async {
                    Navigator.of(sheetContext).pop();
                    await resetSavedSalonSession(ref);
                    if (!context.mounted) return;
                    context.goNamed(AppRoutes.scanQrName);
                  },
                  icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
                  label: const Text('Reset & Scan Another Salon'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final salonAsync = ref.watch(salonByCodeProvider(salonCode));
    final activeSalon = ref.watch(activeSalonProvider);

    return ConfirmExitScope(
      message: 'Are you sure you want to exit QKaro Salon?',
      child: Scaffold(
        backgroundColor: AppColors.surface,
        body: ResponsiveFrame(
          child: salonAsync.when(
            loading: () => const Scaffold(
              backgroundColor: AppColors.surface,
              appBar: QKaroAppBar(title: 'Book Token', showBackButton: false),
              body: Center(child: CircularProgressIndicator()),
            ),
            error: (error, _) => Scaffold(
              backgroundColor: AppColors.surface,
              appBar: const QKaroAppBar(
                title: 'Book Token',
                showBackButton: false,
              ),
              body: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const Icon(
                        Icons.storefront_outlined,
                        size: 48,
                        color: AppColors.outline,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Unable to load salon details',
                        style: AppTypography.headlineSm,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        error.toString(),
                        textAlign: TextAlign.center,
                        style: AppTypography.bodyMd,
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: () async {
                          await resetSavedSalonSession(ref);
                          if (!context.mounted) return;
                          context.goNamed(AppRoutes.scanQrName);
                        },
                        child: const Text('Scan Another Code'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            data: (fetchedSalon) {
              final salon = (activeSalon != null &&
                      (activeSalon.profileId == fetchedSalon.profileId ||
                          (activeSalon.salonUserId.isNotEmpty &&
                              activeSalon.salonUserId ==
                                  fetchedSalon.salonUserId)))
                  ? activeSalon
                  : fetchedSalon;

              return Scaffold(
                backgroundColor: AppColors.surface,
                appBar: QKaroAppBar(
                  title: 'Book Token',
                  showBackButton: false,
                  actions: <Widget>[
                    Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: FilledButton.icon(
                        onPressed: () =>
                            _openSalonSettingsSheet(context, ref, salon),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          minimumSize: const Size(0, 36),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          shape: const StadiumBorder(),
                        ),
                        icon: const Icon(Icons.swap_horiz_rounded, size: 17),
                        label: Text(
                          'Change Salon',
                          style: AppTypography.labelSm.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                body: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      _SalonHeroCard(
                        salon: salon,
                        onShareTap: (anchorContext) =>
                            _shareSalon(anchorContext, salon),
                      ),
                      const SizedBox(height: 20),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Text(
                          'Quick Actions',
                          style: AppTypography.labelLg.copyWith(
                            color: AppColors.onSurface,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      GridView.count(
                        crossAxisCount: 2,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                        childAspectRatio: 1.08,
                        children: <Widget>[
                          _QuickActionCard.primary(
                            icon: Icons.confirmation_number_outlined,
                            title: 'Book Token',
                            subtitle: 'Direct walk-in entry',
                            badgeText: 'FAST',
                            onTap: () => context.pushNamed(
                              AppRoutes.customerDetailsName,
                              pathParameters: <String, String>{
                                'salonCode': salon.preferredRouteCode,
                              },
                            ),
                          ),
                          _QuickActionCard(
                            icon: Icons.timelapse_rounded,
                            iconBackground: AppColors.secondaryContainer,
                            iconColor: AppColors.onSecondaryFixed,
                            trailingDotColor: AppColors.secondary,
                            title: 'Live Status',
                            subtitle: 'Track ongoing slots',
                            onTap: () => _openLiveStatus(context, ref, salon),
                          ),
                          _QuickActionCard(
                            icon: Icons.content_cut_rounded,
                            iconBackground: AppColors.surfaceContainer,
                            iconColor: AppColors.primary,
                            title: 'Our Services',
                            subtitle: 'View prices & durations',
                            onTap: () => context.pushNamed(
                              AppRoutes.selectServicesName,
                              pathParameters: <String, String>{
                                'salonCode': salon.preferredRouteCode,
                              },
                            ),
                          ),
                          _QuickActionCard(
                            icon: Icons.storefront_outlined,
                            iconBackground: AppColors.surfaceContainer,
                            iconColor: AppColors.onSurface,
                            title: 'About Salon',
                            subtitle: 'Hours, address & contact',
                            onTap: () => context.pushNamed(
                              AppRoutes.aboutSalonName,
                              pathParameters: <String, String>{
                                'salonCode': salon.preferredRouteCode,
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Top salon hero card featuring the salon photo, performance pill, address, and hours.
class _SalonHeroCard extends StatelessWidget {
  const _SalonHeroCard({
    required this.salon,
    required this.onShareTap,
  });

  final Salon salon;
  final ValueChanged<BuildContext> onShareTap;

  @override
  Widget build(BuildContext context) {
    final badgeText = salon.performanceLabel.isNotEmpty
        ? salon.performanceLabel
        : (salon.salonUserId.isNotEmpty ? salon.salonUserId : 'Active');

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceLowest,
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppTheme.cardShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Stack(
            children: <Widget>[
              SalonImage(
                imageUrl: salon.imageUrl,
                height: 192,
                width: double.infinity,
              ),
              Positioned(
                top: 12,
                left: 12,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceLowest.withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(9999),
                    boxShadow: const <BoxShadow>[
                      BoxShadow(
                        color: Color(0x14000000),
                        blurRadius: 6,
                      ),
                    ],
                  ),
                  child: Text(
                    badgeText,
                    style: AppTypography.bodySm.copyWith(
                      color: AppColors.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 12,
                right: 12,
                child: Builder(
                  builder: (buttonContext) => Tooltip(
                    message: 'Share salon details',
                    child: Material(
                      color: AppColors.surfaceLowest.withValues(alpha: 0.92),
                      shape: const CircleBorder(),
                      elevation: 1,
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => onShareTap(buttonContext),
                        child: const SizedBox(
                          width: 38,
                          height: 38,
                          child: Icon(
                            Icons.share_outlined,
                            size: 19,
                            color: AppColors.onSurface,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      child: Text(salon.name, style: AppTypography.headlineMd),
                    ),
                    const SizedBox(width: 8),
                    SalonOpenStatusBadge(status: salon.openStatusAt()),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: <Widget>[
                    const Icon(
                      Icons.location_on_outlined,
                      size: 18,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        salon.shortAddress,
                        style: AppTypography.bodyMd,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceLow,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: <Widget>[
                      const Icon(
                        Icons.schedule_rounded,
                        size: 18,
                        color: AppColors.secondary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          salon.hoursSummary,
                          style: AppTypography.bodySm.copyWith(
                            color: AppColors.onSurface,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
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

/// Interactive tile card inside the 2x2 Quick Actions grid.
class _QuickActionCard extends StatelessWidget {
  const _QuickActionCard({
    required this.icon,
    required this.iconBackground,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.isPrimary = false,
    this.badgeText,
    this.trailingDotColor,
  });

  /// Constructs the featured electric-blue `Book Token` quick action card.
  const _QuickActionCard.primary({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    String? badgeText,
  }) : this(
          icon: icon,
          iconBackground: const Color(0x33FFFFFF),
          iconColor: Colors.white,
          title: title,
          subtitle: subtitle,
          onTap: onTap,
          isPrimary: true,
          badgeText: badgeText,
        );

  final IconData icon;
  final Color iconBackground;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool isPrimary;
  final String? badgeText;
  final Color? trailingDotColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: isPrimary ? AppColors.primaryContainer : AppColors.surfaceLowest,
        borderRadius: BorderRadius.circular(18),
        boxShadow: isPrimary ? AppTheme.primaryButtonGlow : AppTheme.cardShadow,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: iconBackground,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(icon, size: 22, color: iconColor),
                    ),
                    if (badgeText != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceLowest,
                          borderRadius: BorderRadius.circular(9999),
                        ),
                        child: Text(
                          badgeText!,
                          style: AppTypography.labelSm.copyWith(
                            fontSize: 10,
                            color: AppColors.primary,
                          ),
                        ),
                      )
                    else if (trailingDotColor != null)
                      Container(
                        width: 10,
                        height: 10,
                        margin: const EdgeInsets.only(top: 4),
                        decoration: BoxDecoration(
                          color: trailingDotColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      style: AppTypography.headlineSm.copyWith(
                        color: isPrimary ? Colors.white : AppColors.onSurface,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: AppTypography.bodySm.copyWith(
                        color: isPrimary
                            ? Colors.white.withValues(alpha: 0.85)
                            : AppColors.onSurfaceVariant,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
