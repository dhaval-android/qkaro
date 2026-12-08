import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../domain/models/partner_owner.dart';
import '../../../core/widgets/qkaro_app_bar.dart';
import '../../../core/widgets/responsive_frame.dart';
import '../view_models/partner_billing_view_model.dart';

/// Partner screen presenting `/api/qkaro/salon/billing` payment summary and
/// transaction reconciliation records by date range.
class PartnerBillingScreen extends ConsumerStatefulWidget {
  /// Creates the [PartnerBillingScreen].
  const PartnerBillingScreen({super.key});

  @override
  ConsumerState<PartnerBillingScreen> createState() =>
      _PartnerBillingScreenState();
}

class _PartnerBillingScreenState extends ConsumerState<PartnerBillingScreen> {
  @override
  void initState() {
    super.initState();
    Future<void>.microtask(
      () => ref.read(partnerBillingViewModelProvider.notifier).loadBilling(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(partnerBillingViewModelProvider);
    final vm = ref.read(partnerBillingViewModelProvider.notifier);
    final summary = state.report?.summary;
    final entries = state.report?.entries ?? const <PartnerBillingEntry>[];

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: ResponsiveFrame(
        child: Scaffold(
          backgroundColor: AppColors.surface,
          appBar: const QKaroAppBar(title: 'Billing & Revenue'),
          body: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 40),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                // Date range chips
                SizedBox(
                  height: 40,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: BillingDateRange.values.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final range = BillingDateRange.values[index];
                      final selected = state.selectedRange == range;
                      return ChoiceChip(
                        label: Text(range.label),
                        selected: selected,
                        showCheckmark: false,
                        selectedColor: AppColors.primaryContainer,
                        backgroundColor: AppColors.surfaceLowest,
                        labelStyle: AppTypography.labelSm.copyWith(
                          color:
                              selected ? Colors.white : AppColors.onSurface,
                        ),
                        onSelected: (_) => vm.loadBilling(range: range),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 16),
                if (state.isLoading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 48),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (state.errorMessage != null)
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceLowest,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: AppTheme.cardShadow,
                    ),
                    child: Column(
                      children: <Widget>[
                        const Icon(
                          Icons.error_outline_rounded,
                          size: 40,
                          color: AppColors.error,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          state.errorMessage!,
                          textAlign: TextAlign.center,
                          style: AppTypography.bodyMd,
                        ),
                        const SizedBox(height: 14),
                        FilledButton.icon(
                          onPressed: () => vm.loadBilling(),
                          icon: const Icon(Icons.refresh_rounded, size: 18),
                          label: const Text('Retry'),
                        ),
                      ],
                    ),
                  )
                else ...<Widget>[
                  // Summary Metrics Card
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceLowest,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: AppTheme.cardShadow,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Payment Summary',
                          style: AppTypography.headlineSm,
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: _MetricTile(
                                label: 'Total Billing',
                                value: Formatters.inr(
                                  summary?.totalBillingPayment ?? 0.0,
                                  showDecimals: true,
                                ),
                                color: AppColors.primary,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _MetricTile(
                                label: 'Reconciled',
                                value: Formatters.inr(
                                  summary?.totalReconcile ?? 0.0,
                                  showDecimals: true,
                                ),
                                color: AppColors.secondary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        _MetricTile(
                          label: 'Reconcile Pending Payment',
                          value: Formatters.inr(
                            summary?.reconcilePendingPayment ?? 0.0,
                            showDecimals: true,
                          ),
                          color: AppColors.onSurface,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Transactions (${entries.length})',
                    style: AppTypography.labelLg,
                  ),
                  const SizedBox(height: 10),
                  if (entries.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceLowest,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: AppTheme.cardShadow,
                      ),
                      child: Column(
                        children: <Widget>[
                          const Icon(
                            Icons.receipt_long_outlined,
                            size: 40,
                            color: AppColors.outline,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'No billing records found',
                            style: AppTypography.headlineSm.copyWith(
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Payments collected via QKaro tokens appear here automatically.',
                            textAlign: TextAlign.center,
                            style: AppTypography.bodySm,
                          ),
                        ],
                      ),
                    )
                  else
                    ...entries.map((item) {
                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceLowest,
                          borderRadius: BorderRadius.circular(18),
                          boxShadow: AppTheme.cardShadow,
                        ),
                        child: Row(
                          children: <Widget>[
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: AppColors.primarySoftTint,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Center(
                                child: Text(
                                  '#${item.tokenNumber}',
                                  style: AppTypography.labelSm.copyWith(
                                    color: AppColors.primary,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    item.customerName,
                                    style: AppTypography.labelMd,
                                  ),
                                  Text(
                                    '${item.paymentMethod} • ${item.dateLabel.isEmpty ? item.status : item.dateLabel}',
                                    style: AppTypography.bodySm,
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              Formatters.inr(item.amount, showDecimals: true),
                              style: AppTypography.headlineSm.copyWith(
                                fontSize: 15,
                                color: AppColors.secondary,
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surfaceLow,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(label, style: AppTypography.bodySm),
          const SizedBox(height: 4),
          Text(
            value,
            style: AppTypography.headlineSm.copyWith(
              fontSize: 17,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
