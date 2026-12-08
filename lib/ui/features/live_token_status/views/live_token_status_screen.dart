import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/providers.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../domain/models/live_queue_status.dart';
import '../../../../domain/models/salon.dart';
import '../../../core/widgets/primary_cta_button.dart';
import '../../../core/widgets/qkaro_app_bar.dart';
import '../../../core/widgets/responsive_frame.dart';
import '../../../core/widgets/status_badge.dart';
import '../view_models/live_token_status_view_model.dart';

/// Live Token Status screen powered by `/api/qkaro/salon/live_status`.
class LiveTokenStatusScreen extends ConsumerStatefulWidget {
  /// Creates the [LiveTokenStatusScreen] tracking [tokenId].
  const LiveTokenStatusScreen({super.key, required this.tokenId});

  /// Active `queu_id` or salon sequence code from the route path.
  final String tokenId;

  @override
  ConsumerState<LiveTokenStatusScreen> createState() =>
      _LiveTokenStatusScreenState();
}

class _LiveTokenStatusScreenState extends ConsumerState<LiveTokenStatusScreen> {
  @override
  void initState() {
    super.initState();
    Future<void>.microtask(_bootstrapAndLoadQueue);
  }

  /// Resolves the active [Salon] from Riverpod or local storage and starts polling.
  Future<void> _bootstrapAndLoadQueue() async {
    Salon? salon = ref.read(activeSalonProvider);
    salon ??= await ref.read(salonRepositoryProvider).getCachedSalon();
    if (!mounted) return;

    if (salon != null) {
      ref.read(activeSalonProvider.notifier).setSalon(salon);
      await ref
          .read(liveTokenStatusViewModelProvider.notifier)
          .initialize(salon);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(liveTokenStatusViewModelProvider);
    final status = state.status;
    final activeSalon = ref.watch(activeSalonProvider);

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: ResponsiveFrame(
        child: Scaffold(
          backgroundColor: AppColors.surface,
          appBar: const QKaroAppBar(title: 'Live Token Status'),
          body: state.isLoading && status == null
              ? const Center(child: CircularProgressIndicator())
              : status == null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Text(
                              state.errorMessage ?? 'Unable to load queue.',
                              textAlign: TextAlign.center,
                              style: AppTypography.bodyMd,
                            ),
                            const SizedBox(height: 16),
                            FilledButton(
                              onPressed: _bootstrapAndLoadQueue,
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      ),
                    )
                  : SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 36),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          _QueueAlertBanner(status: status),
                          const SizedBox(height: 18),
                          _HeroTokenCard(status: status),
                          const SizedBox(height: 18),
                          _LiveQueueListCard(status: status),
                          const SizedBox(height: 22),
                          PrimaryCtaButton(
                            label: state.recentlyUpdated
                                ? 'Updated Just Now!'
                                : 'Refresh Status',
                            leadingIcon: state.recentlyUpdated
                                ? Icons.check_circle_outline_rounded
                                : Icons.refresh_rounded,
                            isLoading: state.isRefreshing,
                            loadingLabel: 'Syncing...',
                            onPressed: () => ref
                                .read(liveTokenStatusViewModelProvider.notifier)
                                .refreshStatus(),
                          ),
                          const SizedBox(height: 10),
                          Center(
                            child: TextButton.icon(
                              onPressed: () {
                                final code = activeSalon?.preferredRouteCode ??
                                    (status.salonUserId.isNotEmpty
                                        ? status.salonUserId
                                        : '1');
                                context.goNamed(
                                  AppRoutes.salonDetailName,
                                  pathParameters: <String, String>{
                                    'salonCode': code,
                                  },
                                );
                              },
                              icon: const Icon(Icons.arrow_back_rounded, size: 16),
                              label: const Text('Back to Salon Home'),
                              style: TextButton.styleFrom(
                                foregroundColor: AppColors.onSurfaceVariant,
                              ),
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

/// Top green notification banner announcing the live queue status.
class _QueueAlertBanner extends StatelessWidget {
  const _QueueAlertBanner({required this.status});

  final LiveQueueStatus status;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.secondaryContainer.withValues(alpha: 0.34),
        borderRadius: BorderRadius.circular(18),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x08006C49),
            blurRadius: 10,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 38,
            height: 38,
            decoration: const BoxDecoration(
              color: Color(0xFF6FFBBE),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.notifications_active_rounded,
              size: 20,
              color: AppColors.onSecondaryFixed,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  status.alertTitle,
                  style: AppTypography.labelMd.copyWith(
                    color: AppColors.onSecondaryFixed,
                  ),
                ),
                Text(
                  status.alertSubtitle,
                  style: AppTypography.bodySm.copyWith(
                    color: AppColors.secondary,
                  ),
                ),
              ],
            ),
          ),
          if (status.salonUserId.isNotEmpty) ...<Widget>[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFF6FFBBE),
                borderRadius: BorderRadius.circular(9999),
              ),
              child: Text(
                status.salonUserId,
                style: AppTypography.labelSm.copyWith(
                  color: AppColors.onSecondaryFixed,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Hero token summary card displaying `YOUR TOKEN` (or active token) and position.
class _HeroTokenCard extends StatelessWidget {
  const _HeroTokenCard({required this.status});

  final LiveQueueStatus status;

  @override
  Widget build(BuildContext context) {
    final estWait = status.estimatedTurnMinutes;
    final approxDuration = status.userTokenApproxMinutes;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surfaceLowest,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.surfaceHigh.withValues(alpha: 0.7)),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            status.hasActiveUserToken ? 'YOUR TOKEN' : 'CURRENTLY SERVING / NEXT',
            style: AppTypography.labelSm.copyWith(
              color: AppColors.onSurfaceVariant,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Text(
                status.userTokenNumber,
                style: AppTypography.tokenDisplay.copyWith(fontSize: 34),
              ),
              const SizedBox(width: 10),
              if (status.hasActiveUserToken)
                StatusBadge(
                  label: Formatters.ordinalInLine(status.queuePosition),
                  backgroundColor: AppColors.primaryFixed.withValues(alpha: 0.45),
                  textColor: AppColors.primary,
                )
              else
                StatusBadge(
                  label: '${status.entries.length} IN QUEUE',
                  backgroundColor: AppColors.primaryFixed.withValues(alpha: 0.45),
                  textColor: AppColors.primary,
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            status.salonUserId.isNotEmpty
                ? '${status.salonName} • ${status.salonUserId}'
                : status.salonName,
            style: AppTypography.bodySm,
          ),
          if (estWait != null || approxDuration != null) ...<Widget>[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: <Widget>[
                if (estWait != null)
                  StatusBadge(
                    icon: Icons.schedule_rounded,
                    label: status.hasActiveUserToken
                        ? (estWait <= 0
                            ? 'Est. Turn: Ready Now'
                            : 'Est. Wait: ~$estWait mins')
                        : 'Total Queue Wait: ~$estWait mins',
                    backgroundColor: AppColors.primarySoftTint,
                    textColor: AppColors.primary,
                  ),
                if (approxDuration != null && approxDuration > 0)
                  StatusBadge(
                    icon: Icons.timelapse_rounded,
                    label: 'Duration: ~$approxDuration mins',
                    backgroundColor: AppColors.surfaceLow,
                    textColor: AppColors.onSurfaceVariant,
                  ),
              ],
            ),
            if (estWait != null &&
                estWait > 0 &&
                status.peopleAheadCount > 0) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                status.hasActiveUserToken
                    ? 'Expected wait based on ${status.peopleAheadCount} previous ${status.peopleAheadCount == 1 ? 'token' : 'tokens'}: ~$estWait mins'
                    : 'Expected duration across ${status.peopleAheadCount} active ${status.peopleAheadCount == 1 ? 'token' : 'tokens'}: ~$estWait mins',
                style: AppTypography.bodySm.copyWith(
                  color: AppColors.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

/// Sequential live queue card showing every entry returned by `live_status_data`.
class _LiveQueueListCard extends StatelessWidget {
  const _LiveQueueListCard({required this.status});

  final LiveQueueStatus status;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceLowest,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.surfaceHigh.withValues(alpha: 0.7)),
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
                      Icons.format_list_bulleted_rounded,
                      size: 20,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'Live Token Queue',
                        style: AppTypography.headlineSm,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusBadge(
                label: 'Live',
                backgroundColor:
                    AppColors.secondaryContainer.withValues(alpha: 0.4),
                textColor: AppColors.secondary,
                dotColor: AppColors.secondary,
                pulsing: true,
              ),
            ],
          ),
          const Divider(height: 22, color: AppColors.surfaceHighest),
          if (status.entries.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Text(
                'No patrons currently waiting in queue.',
                style: AppTypography.bodyMd,
              ),
            )
          else
            ...status.entries.map(
              (entry) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _QueueEntryTile(entry: entry),
              ),
            ),
          const Divider(height: 16, color: AppColors.surfaceHighest),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Expanded(
                child: Row(
                  children: <Widget>[
                    const Icon(
                      Icons.info_outline_rounded,
                      size: 16,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        status.hasActiveUserToken
                            ? '${status.peopleAheadCount} people ahead of your turn'
                            : '${status.entries.length} active tokens in queue',
                        style: AppTypography.bodySm,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'Avg ~${status.averageMinutesPerClient} min/client',
                style: AppTypography.bodySm.copyWith(
                  color: AppColors.secondary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Individual row inside the Live Token Queue list.
class _QueueEntryTile extends StatelessWidget {
  const _QueueEntryTile({required this.entry});

  final QueueEntry entry;

  @override
  Widget build(BuildContext context) {
    final isUser = entry.isCurrentUser;
    final isInChair = entry.stage == QueueEntryStage.inChair;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isUser
            ? AppColors.primaryFixed.withValues(alpha: 0.45)
            : AppColors.surfaceLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isUser ? AppColors.primary : AppColors.surfaceHigh,
          width: isUser ? 2 : 1,
        ),
        boxShadow: isUser
            ? const <BoxShadow>[
                BoxShadow(
                  color: Color(0x2E154638),
                  blurRadius: 14,
                  offset: Offset(0, 4),
                ),
              ]
            : null,
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: isUser
                  ? AppColors.primary
                  : isInChair
                      ? AppColors.secondaryContainer.withValues(alpha: 0.55)
                      : AppColors.surfaceHighest,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Center(
              child: isUser
                  ? const Icon(
                      Icons.person_outline_rounded,
                      size: 20,
                      color: Colors.white,
                    )
                  : isInChair
                      ? const Icon(
                          Icons.chair_outlined,
                          size: 20,
                          color: AppColors.secondary,
                        )
                      : Text(
                          entry.orderIndex.toString().padLeft(2, '0'),
                          style: AppTypography.labelMd.copyWith(
                            color: AppColors.onSurfaceVariant,
                          ),
                        ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    Text(
                      '#${entry.queuNumber}',
                      style: AppTypography.headlineSm.copyWith(
                        fontWeight: FontWeight.w700,
                        color: isUser ? AppColors.primary : AppColors.onSurface,
                      ),
                    ),
                    if (isUser)
                      const StatusBadge(
                        label: 'YOUR TOKEN',
                        icon: Icons.star_outline_rounded,
                        backgroundColor: AppColors.primary,
                        textColor: Colors.white,
                      )
                    else
                      StatusBadge(
                        label: entry.stage.label,
                        backgroundColor: isInChair
                            ? AppColors.secondaryContainer
                            : entry.stage == QueueEntryStage.cancelled
                                ? AppColors.errorContainer
                                : AppColors.surfaceHighest,
                        textColor: isInChair
                            ? AppColors.onSecondaryFixed
                            : entry.stage == QueueEntryStage.cancelled
                                ? AppColors.error
                                : AppColors.onSurfaceVariant,
                      ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  entry.subtitle,
                  style: AppTypography.bodySm.copyWith(
                    color: isUser
                        ? AppColors.primary
                        : AppColors.onSurfaceVariant,
                    fontWeight: isUser ? FontWeight.w600 : FontWeight.w400,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text(
                isInChair
                    ? 'RUNNING'
                    : (isUser ? 'EST. TURN' : 'Wait'),
                style: AppTypography.labelSm.copyWith(
                  color: isUser ? AppColors.primary : AppColors.onSurfaceVariant,
                ),
              ),
              Text(
                isInChair && entry.approxTimeMinutes != null
                    ? '~${entry.approxTimeMinutes} mins'
                    : '~${entry.estimatedMinutes} mins',
                style: AppTypography.labelMd.copyWith(
                  color: isUser
                      ? AppColors.primary
                      : isInChair
                          ? AppColors.secondary
                          : AppColors.onSurface,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (!isInChair && entry.approxTimeMinutes != null)
                Text(
                  'Slot ~${entry.approxTimeMinutes}m',
                  style: AppTypography.bodySm.copyWith(
                    fontSize: 10,
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
