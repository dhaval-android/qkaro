import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/providers.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../domain/models/salon.dart';
import '../../../core/widgets/primary_cta_button.dart';
import '../../../core/widgets/qkaro_app_bar.dart';
import '../../../core/widgets/responsive_frame.dart';
import '../../../core/widgets/salon_image.dart';
import '../../../core/widgets/status_badge.dart';
import '../view_models/salon_detail_view_model.dart';

/// Comprehensive About Salon screen presenting full details from `about_data`,
/// operating hours, address, emergency contact, fee summary, and Reset Salon option.
class AboutSalonScreen extends ConsumerWidget {
  /// Creates the [AboutSalonScreen] for [salonCode].
  const AboutSalonScreen({super.key, required this.salonCode});

  /// Salon lookup code from route path.
  final String salonCode;

  /// Copies [value] (address or phone) to the clipboard with confirmation toast.
  Future<void> _copyToClipboard(
    BuildContext context, {
    required String value,
    required String label,
  }) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$label copied to clipboard')),
    );
  }

  /// Clears saved salon storage and returns the user to the QR Scanner screen.
  Future<void> _handleResetSalon(BuildContext context, WidgetRef ref) async {
    await resetSavedSalonSession(ref);
    if (!context.mounted) return;
    context.goNamed(AppRoutes.scanQrName);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final salonAsync = ref.watch(salonByCodeProvider(salonCode));
    final activeSalon = ref.watch(activeSalonProvider);

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: ResponsiveFrame(
        child: Scaffold(
          backgroundColor: AppColors.surface,
          appBar: const QKaroAppBar(title: 'About Salon'),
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
              return Column(
              children: <Widget>[
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        _AboutHeroHeader(salon: salon),
                        const SizedBox(height: 16),
                        _SectionCard(
                          title: 'About ${salon.name}',
                          icon: Icons.info_outline_rounded,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              if (salon.tagline.isNotEmpty) ...<Widget>[
                                Text(
                                  salon.tagline,
                                  style: AppTypography.bodyMd.copyWith(height: 1.5),
                                ),
                                const SizedBox(height: 14),
                              ],
                              Row(
                                children: <Widget>[
                                  if (salon.experienceYearsText.isNotEmpty) ...<Widget>[
                                    Expanded(
                                      child: _MetricTile(
                                        label: 'Experience',
                                        value:
                                            '${salon.experienceYearsText}+ Years',
                                        icon: Icons.workspace_premium_outlined,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                  ],
                                  Expanded(
                                    child: _MetricTile(
                                      label: 'Advance Token',
                                      value: Formatters.inr(
                                        salon.totalAmount,
                                        showDecimals: true,
                                      ),
                                      icon: Icons.confirmation_number_outlined,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        _SectionCard(
                          title: 'Address & Contact',
                          icon: Icons.location_on_outlined,
                          child: Column(
                            children: <Widget>[
                              _ContactRow(
                                icon: Icons.place_outlined,
                                label: 'SALON ADDRESS',
                                value: salon.address,
                                actionLabel: 'Copy',
                                onActionTap: () => _copyToClipboard(
                                  context,
                                  value: salon.address,
                                  label: 'Salon address',
                                ),
                              ),
                              if (salon.city.isNotEmpty) ...<Widget>[
                                const Divider(
                                  height: 22,
                                  color: AppColors.surfaceHighest,
                                ),
                                _ContactRow(
                                  icon: Icons.location_city_outlined,
                                  label: 'CITY',
                                  value: salon.city,
                                  actionLabel: 'Copy',
                                  onActionTap: () => _copyToClipboard(
                                    context,
                                    value: salon.city,
                                    label: 'City',
                                  ),
                                ),
                              ],
                              const Divider(
                                height: 22,
                                color: AppColors.surfaceHighest,
                              ),
                              _ContactRow(
                                icon: Icons.phone_outlined,
                                label: 'EMERGENCY & FRONT DESK',
                                value: salon.emergencyPhone,
                                actionLabel: 'Copy',
                                onActionTap: () => _copyToClipboard(
                                  context,
                                  value: salon.emergencyPhone,
                                  label: 'Phone number',
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        _SectionCard(
                          title: 'Opening Hours',
                          icon: Icons.schedule_rounded,
                          child: Column(
                            children: salon.scheduleRows
                                .map((day) => _ScheduleRow(schedule: day))
                                .toList(),
                          ),
                        ),
                        const SizedBox(height: 16),
                        OutlinedButton.icon(
                          onPressed: () => _handleResetSalon(context, ref),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.error,
                            side: const BorderSide(color: AppColors.errorContainer),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: const StadiumBorder(),
                          ),
                          icon: const Icon(
                            Icons.qr_code_scanner_rounded,
                            size: 18,
                          ),
                          label: const Text('Switch / Reset Saved Salon'),
                        ),
                      ],
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  decoration: BoxDecoration(
                    color: AppColors.surface.withValues(alpha: 0.96),
                    boxShadow: AppTheme.floatingShadow,
                  ),
                  child: SafeArea(
                    top: false,
                    child: PrimaryCtaButton(
                      label: 'Book Token Now',
                      trailingIcon: Icons.arrow_forward_rounded,
                      onPressed: () => context.pushNamed(
                        AppRoutes.customerDetailsName,
                        pathParameters: <String, String>{
                          'salonCode': salon.preferredRouteCode,
                        },
                      ),
                    ),
                  ),
                ),
              ],
            );
            },
          ),
        ),
      ),
    );
  }
}

/// Top overview card for About Salon showing banner image, tag, and performance chip.
class _AboutHeroHeader extends StatelessWidget {
  const _AboutHeroHeader({required this.salon});

  final Salon salon;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceLowest,
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppTheme.cardShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Stack(
            children: <Widget>[
              SalonImage(
                imageUrl: salon.imageUrl,
                height: 168,
                width: double.infinity,
              ),
              Positioned(
                bottom: 12,
                left: 12,
                child: SalonOpenStatusBadge(status: salon.openStatusAt()),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(salon.name, style: AppTypography.headlineMd),
                    ),
                    const Icon(
                      Icons.verified_rounded,
                      color: AppColors.primaryContainer,
                      size: 20,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  salon.tagline,
                  style: AppTypography.bodyMd.copyWith(
                    color: AppColors.outline,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    if (salon.performanceLabel.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primarySoftTint,
                          borderRadius: BorderRadius.circular(9999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            const Icon(
                              Icons.star_rounded,
                              size: 16,
                              color: AppColors.warningAmber,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              salon.performanceLabel,
                              style: AppTypography.labelSm.copyWith(
                                color: AppColors.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (salon.salonUserId.isNotEmpty)
                      StatusBadge(
                        label: 'ID: ${salon.salonUserId}',
                        backgroundColor: AppColors.surfaceContainer,
                        textColor: AppColors.onSurfaceVariant,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Reusable white section card with title, leading icon, and body [child].
class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.icon,
    required this.child,
  });

  final String title;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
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
              Icon(icon, size: 20, color: AppColors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: AppTypography.headlineSm,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

/// Compact metric summary pill inside About Salon (`Experience`, `Advance Token`).
class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surfaceLow,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 20, color: AppColors.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(label, style: AppTypography.bodySm),
                Text(
                  value,
                  style: AppTypography.labelMd,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Address or contact row with an action pill button (`Copy`).
class _ContactRow extends StatelessWidget {
  const _ContactRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.actionLabel,
    required this.onActionTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final String actionLabel;
  final VoidCallback onActionTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: AppColors.surfaceLow,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 18, color: AppColors.primary),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                label,
                style: AppTypography.labelSm.copyWith(color: AppColors.outline),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: AppTypography.bodyMd.copyWith(
                  color: AppColors.onSurface,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        TextButton(
          onPressed: onActionTap,
          style: TextButton.styleFrom(
            backgroundColor: AppColors.primarySoftTint,
            foregroundColor: AppColors.primary,
            shape: const StadiumBorder(),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            minimumSize: Size.zero,
          ),
          child: Text(
            actionLabel,
            style: AppTypography.labelSm.copyWith(color: AppColors.primary),
          ),
        ),
      ],
    );
  }
}

/// Operating hours row highlighting the active day range.
class _ScheduleRow extends StatelessWidget {
  const _ScheduleRow({required this.schedule});

  final SalonDaySchedule schedule;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: schedule.isToday ? AppColors.primarySoftTint : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Expanded(
            child: Row(
              children: <Widget>[
                Flexible(
                  child: Text(
                    schedule.dayName,
                    style: AppTypography.bodyMd.copyWith(
                      fontWeight:
                          schedule.isToday ? FontWeight.w700 : FontWeight.w500,
                      color: schedule.isToday
                          ? AppColors.primary
                          : AppColors.onSurface,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (schedule.isToday) ...<Widget>[
                  const SizedBox(width: 8),
                  const StatusBadge(
                    label: 'Today',
                    backgroundColor: AppColors.primaryContainer,
                    textColor: Colors.white,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            schedule.hoursRange,
            style: AppTypography.bodySm.copyWith(
              color: schedule.isToday
                  ? AppColors.primary
                  : AppColors.onSurfaceVariant,
              fontWeight: schedule.isToday ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
