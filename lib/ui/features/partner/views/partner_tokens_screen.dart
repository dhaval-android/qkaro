import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/validators.dart';
import '../../../../domain/models/customer_details.dart';
import '../../../../domain/models/live_queue_status.dart';
import '../../../../domain/models/salon_service.dart';
import '../../../core/widgets/app_dialogs.dart';
import '../../../core/widgets/qkaro_app_bar.dart';
import '../../../core/widgets/responsive_frame.dart';
import '../../../core/widgets/status_badge.dart';
import '../view_models/partner_manage_services_view_model.dart';
import '../view_models/partner_tokens_view_model.dart';

/// Partner screen allowing salon owners to view walk-in tokens, filter by
/// server status (`waiting`, `running`, `visited`, `cancelled`), and trigger
/// status transitions (`Make Live`, `Completed`, `Cancel`).
class PartnerTokensScreen extends ConsumerStatefulWidget {
  /// Creates the [PartnerTokensScreen].
  const PartnerTokensScreen({super.key, this.embeddedInTab = false});

  /// When `true`, omits the outer [ResponsiveFrame] and back-button [AppBar]
  /// so this view can live cleanly inside the Partner bottom-tab shell.
  final bool embeddedInTab;

  @override
  ConsumerState<PartnerTokensScreen> createState() =>
      _PartnerTokensScreenState();
}

class _PartnerTokensScreenState extends ConsumerState<PartnerTokensScreen> {
  @override
  void initState() {
    super.initState();
    Future<void>.microtask(
      () => ref.read(partnerTokensViewModelProvider.notifier).loadTokens(),
    );
  }

  /// Confirms destructive token cancellation before calling [nextStatus].
  Future<void> _handleStatusChange(
    QueueEntry entry,
    QueueTokenStatus nextStatus,
  ) async {
    if (nextStatus == QueueTokenStatus.cancelled) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('Cancel Token #${entry.queuNumber}?'),
          content: Text(
            'Are you sure you want to mark ${entry.visitorName}\'s token as Cancelled?',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Keep Token'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: FilledButton.styleFrom(backgroundColor: AppColors.error),
              child: const Text('Yes, Cancel'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }

    final result = await ref
        .read(partnerTokensViewModelProvider.notifier)
        .changeTokenStatus(entry: entry, nextStatus: nextStatus);

    if (!mounted) return;
    result.when(
      onSuccess: (_) {
        final actionLabel = switch (nextStatus) {
          QueueTokenStatus.running => 'has Started (Running)',
          QueueTokenStatus.visited => 'marked Complete (Visited)',
          QueueTokenStatus.cancelled => 'has been Cancelled',
          QueueTokenStatus.waiting => 'moved to Waiting',
        };
        ScaffoldMessenger.of(context)
          ..removeCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text('Token #${entry.queuNumber} $actionLabel.'),
            ),
          );
      },
      onFailure: (error) {
        showServerMessageDialog(context, message: error.message);
      },
    );
  }

  /// Opens an owner-side walk-in booking form supporting empty or selected services.
  Future<void> _openCreateTokenSheet() async {
    final created = await showModalBottomSheet<QueueEntry>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surfaceLowest,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => const _CreateWalkInTokenSheet(),
    );

    if (created != null && mounted) {
      ScaffoldMessenger.of(context)
        ..removeCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Token #${created.queuNumber} created for ${created.visitorName}!',
            ),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(partnerTokensViewModelProvider);
    final vm = ref.read(partnerTokensViewModelProvider.notifier);
    final filtered = state.filteredTokens;

    final innerScaffold = Scaffold(
      backgroundColor: AppColors.surface,
      appBar: widget.embeddedInTab
          ? null
          : QKaroAppBar(
              title: 'Manage Tokens',
              showProfileIcon: false,
              actions: <Widget>[
                IconButton(
                  icon: const Icon(Icons.refresh_rounded),
                  tooltip: 'Refresh Tokens',
                  onPressed: state.isLoading
                      ? null
                      : () => vm.loadTokens(forceRefresh: true),
                ),
              ],
            ),
      body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(child: _SummaryRow(state: state)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 44,
                      child: FilledButton.icon(
                        onPressed: _openCreateTokenSheet,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                        label: const Text('Add Walk-In Token'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: PartnerTokenFilter.values.map((filter) {
                        final selected = state.selectedFilter == filter;
                        final count = state.countFor(filter);
                        return ChoiceChip(
                          label: Text('${filter.label} ($count)'),
                          selected: selected,
                          showCheckmark: false,
                          selectedColor: AppColors.primaryContainer,
                          backgroundColor: AppColors.surfaceLowest,
                          labelStyle: AppTypography.labelSm.copyWith(
                            color: selected ? Colors.white : AppColors.onSurface,
                          ),
                          onSelected: (_) => vm.setFilter(filter),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: vm.loadTokens,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 36),
                    children: <Widget>[
                      if (state.isLoading && state.tokens.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 48),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (state.errorMessage != null && state.tokens.isEmpty)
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
                          style: AppTypography.bodyMd.copyWith(
                            color: AppColors.error,
                          ),
                        ),
                        const SizedBox(height: 14),
                        FilledButton(
                          onPressed: vm.loadTokens,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  )
                else if (filtered.isEmpty)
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
                          Icons.confirmation_number_outlined,
                          size: 42,
                          color: AppColors.outline,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          state.selectedFilter == PartnerTokenFilter.all
                              ? 'No tokens in queue yet'
                              : 'No ${state.selectedFilter.label.toLowerCase()} tokens',
                          style: AppTypography.headlineSm,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Pull down or tap refresh to sync the latest walk-in tokens.',
                          textAlign: TextAlign.center,
                          style: AppTypography.bodySm,
                        ),
                      ],
                    ),
                  )
                else
                  ...filtered.map(
                    (entry) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _PartnerTokenCard(
                        entry: entry,
                        isUpdating: state.updatingTokenId == entry.queuId,
                        onMakeLive: () => _handleStatusChange(
                          entry,
                          QueueTokenStatus.running,
                        ),
                        onComplete: () => _handleStatusChange(
                          entry,
                          QueueTokenStatus.visited,
                        ),
                        onCancel: () => _handleStatusChange(
                          entry,
                          QueueTokenStatus.cancelled,
                        ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );

    if (widget.embeddedInTab) {
      return innerScaffold;
    }

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: ResponsiveFrame(child: innerScaffold),
    );
  }
}

/// Compact summary row counting waiting, running, and completed tokens.
class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.state});

  final PartnerTokensState state;

  @override
  Widget build(BuildContext context) {
    final waiting = state.countFor(PartnerTokenFilter.waiting);
    final running = state.countFor(PartnerTokenFilter.running);
    final visited = state.countFor(PartnerTokenFilter.visited);

    return Row(
      children: <Widget>[
        Expanded(
          child: _MetricPill(
            label: 'Waiting',
            value: '$waiting',
            color: AppColors.primary,
            bgColor: AppColors.primarySoftTint,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _MetricPill(
            label: 'Running',
            value: '$running',
            color: AppColors.secondary,
            bgColor: AppColors.liveSubtle,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _MetricPill(
            label: 'Visited',
            value: '$visited',
            color: AppColors.onSecondaryFixed,
            bgColor: AppColors.secondaryContainer.withValues(alpha: 0.45),
          ),
        ),
      ],
    );
  }
}

class _MetricPill extends StatelessWidget {
  const _MetricPill({
    required this.label,
    required this.value,
    required this.color,
    required this.bgColor,
  });

  final String label;
  final String value;
  final Color color;
  final Color bgColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: AppTypography.labelSm.copyWith(color: color),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: AppTypography.headlineSm.copyWith(
              color: color,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

/// Interactive owner token card displaying patron details, status pill, and
/// Make Live / Completed / Cancel action buttons.
class _PartnerTokenCard extends StatelessWidget {
  const _PartnerTokenCard({
    required this.entry,
    required this.isUpdating,
    required this.onMakeLive,
    required this.onComplete,
    required this.onCancel,
  });

  final QueueEntry entry;
  final bool isUpdating;
  final VoidCallback onMakeLive;
  final VoidCallback onComplete;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final status = entry.tokenStatus;
    final (badgeBg, badgeFg, dotColor) = switch (status) {
      QueueTokenStatus.waiting => (
          AppColors.primarySoftTint,
          AppColors.primary,
          AppColors.primary,
        ),
      QueueTokenStatus.running => (
          AppColors.secondaryContainer.withValues(alpha: 0.5),
          AppColors.secondary,
          AppColors.secondary,
        ),
      QueueTokenStatus.visited => (
          const Color(0xFFE0F2FE),
          const Color(0xFF0369A1),
          const Color(0xFF0284C7),
        ),
      QueueTokenStatus.cancelled => (
          AppColors.errorContainer.withValues(alpha: 0.65),
          AppColors.error,
          AppColors.error,
        ),
    };

    final canMakeLive = status == QueueTokenStatus.waiting;
    final canComplete = status == QueueTokenStatus.waiting ||
        status == QueueTokenStatus.running;
    final canCancel = status == QueueTokenStatus.waiting ||
        status == QueueTokenStatus.running;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surfaceLowest,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: status == QueueTokenStatus.running
              ? AppColors.secondary.withValues(alpha: 0.55)
              : AppColors.surfaceHigh,
          width: status == QueueTokenStatus.running ? 1.5 : 1,
        ),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '#${entry.queuNumber}',
                  style: AppTypography.headlineSm.copyWith(
                    color: badgeFg,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      entry.visitorName,
                      style: AppTypography.bodyLg.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      <String>[
                        if (entry.gender.isNotEmpty)
                          '${entry.gender[0].toUpperCase()}${entry.gender.substring(1).toLowerCase()}',
                        if (entry.phone.isNotEmpty) entry.phone,
                        if (entry.arrivalTime.isNotEmpty) entry.arrivalTime,
                      ].join(' • '),
                      style: AppTypography.bodySm,
                    ),
                    if (entry.note.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 4),
                      Text(
                        entry.note,
                        style: AppTypography.bodySm.copyWith(
                          color: AppColors.onSurface,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusBadge(
                label: status.label,
                backgroundColor: badgeBg,
                textColor: badgeFg,
                dotColor: dotColor,
                pulsing: status == QueueTokenStatus.running,
              ),
            ],
          ),
          if (canMakeLive || canComplete || canCancel) ...<Widget>[
            const Divider(height: 22, color: AppColors.surfaceHighest),
            if (isUpdating)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 6),
                child: Center(
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.2),
                  ),
                ),
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  if (canMakeLive)
                    FilledButton.icon(
                      onPressed: onMakeLive,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.secondary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      icon: const Icon(Icons.play_arrow_rounded, size: 18),
                      label: const Text('Start'),
                    ),
                  if (canComplete)
                    FilledButton.tonalIcon(
                      onPressed: onComplete,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primarySoftTint,
                        foregroundColor: AppColors.primary,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      icon: const Icon(Icons.check_circle_outline_rounded, size: 17),
                      label: const Text('Complete'),
                    ),
                  if (canCancel)
                    OutlinedButton.icon(
                      onPressed: onCancel,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.error,
                        side: const BorderSide(color: AppColors.errorContainer),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      icon: const Icon(Icons.close_rounded, size: 17),
                      label: const Text('Cancel'),
                    ),
                ],
              ),
          ],
        ],
      ),
    );
  }
}

/// Stateful modal bottom sheet for creating a walk-in token in the Partner Portal.
///
/// Owns all [TextEditingController] instances so they are disposed strictly in
/// [State.dispose] after the closing route finishes unmounting cleanly.
class _CreateWalkInTokenSheet extends ConsumerStatefulWidget {
  const _CreateWalkInTokenSheet();

  @override
  ConsumerState<_CreateWalkInTokenSheet> createState() =>
      _CreateWalkInTokenSheetState();
}

class _CreateWalkInTokenSheetState
    extends ConsumerState<_CreateWalkInTokenSheet> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _phoneCtrl = TextEditingController();
  final TextEditingController _ageCtrl = TextEditingController();
  final TextEditingController _noteCtrl = TextEditingController();

  Gender _selectedGender = Gender.male;
  final Set<String> _selectedServiceIds = <String>{};
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    Future<void>.microtask(() {
      if (!mounted) return;
      final servicesState = ref.read(partnerManageServicesViewModelProvider);
      if (servicesState.services.isEmpty && !servicesState.isLoading) {
        ref
            .read(partnerManageServicesViewModelProvider.notifier)
            .loadServices();
      }
    });
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _ageCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit(List<SalonService> availableServices) async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _isSaving = true);

    final selectedServices = availableServices
        .where((s) => _selectedServiceIds.contains(s.id))
        .toList();

    final result =
        await ref.read(partnerTokensViewModelProvider.notifier).createOwnerToken(
              fullName: _nameCtrl.text,
              phone: _phoneCtrl.text,
              gender: _selectedGender,
              age: int.tryParse(_ageCtrl.text.trim()) ?? 25,
              note: _noteCtrl.text,
              selectedServices: selectedServices,
            );

    if (!mounted) return;
    setState(() => _isSaving = false);

    result.when(
      onSuccess: (entry) {
        Navigator.of(context).pop(entry);
      },
      onFailure: (error) {
        showServerMessageDialog(context, message: error.message);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final servicesState = ref.watch(partnerManageServicesViewModelProvider);
    final activeServices =
        servicesState.services.where((s) => s.isActive).toList();
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, bottomInset + 24),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.outlineVariant.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(9999),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Create Walk-In Token',
                style: AppTypography.headlineSm,
              ),
              const SizedBox(height: 4),
              Text(
                'Book a desk token directly for a walk-in customer (services optional).',
                style: AppTypography.bodySm,
              ),
              const SizedBox(height: 14),
              Text('Full Name *', style: AppTypography.labelMd),
              const SizedBox(height: 6),
              TextFormField(
                controller: _nameCtrl,
                validator: Validators.fullName,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  hintText: 'Enter customer name',
                  filled: true,
                  fillColor: AppColors.surfaceLow,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text('Mobile Number *', style: AppTypography.labelMd),
              const SizedBox(height: 6),
              TextFormField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                maxLength: 10,
                validator: Validators.mobileNumber,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  hintText: '10-digit mobile number',
                  counterText: '',
                  filled: true,
                  fillColor: AppColors.surfaceLow,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text('Gender *', style: AppTypography.labelMd),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: Gender.values.map((gender) {
                  final active = _selectedGender == gender;
                  return ChoiceChip(
                    label: Text(gender.label),
                    selected: active,
                    showCheckmark: false,
                    selectedColor: AppColors.primary,
                    backgroundColor: AppColors.surfaceLow,
                    labelStyle: AppTypography.labelSm.copyWith(
                      color: active ? Colors.white : AppColors.onSurface,
                    ),
                    onSelected: (_) =>
                        setState(() => _selectedGender = gender),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              Text('Age *', style: AppTypography.labelMd),
              const SizedBox(height: 6),
              TextFormField(
                controller: _ageCtrl,
                keyboardType: TextInputType.number,
                validator: Validators.age,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  hintText: 'e.g., 28',
                  filled: true,
                  fillColor: AppColors.surfaceLow,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text('Note (Optional)', style: AppTypography.labelMd),
              const SizedBox(height: 6),
              TextFormField(
                controller: _noteCtrl,
                maxLines: 2,
                decoration: InputDecoration(
                  hintText: 'Any preference or walk-in note',
                  filled: true,
                  fillColor: AppColors.surfaceLow,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              if (activeServices.isNotEmpty) ...<Widget>[
                const SizedBox(height: 12),
                Text('Services (Optional)', style: AppTypography.labelMd),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: activeServices.map((service) {
                    final selected = _selectedServiceIds.contains(service.id);
                    return FilterChip(
                      label: Text(service.name),
                      selected: selected,
                      selectedColor: AppColors.primarySoftTint,
                      checkmarkColor: AppColors.primary,
                      backgroundColor: AppColors.surfaceLow,
                      labelStyle: AppTypography.labelSm.copyWith(
                        color: selected
                            ? AppColors.primary
                            : AppColors.onSurface,
                      ),
                      onSelected: (isChecked) {
                        setState(() {
                          if (isChecked) {
                            _selectedServiceIds.add(service.id);
                          } else {
                            _selectedServiceIds.remove(service.id);
                          }
                        });
                      },
                    );
                  }).toList(),
                ),
              ],
              const SizedBox(height: 18),
              SizedBox(
                height: 48,
                child: FilledButton.icon(
                  onPressed:
                      _isSaving ? null : () => _submit(activeServices),
                  icon: _isSaving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.confirmation_number_outlined),
                  label: Text(
                    _isSaving ? 'Creating...' : 'Create Token',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
