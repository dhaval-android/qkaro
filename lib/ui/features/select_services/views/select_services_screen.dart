import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/providers.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../domain/models/salon.dart';
import '../../../../domain/models/salon_service.dart';
import '../../../core/widgets/primary_cta_button.dart';
import '../../../core/widgets/qkaro_app_bar.dart';
import '../../../core/widgets/responsive_frame.dart';
import '../../../core/widgets/salon_image.dart';
import '../../../core/widgets/status_badge.dart';
import '../../salon_detail/view_models/salon_detail_view_model.dart';
import '../view_models/select_services_view_model.dart';

/// Screen displaying the salon's services loaded from `/api/qkaro/salon/service`.
class SelectServicesScreen extends ConsumerStatefulWidget {
  /// Creates the [SelectServicesScreen] for [salonCode].
  const SelectServicesScreen({super.key, required this.salonCode});

  /// Sequence code of the salon whose services are displayed.
  final String salonCode;

  @override
  ConsumerState<SelectServicesScreen> createState() =>
      _SelectServicesScreenState();
}

class _SelectServicesScreenState extends ConsumerState<SelectServicesScreen> {
  String? _requestedForKey;

  /// Ensures services are fetched once the [Salon] object resolves.
  void _ensureServicesLoaded(Salon salon) {
    final key = '${salon.profileId}:${salon.sequenceNo}';
    if (_requestedForKey == key) return;
    _requestedForKey = key;
    Future<void>.microtask(
      () => ref.read(selectServicesViewModelProvider.notifier).loadServices(salon),
    );
  }

  /// Maps backend FontAwesome (`fa-*`) or semantic icon strings to Material icons.
  IconData _serviceIcon(String iconKey) {
    final clean = iconKey.toLowerCase().trim();
    if (clean.contains('scissors') || clean.contains('cut')) {
      return Icons.content_cut_rounded;
    }
    if (clean.contains('spa') || clean.contains('leaf')) {
      return Icons.spa_outlined;
    }
    if (clean.contains('user-md') || clean.contains('stethoscope')) {
      return Icons.medical_services_outlined;
    }
    if (clean.contains('heartbeat') || clean.contains('heart')) {
      return Icons.favorite_border_rounded;
    }
    if (clean.contains('medkit') || clean.contains('briefcase')) {
      return Icons.health_and_safety_outlined;
    }
    if (clean.contains('face') || clean.contains('smile')) {
      return Icons.face_retouching_natural_rounded;
    }
    return Icons.auto_awesome_outlined;
  }

  @override
  Widget build(BuildContext context) {
    final salonAsync = ref.watch(salonByCodeProvider(widget.salonCode));
    final servicesState = ref.watch(selectServicesViewModelProvider);

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: ResponsiveFrame(
        child: Scaffold(
          backgroundColor: AppColors.surface,
          appBar: const QKaroAppBar(title: 'Our Services'),
          body: salonAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => Center(
              child: Text(error.toString(), style: AppTypography.bodyMd),
            ),
            data: (salon) {
              _ensureServicesLoaded(salon);
              return Column(
                children: <Widget>[
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          _SalonSummaryBar(salon: salon),
                          const SizedBox(height: 16),
                          _SelectServicesBanner(imageUrl: salon.imageUrl),
                          if (servicesState.hasCategories) ...<Widget>[
                            const SizedBox(height: 16),
                            SizedBox(
                              height: 40,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                itemCount: ServiceCategory.values.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(width: 8),
                                itemBuilder: (context, index) {
                                  final category =
                                      ServiceCategory.values[index];
                                  final isSelected =
                                      servicesState.activeCategory == category;
                                  return _CategoryChip(
                                    label: category.label,
                                    isSelected: isSelected,
                                    onTap: () => ref
                                        .read(selectServicesViewModelProvider
                                            .notifier)
                                        .selectCategory(category),
                                  );
                                },
                              ),
                            ),
                          ],
                          const SizedBox(height: 16),
                          if (servicesState.isLoading &&
                              servicesState.services.isEmpty)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 48),
                              child: Center(child: CircularProgressIndicator()),
                            )
                          else if (servicesState.errorMessage != null &&
                              servicesState.services.isEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 32),
                              child: Column(
                                children: <Widget>[
                                  Text(
                                    servicesState.errorMessage!,
                                    style: AppTypography.bodyMd
                                        .copyWith(color: AppColors.error),
                                  ),
                                  const SizedBox(height: 12),
                                  OutlinedButton(
                                    onPressed: () {
                                      _requestedForKey = null;
                                      _ensureServicesLoaded(salon);
                                    },
                                    child: const Text('Retry'),
                                  ),
                                ],
                              ),
                            )
                          else if (servicesState.filteredServices.isEmpty)
                            Container(
                              padding: const EdgeInsets.all(24),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceLowest,
                                borderRadius: BorderRadius.circular(18),
                                boxShadow: AppTheme.cardShadow,
                              ),
                              child: Text(
                                'No services listed yet. You can proceed directly to book your walk-in token.',
                                textAlign: TextAlign.center,
                                style: AppTypography.bodyMd,
                              ),
                            )
                          else
                            ...servicesState.filteredServices.map(
                              (service) => Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: _ServiceCard(
                                  service: service,
                                  icon: _serviceIcon(service.iconKey),
                                  isSelected: servicesState.selectedIds
                                      .contains(service.id),
                                  onTap: () => ref
                                      .read(selectServicesViewModelProvider
                                          .notifier)
                                      .toggleService(service.id),
                                ),
                              ),
                            ),
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceLow,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Row(
                              children: <Widget>[
                                const Icon(
                                  Icons.bolt_rounded,
                                  color: AppColors.primary,
                                  size: 20,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'Walk-in token generated immediately upon booking confirmation.',
                                    style: AppTypography.bodySm,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  _StickyBottomBar(
                    selectedCount: servicesState.selectedServices.length,
                    onNextTap: () {
                      ref.read(activeSalonProvider.notifier).setSalon(salon);
                      context.pushNamed(
                        AppRoutes.customerDetailsName,
                        pathParameters: <String, String>{
                          'salonCode': salon.preferredRouteCode,
                        },
                      );
                    },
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

/// Top compact salon header card showing salon identity and walk-in status.
class _SalonSummaryBar extends StatelessWidget {
  const _SalonSummaryBar({required this.salon});

  final Salon salon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surfaceLowest,
        borderRadius: BorderRadius.circular(18),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Row(
        children: <Widget>[
          SalonImage(
            imageUrl: salon.imageUrl,
            width: 48,
            height: 48,
            borderRadius: 12,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        salon.name,
                        style: AppTypography.headlineSm,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.verified_rounded,
                      size: 16,
                      color: AppColors.primary,
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Row(
                  children: <Widget>[
                    const PulsingDot(color: AppColors.secondary, size: 7),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'Hours: ${salon.todayHours}',
                        style: AppTypography.bodySm.copyWith(
                          color: AppColors.secondary,
                          fontWeight: FontWeight.w600,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          const StatusBadge(
            label: 'Walk-in',
            backgroundColor: AppColors.primaryFixed,
            textColor: AppColors.primary,
          ),
        ],
      ),
    );
  }
}

/// Dark gradient hero accent banner introducing the salon's services.
class _SelectServicesBanner extends StatelessWidget {
  const _SelectServicesBanner({required this.imageUrl});

  final String imageUrl;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 124),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        boxShadow: AppTheme.cardShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: <Widget>[
          Positioned.fill(
            child: SalonImage(imageUrl: imageUrl, fit: BoxFit.cover),
          ),
          Container(
            width: double.infinity,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: <Color>[
                  Color(0xDD191B24),
                  Color(0x99353949),
                  Color(0x66727687),
                ],
              ),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Text(
                  'INSTANT TOKEN',
                  style: AppTypography.labelSm.copyWith(
                    color: AppColors.primaryFixed,
                    letterSpacing: 1.1,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Our Services',
                  style: AppTypography.headlineMd.copyWith(color: Colors.white),
                ),
                const SizedBox(height: 2),
                Text(
                  'Explore available treatments before booking your walk-in token',
                  style: AppTypography.bodySm.copyWith(
                    color: AppColors.surfaceHigh,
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

/// Category filter pill chip (`All Services`, `Hair & Spa`, etc.).
class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isSelected ? AppColors.primary : AppColors.surfaceContainer,
      borderRadius: BorderRadius.circular(9999),
      child: InkWell(
        borderRadius: BorderRadius.circular(9999),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          child: Center(
            child: Text(
              label,
              style: AppTypography.labelMd.copyWith(
                color: isSelected ? Colors.white : AppColors.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Service item card with optional highlight indicator and optional pricing/duration.
class _ServiceCard extends StatelessWidget {
  const _ServiceCard({
    required this.service,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  final SalonService service;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      decoration: BoxDecoration(
        color: isSelected ? const Color(0xFFF8FAFF) : AppColors.surfaceLowest,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isSelected ? AppColors.primary : Colors.transparent,
          width: isSelected ? 1.8 : 1.0,
        ),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: <Widget>[
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppColors.primaryFixed
                        : AppColors.surfaceContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    icon,
                    size: 22,
                    color: isSelected
                        ? AppColors.primary
                        : AppColors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Flexible(
                            child: Text(
                              service.name,
                              style: AppTypography.headlineSm,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (service.isPopular) ...<Widget>[
                            const SizedBox(width: 8),
                            const StatusBadge(
                              label: 'Popular',
                              backgroundColor: AppColors.secondaryContainer,
                              textColor: AppColors.onSecondaryFixed,
                            ),
                          ],
                        ],
                      ),
                      if (service.description.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 4),
                        Text(
                          service.description,
                          style: AppTypography.bodySm,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                      if (service.durationMinutes != null ||
                          service.priceInr != null) ...<Widget>[
                        const SizedBox(height: 6),
                        Row(
                          children: <Widget>[
                            if (service.durationMinutes != null) ...<Widget>[
                              const Icon(
                                Icons.schedule_rounded,
                                size: 14,
                                color: AppColors.onSurfaceVariant,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                Formatters.durationMinutes(
                                  service.durationMinutes!,
                                ),
                                style: AppTypography.bodySm,
                              ),
                              const SizedBox(width: 10),
                            ],
                            if (service.priceInr != null)
                              Text(
                                Formatters.inr(service.priceInr!),
                                style: AppTypography.labelMd.copyWith(
                                  color: AppColors.primary,
                                  fontSize: 13,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color:
                        isSelected ? AppColors.primary : AppColors.surfaceHigh,
                    shape: BoxShape.circle,
                  ),
                  child: isSelected
                      ? const Icon(
                          Icons.check_rounded,
                          size: 16,
                          color: Colors.white,
                        )
                      : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Sticky bottom bar with `"Book Token: Customer Details"` CTA.
class _StickyBottomBar extends StatelessWidget {
  const _StickyBottomBar({
    required this.selectedCount,
    required this.onNextTap,
  });

  final int selectedCount;
  final VoidCallback onNextTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.96),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x0F000000),
            blurRadius: 20,
            offset: Offset(0, -6),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (selectedCount > 0) ...<Widget>[
              Text(
                '$selectedCount ${selectedCount == 1 ? 'Service' : 'Services'} Selected',
                style: AppTypography.bodySm.copyWith(
                  fontWeight: FontWeight.w600,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 8),
            ],
            PrimaryCtaButton(
              label: 'Book Token: Customer Details',
              trailingIcon: Icons.arrow_forward_rounded,
              onPressed: onNextTap,
            ),
          ],
        ),
      ),
    );
  }
}
