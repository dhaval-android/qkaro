import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/di/providers.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../domain/models/live_queue_status.dart';
import '../../../../domain/models/partner_owner.dart';
import '../../../core/widgets/app_dialogs.dart';
import '../../../core/widgets/qkaro_brand_logo.dart';
import '../../../core/widgets/responsive_frame.dart';
import '../../../core/widgets/salon_image.dart';
import '../../../core/widgets/status_badge.dart';
import '../view_models/partner_dashboard_view_model.dart';
import '../view_models/partner_tokens_view_model.dart';
import 'partner_manage_services_screen.dart';
import 'partner_tokens_screen.dart';

/// Authenticated 4-tab Partner Portal shell giving salon owners bottom-tab
/// navigation across Home/Dashboard, Services, Tokens, and Settings.
class PartnerDashboardScreen extends ConsumerStatefulWidget {
  /// Creates the [PartnerDashboardScreen].
  const PartnerDashboardScreen({super.key});

  @override
  ConsumerState<PartnerDashboardScreen> createState() =>
      _PartnerDashboardScreenState();
}

class _PartnerDashboardScreenState
    extends ConsumerState<PartnerDashboardScreen> {
  int _selectedTabIndex = 0;

  @override
  void initState() {
    super.initState();
    Future<void>.microtask(() {
      ref.read(partnerTokensViewModelProvider.notifier).loadTokens();
    });
  }

  /// Signs out the salon owner and returns to the Welcome screen.
  Future<void> _handleLogout() async {
    await logoutPartnerSession(ref);
    if (!mounted) return;
    context.goNamed(AppRoutes.welcomeName);
  }

  /// Refreshes dashboard stats and live tokens queue.
  Future<void> _refreshHome() async {
    ref.invalidate(partnerDashboardStatsProvider);
    await ref
        .read(partnerTokensViewModelProvider.notifier)
        .loadTokens(forceRefresh: true);
  }

  String get _currentTitle => switch (_selectedTabIndex) {
        0 => 'Partner Dashboard',
        1 => 'Manage Services',
        2 => 'Manage Tokens',
        _ => 'Salon Settings',
      };

  @override
  Widget build(BuildContext context) {
    final owner = ref.watch(activePartnerOwnerProvider);
    final tokensState = ref.watch(partnerTokensViewModelProvider);
    final activeQueueCount =
        tokensState.countFor(PartnerTokenFilter.waiting) +
        tokensState.countFor(PartnerTokenFilter.running);

    if (owner == null) {
      return ResponsiveFrame(
        child: Scaffold(
          backgroundColor: AppColors.surface,
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text('Partner Session Expired', style: AppTypography.headlineSm),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () => context.goNamed(AppRoutes.partnerLoginName),
                    child: const Text('Login to Partner Portal'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return ConfirmExitScope(
      message: 'Are you sure you want to exit QKaro Partner Portal?',
      child: ResponsiveFrame(
        child: Scaffold(
        backgroundColor: AppColors.surface,
        appBar: AppBar(
            backgroundColor: AppColors.surface,
            title: Row(
              children: <Widget>[
                const QKaroBrandIcon(size: 28),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _currentTitle,
                    style: AppTypography.headlineSm,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            actions: <Widget>[
              if (_selectedTabIndex == 0 || _selectedTabIndex == 2)
                IconButton(
                  tooltip: 'Refresh',
                  onPressed: _refreshHome,
                  icon: const Icon(
                    Icons.refresh_rounded,
                    color: AppColors.onSurface,
                  ),
                ),
              IconButton(
                tooltip: 'Logout Partner',
                onPressed: _handleLogout,
                icon: const Icon(Icons.logout_rounded, color: AppColors.error),
              ),
            ],
          ),
          body: IndexedStack(
            index: _selectedTabIndex,
            children: <Widget>[
              _PartnerHomeTab(
                owner: owner,
                onRefresh: _refreshHome,
                onOpenTokensTab: () => setState(() => _selectedTabIndex = 2),
              ),
              const PartnerManageServicesScreen(embeddedInTab: true),
              const PartnerTokensScreen(embeddedInTab: true),
              _PartnerSettingsTab(
                owner: owner,
                onLogout: _handleLogout,
              ),
            ],
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _selectedTabIndex,
            backgroundColor: AppColors.surfaceLowest,
            indicatorColor: AppColors.primarySoftTint,
            onDestinationSelected: (index) {
              setState(() => _selectedTabIndex = index);
              if (index == 0) {
                ref.invalidate(partnerDashboardStatsProvider);
              }
            },
            destinations: <NavigationDestination>[
              const NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home_rounded, color: AppColors.primary),
                label: 'Home',
              ),
              const NavigationDestination(
                icon: Icon(Icons.content_cut_outlined),
                selectedIcon: Icon(
                  Icons.content_cut_rounded,
                  color: AppColors.primary,
                ),
                label: 'Services',
              ),
              NavigationDestination(
                icon: Badge(
                  isLabelVisible: activeQueueCount > 0,
                  label: Text('$activeQueueCount'),
                  backgroundColor: AppColors.primary,
                  child: const Icon(Icons.confirmation_number_outlined),
                ),
                selectedIcon: Badge(
                  isLabelVisible: activeQueueCount > 0,
                  label: Text('$activeQueueCount'),
                  backgroundColor: AppColors.primary,
                  child: const Icon(
                    Icons.confirmation_number_rounded,
                    color: AppColors.primary,
                  ),
                ),
                label: 'Tokens',
              ),
              const NavigationDestination(
                icon: Icon(Icons.settings_outlined),
                selectedIcon: Icon(
                  Icons.settings_rounded,
                  color: AppColors.primary,
                ),
                label: 'Settings',
              ),
            ],
          ),
      ),
    ),
    );
  }
}

/// First tab (`Home`): salon banner/name, operational KPI counts, and latest notifications.
class _PartnerHomeTab extends ConsumerWidget {
  const _PartnerHomeTab({
    required this.owner,
    required this.onRefresh,
    required this.onOpenTokensTab,
  });

  final PartnerAccount owner;
  final Future<void> Function() onRefresh;
  final VoidCallback onOpenTokensTab;

  Future<void> _toggleOpenClose(
    BuildContext context,
    WidgetRef ref,
    bool nextIsOpen,
  ) async {
    final result = await ref
        .read(partnerOpenStatusViewModelProvider.notifier)
        .toggleOpenClose(nextIsOpen);
    if (!context.mounted) return;
    result.when(
      onSuccess: (message) {
        ScaffoldMessenger.of(context)
          ..removeCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(message)));
      },
      onFailure: (error) {
        showServerMessageDialog(context, message: error.message);
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statsAsync = ref.watch(partnerDashboardStatsProvider);
    final tokensState = ref.watch(partnerTokensViewModelProvider);
    final isTogglingOpenClose = ref.watch(partnerOpenStatusViewModelProvider);
    final openStatus = owner.openStatusAt();
    final isCurrentlyOpen = openStatus != SalonOpenStatus.alreadyClosed;

    final runningTokens = tokensState.tokens
        .where((t) => t.tokenStatus == QueueTokenStatus.running)
        .toList();
    final waitingTokens = tokensState.tokens
        .where((t) => t.tokenStatus == QueueTokenStatus.waiting)
        .toList();
    final recentNotifications = <_DashboardNotification>[
      if (owner.statusMessage.isNotEmpty)
        _DashboardNotification(
          icon: Icons.verified_user_outlined,
          accent: AppColors.primary,
          bgColor: AppColors.primarySoftTint,
          title: 'Account Update',
          subtitle: owner.statusMessage,
          timeLabel: 'Account',
        ),
      for (final token in runningTokens)
        _DashboardNotification(
          icon: Icons.chair_rounded,
          accent: AppColors.secondary,
          bgColor: AppColors.liveSubtle,
          title: 'Token #${token.queuNumber} • ${token.visitorName}',
          subtitle: token.note.isNotEmpty
              ? 'Currently Running • ${token.note}'
              : 'Currently Running',
          timeLabel: token.arrivalTime.isNotEmpty ? token.arrivalTime : 'Live',
        ),
      for (final token in waitingTokens.take(3))
        _DashboardNotification(
          icon: Icons.notifications_active_outlined,
          accent: AppColors.primary,
          bgColor: AppColors.primarySoftTint,
          title: 'New Token #${token.queuNumber} • ${token.visitorName}',
          subtitle: token.note.isNotEmpty
              ? 'Waiting in queue • ${token.note}'
              : 'Waiting in queue for turn',
          timeLabel:
              token.arrivalTime.isNotEmpty ? token.arrivalTime : 'Waiting',
        ),
    ];

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: <Widget>[
          // Salon Banner + Name Identity Card
          Container(
            decoration: BoxDecoration(
              color: AppColors.surfaceLowest,
              borderRadius: BorderRadius.circular(20),
              boxShadow: AppTheme.cardShadow,
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                SalonImage(
                  imageUrl: owner.bannerImageBase64,
                  height: 136,
                  width: double.infinity,
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              owner.salonName,
                              style: AppTypography.headlineMd,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          SalonOpenStatusBadge(status: openStatus),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${owner.ownerName} • ${owner.category.label} • ${owner.displayIdentifier}',
                        style: AppTypography.bodySm,
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: <Widget>[
                          const Icon(
                            Icons.location_on_outlined,
                            size: 16,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              owner.fullAddress,
                              style: AppTypography.bodySm,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: isCurrentlyOpen
                              ? AppColors.liveSubtle
                              : AppColors.errorContainer.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isCurrentlyOpen
                                ? AppColors.secondary.withValues(alpha: 0.25)
                                : AppColors.error.withValues(alpha: 0.25),
                          ),
                        ),
                        child: Row(
                          children: <Widget>[
                            Icon(
                              isCurrentlyOpen
                                  ? Icons.storefront_rounded
                                  : Icons.lock_clock_outlined,
                              size: 20,
                              color: isCurrentlyOpen
                                  ? AppColors.secondary
                                  : AppColors.error,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                isCurrentlyOpen ? 'Salon Open' : 'Salon Close',
                                style: AppTypography.labelLg.copyWith(
                                  color: isCurrentlyOpen
                                      ? AppColors.secondary
                                      : AppColors.error,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            if (isTogglingOpenClose)
                              const Padding(
                                padding: EdgeInsets.only(right: 8),
                                child: SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                              ),
                            Switch.adaptive(
                              key: const ValueKey<String>(
                                'partner_open_close_switch',
                              ),
                              value: isCurrentlyOpen,
                              activeThumbColor: Colors.white,
                              activeTrackColor: AppColors.secondary,
                              onChanged: isTogglingOpenClose
                                  ? null
                                  : (value) => _toggleOpenClose(
                                        context,
                                        ref,
                                        value,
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
          ),
          const SizedBox(height: 16),
          // Operational Counts Grid
          statsAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (error, _) => Text(
              error.toString(),
              style: AppTypography.bodySm.copyWith(color: AppColors.error),
            ),
            data: (stats) => GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.65,
              children: <Widget>[
                _StatCard(
                  label: 'Waiting Queue',
                  value: '${stats.activeTokensCount} Tokens',
                  icon: Icons.people_outline_rounded,
                  accent: AppColors.primary,
                ),
                _StatCard(
                  label: 'Serving Now',
                  value: '#${stats.currentServingToken}',
                  icon: Icons.chair_outlined,
                  accent: AppColors.secondary,
                ),
                _StatCard(
                  label: 'Served Today',
                  value: '${stats.servedTodayCount} Patrons',
                  icon: Icons.check_circle_outline_rounded,
                  accent: AppColors.primary,
                ),
                _StatCard(
                  label: 'Today Revenue',
                  value: Formatters.inr(stats.todayRevenueInr),
                  icon: Icons.account_balance_wallet_outlined,
                  accent: AppColors.secondary,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          // Latest Notifications Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Expanded(
                child: Text(
                  'Latest Notifications',
                  style: AppTypography.labelLg.copyWith(
                    color: AppColors.onSurface,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              TextButton(
                onPressed: onOpenTokensTab,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text('Open Tokens'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (tokensState.isLoading && recentNotifications.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (recentNotifications.isEmpty)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surfaceLowest,
                borderRadius: BorderRadius.circular(18),
                boxShadow: AppTheme.cardShadow,
              ),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.primarySoftTint,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.notifications_none_rounded,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'All caught up!',
                          style: AppTypography.labelMd,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'New walk-in bookings and live token alerts will appear here.',
                          style: AppTypography.bodySm,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            )
          else
            ...recentNotifications.map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Material(
                  color: AppColors.surfaceLowest,
                  borderRadius: BorderRadius.circular(16),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: onOpenTokensTab,
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: AppTheme.cardShadow,
                      ),
                      child: Row(
                        children: <Widget>[
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: item.bgColor,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(item.icon, color: item.accent, size: 20),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  item.title,
                                  style: AppTypography.labelMd.copyWith(
                                    fontSize: 14,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  item.subtitle,
                                  style: AppTypography.bodySm,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            item.timeLabel,
                            style: AppTypography.labelSm.copyWith(
                              color: item.accent,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Fourth tab (`Settings`): hosts all salon settings, QR generator, gallery,
/// billing & reconciliations, change password, and logout.
class _PartnerSettingsTab extends StatelessWidget {
  const _PartnerSettingsTab({
    required this.owner,
    required this.onLogout,
  });

  final PartnerAccount owner;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
      children: <Widget>[
        // Compact Salon Summary Banner
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.surfaceLowest,
            borderRadius: BorderRadius.circular(18),
            boxShadow: AppTheme.cardShadow,
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppColors.primarySoftTint,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.storefront_rounded,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      owner.salonName,
                      style: AppTypography.headlineSm.copyWith(fontSize: 16),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${owner.ownerName} • ${owner.displayIdentifier}',
                      style: AppTypography.bodySm,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            'Salon Management & Account',
            style: AppTypography.labelLg.copyWith(color: AppColors.onSurface),
          ),
        ),
        const SizedBox(height: 10),
        _PartnerServiceTile(
          icon: Icons.edit_note_rounded,
          iconBg: AppColors.surfaceLow,
          iconColor: AppColors.onSurface,
          title: 'Update Salon Details',
          subtitle: 'Edit name, mobile, hours, address, city & bank details',
          onTap: () => context.pushNamed(AppRoutes.partnerEditSalonName),
        ),
        const SizedBox(height: 10),
        _PartnerServiceTile(
          icon: Icons.qr_code_2_rounded,
          iconBg: AppColors.liveSubtle,
          iconColor: AppColors.secondary,
          title: 'Salon ID & QR Code (${owner.displayIdentifier})',
          subtitle: 'Generate, share or download your counter QR poster',
          onTap: () => context.pushNamed(AppRoutes.partnerQrName),
        ),
        const SizedBox(height: 10),
        _PartnerServiceTile(
          icon: Icons.collections_outlined,
          iconBg: AppColors.primarySoftTint,
          iconColor: AppColors.primary,
          title: 'Salon Gallery & Photos',
          subtitle: 'Upload salon interior & ambiance photos',
          onTap: () => context.pushNamed(AppRoutes.partnerGalleryName),
        ),
        const SizedBox(height: 10),
        _PartnerServiceTile(
          icon: Icons.receipt_long_rounded,
          iconBg: AppColors.liveSubtle,
          iconColor: AppColors.secondary,
          title: 'Billing & Reconciliations',
          subtitle: 'View billing totals & settlement records',
          onTap: () => context.pushNamed(AppRoutes.partnerBillingName),
        ),
        const SizedBox(height: 10),
        _PartnerServiceTile(
          icon: Icons.lock_reset_rounded,
          iconBg: AppColors.surfaceLow,
          iconColor: AppColors.secondary,
          title: 'Change Account Password',
          subtitle: 'Update your Partner Portal login password',
          onTap: () => context.pushNamed(AppRoutes.partnerChangePasswordName),
        ),
        const SizedBox(height: 20),
        OutlinedButton.icon(
          onPressed: onLogout,
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.error,
            side: const BorderSide(color: AppColors.errorContainer),
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: const StadiumBorder(),
          ),
          icon: const Icon(Icons.logout_rounded, size: 18),
          label: const Text('Sign Out & Switch Account'),
        ),
        const SizedBox(height: 18),
        Text(
          'QKaro Business ${AppConfig.appVersion} • App Version ${AppConfig.appVersion}',
          textAlign: TextAlign.center,
          style: AppTypography.labelSm.copyWith(color: AppColors.outline),
        ),
      ],
    );
  }
}

class _DashboardNotification {
  const _DashboardNotification({
    required this.icon,
    required this.accent,
    required this.bgColor,
    required this.title,
    required this.subtitle,
    required this.timeLabel,
  });

  final IconData icon;
  final Color accent;
  final Color bgColor;
  final String title;
  final String subtitle;
  final String timeLabel;
}

/// Compact operational KPI tile on the Partner Dashboard.
class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.accent,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surfaceLowest,
        borderRadius: BorderRadius.circular(16),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Flexible(
                child: Text(
                  label,
                  style: AppTypography.bodySm,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Icon(icon, size: 18, color: accent),
            ],
          ),
          Text(
            value,
            style: AppTypography.headlineSm.copyWith(
              fontWeight: FontWeight.w700,
              color: AppColors.onSurface,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

/// Interactive setting/module card rendered in the Settings tab.
class _PartnerServiceTile extends StatelessWidget {
  const _PartnerServiceTile({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceLowest,
        borderRadius: BorderRadius.circular(18),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: <Widget>[
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: iconBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: iconColor, size: 22),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        title,
                        style: AppTypography.labelMd.copyWith(fontSize: 15),
                      ),
                      const SizedBox(height: 2),
                      Text(subtitle, style: AppTypography.bodySm),
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.outline,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
