import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../domain/models/salon_service.dart';
import '../../../core/widgets/primary_cta_button.dart';
import '../../../core/widgets/qkaro_app_bar.dart';
import '../../../core/widgets/responsive_frame.dart';
import '../view_models/partner_manage_services_view_model.dart';

/// Partner screen allowing Salon Owners to create, edit, and delete salon services.
class PartnerManageServicesScreen extends ConsumerStatefulWidget {
  /// Creates the [PartnerManageServicesScreen].
  const PartnerManageServicesScreen({super.key, this.embeddedInTab = false});

  /// When `true`, omits the outer [ResponsiveFrame] and back-button [AppBar]
  /// so this view can live cleanly inside the Partner bottom-tab shell.
  final bool embeddedInTab;

  @override
  ConsumerState<PartnerManageServicesScreen> createState() =>
      _PartnerManageServicesScreenState();
}

class _PartnerManageServicesScreenState
    extends ConsumerState<PartnerManageServicesScreen> {
  static const List<({String key, String label, IconData icon})> _iconChoices =
      <({String key, String label, IconData icon})>[
    (key: 'fa-scissors', label: 'Haircut', icon: Icons.content_cut_rounded),
    (key: 'fa-spa', label: 'Hair Spa', icon: Icons.spa_outlined),
    (
      key: 'fa-user-md',
      label: 'Skin / Facial',
      icon: Icons.face_retouching_natural_rounded,
    ),
    (key: 'fa-medkit', label: 'Grooming', icon: Icons.health_and_safety_outlined),
    (key: 'fa-heartbeat', label: 'Wellness', icon: Icons.favorite_border_rounded),
  ];

  @override
  void initState() {
    super.initState();
    Future<void>.microtask(
      () => ref.read(partnerManageServicesViewModelProvider.notifier).loadServices(),
    );
  }

  /// Resolves an [iconKey] into a crisp Material icon.
  IconData _resolveIcon(String iconKey) {
    for (final choice in _iconChoices) {
      if (choice.key == iconKey.trim().toLowerCase()) {
        return choice.icon;
      }
    }
    return Icons.content_cut_rounded;
  }

  /// Opens a modal sheet to create a new service or edit an [existing] service.
  Future<void> _openServiceEditor({SalonService? existing}) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surfaceLowest,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return _ServiceEditorSheet(
          existing: existing,
          iconChoices: _iconChoices,
        );
      },
    );

    if (saved == true && mounted) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            content: Text(
              existing != null
                  ? 'Service updated successfully.'
                  : 'New service added!',
            ),
          ),
        );
    }
  }

  /// Confirms and deletes [service].
  Future<void> _confirmDelete(SalonService service) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Service?'),
        content: Text('Are you sure you want to remove "${service.name}"?'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    final deleted = await ref
        .read(partnerManageServicesViewModelProvider.notifier)
        .deleteService(service.id);
    if (!mounted || !deleted) return;

    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(content: Text('Deleted "${service.name}"')),
      );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(partnerManageServicesViewModelProvider);

    final innerScaffold = Scaffold(
      backgroundColor: AppColors.surface,
      appBar: widget.embeddedInTab
          ? null
          : const QKaroAppBar(title: 'Manage Services'),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: state.isSaving ? null : () => _openServiceEditor(),
        backgroundColor: AppColors.primaryContainer,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add Service'),
      ),
      body: state.isLoading
          ? const Center(child: CircularProgressIndicator())
          : state.services.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        const Icon(
                          Icons.content_cut_rounded,
                          size: 48,
                          color: AppColors.outline,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'No services added yet',
                          style: AppTypography.headlineSm,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Tap "Add Service" below to list treatments for your customers.',
                          textAlign: TextAlign.center,
                          style: AppTypography.bodyMd,
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                  itemCount: state.services.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final service = state.services[index];
                    return Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceLowest,
                        borderRadius: BorderRadius.circular(18),
                        boxShadow: AppTheme.cardShadow,
                      ),
                      child: Row(
                        children: <Widget>[
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: AppColors.primarySoftTint,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              _resolveIcon(service.iconKey),
                              color: AppColors.primary,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  service.name,
                                  style: AppTypography.headlineSm.copyWith(
                                    fontSize: 16,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  service.description,
                                  style: AppTypography.bodySm,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                if (service.priceInr != null ||
                                    service.durationMinutes != null ||
                                    !service.isActive) ...<Widget>[
                                  const SizedBox(height: 6),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 4,
                                    children: <Widget>[
                                      if (service.priceInr != null)
                                        Text(
                                          '₹${service.priceInr!.toStringAsFixed(0)}',
                                          style: AppTypography.labelSm.copyWith(
                                            color: AppColors.primary,
                                          ),
                                        ),
                                      if (service.durationMinutes != null)
                                        Text(
                                          '${service.durationMinutes} min',
                                          style: AppTypography.bodySm,
                                        ),
                                      if (!service.isActive)
                                        Text(
                                          'Inactive',
                                          style: AppTypography.labelSm.copyWith(
                                            color: AppColors.error,
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Edit Service',
                            onPressed: () =>
                                _openServiceEditor(existing: service),
                            icon: const Icon(
                              Icons.edit_outlined,
                              color: AppColors.primary,
                              size: 20,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Delete Service',
                            onPressed: () => _confirmDelete(service),
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              color: AppColors.error,
                              size: 20,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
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

/// Modal bottom-sheet editor for creating or updating a salon service.
///
/// Owns its [TextEditingController] instances so Flutter disposes them cleanly
/// after the bottom-sheet exit animation finishes.
class _ServiceEditorSheet extends ConsumerStatefulWidget {
  const _ServiceEditorSheet({
    required this.iconChoices,
    this.existing,
  });

  final List<({String key, String label, IconData icon})> iconChoices;
  final SalonService? existing;

  @override
  ConsumerState<_ServiceEditorSheet> createState() =>
      _ServiceEditorSheetState();
}

class _ServiceEditorSheetState extends ConsumerState<_ServiceEditorSheet> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _priceCtrl;
  late final TextEditingController _timeCtrl;
  late final TextEditingController _seqCtrl;
  late String _selectedIcon;
  late bool _isActive;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.existing?.name ?? '');
    _descCtrl =
        TextEditingController(text: widget.existing?.description ?? '');
    _priceCtrl = TextEditingController(
      text: widget.existing?.priceInr?.toStringAsFixed(0) ?? '350',
    );
    _timeCtrl = TextEditingController(
      text: (widget.existing?.durationMinutes ?? 30).toString(),
    );
    _seqCtrl = TextEditingController(
      text: (widget.existing?.sequence ?? 10).toString(),
    );
    _selectedIcon = widget.existing?.iconKey ?? widget.iconChoices.first.key;
    _isActive = widget.existing?.isActive ?? true;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    _priceCtrl.dispose();
    _timeCtrl.dispose();
    _seqCtrl.dispose();
    super.dispose();
  }

  InputDecoration _sheetFieldDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: AppTypography.bodyMd.copyWith(color: AppColors.outlineVariant),
      filled: true,
      fillColor: AppColors.surfaceLow,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
    );
  }

  Future<void> _submit() async {
    if (_isSubmitting || !(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    setState(() => _isSubmitting = true);
    final vm = ref.read(partnerManageServicesViewModelProvider.notifier);
    final parsedPrice = double.tryParse(_priceCtrl.text.trim()) ?? 0.0;
    final parsedTime = int.tryParse(_timeCtrl.text.trim()) ?? 30;
    final parsedSequence = int.tryParse(_seqCtrl.text.trim()) ?? 10;
    final existing = widget.existing;
    final bool ok;
    if (existing != null) {
      ok = await vm.updateService(
        SalonService(
          id: existing.id,
          name: _nameCtrl.text.trim(),
          description: _descCtrl.text.trim(),
          iconKey: _selectedIcon,
          priceInr: parsedPrice,
          durationMinutes: parsedTime,
          sequence: parsedSequence,
          isActive: _isActive,
        ),
      );
    } else {
      ok = await vm.createService(
        name: _nameCtrl.text.trim(),
        description: _descCtrl.text.trim(),
        iconKey: _selectedIcon,
        price: parsedPrice,
        approxTime: parsedTime,
        sequence: parsedSequence,
        isActive: _isActive,
      );
    }

    if (!mounted) return;
    setState(() => _isSubmitting = false);
    if (ok) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.existing != null;
    final errorMessage =
        ref.watch(partnerManageServicesViewModelProvider).errorMessage;

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.88,
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          16,
          20,
          MediaQuery.of(context).viewInsets.bottom + 24,
        ),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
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
                Text(
                  isEditing ? 'Edit Salon Service' : 'Add New Service',
                  style: AppTypography.headlineSm,
                ),
                const SizedBox(height: 14),
                Text('Service Name *', style: AppTypography.labelMd),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _nameCtrl,
                  validator: (val) => (val == null || val.trim().length < 2)
                      ? 'Enter a service name.'
                      : null,
                  decoration: _sheetFieldDecoration(
                    'e.g., Signature Haircut & Wash',
                  ),
                ),
                const SizedBox(height: 12),
                Text('Description *', style: AppTypography.labelMd),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _descCtrl,
                  maxLines: 2,
                  validator: (val) => (val == null || val.trim().length < 4)
                      ? 'Enter a brief service description.'
                      : null,
                  decoration: _sheetFieldDecoration(
                    'Describe what is included in this service',
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text('Price (₹) *', style: AppTypography.labelMd),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: _priceCtrl,
                            keyboardType: TextInputType.number,
                            validator: (v) {
                              final p = double.tryParse((v ?? '').trim());
                              return (p == null || p < 0)
                                  ? 'Valid price'
                                  : null;
                            },
                            decoration: _sheetFieldDecoration('350'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Approx Time (min) *',
                            style: AppTypography.labelMd,
                          ),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: _timeCtrl,
                            keyboardType: TextInputType.number,
                            validator: (v) {
                              final t = int.tryParse((v ?? '').trim());
                              return (t == null || t <= 0)
                                  ? 'Valid mins'
                                  : null;
                            },
                            decoration: _sheetFieldDecoration('30'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (!isEditing) ...<Widget>[
                  const SizedBox(height: 12),
                  Text('Display Sequence', style: AppTypography.labelMd),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: _seqCtrl,
                    keyboardType: TextInputType.number,
                    decoration: _sheetFieldDecoration('10'),
                  ),
                ],
                const SizedBox(height: 8),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Service Active', style: AppTypography.labelMd),
                  subtitle: Text(
                    'Visible to customers scanning salon QR',
                    style: AppTypography.bodySm,
                  ),
                  value: _isActive,
                  activeTrackColor: AppColors.primaryContainer,
                  onChanged: (v) => setState(() => _isActive = v),
                ),
                const SizedBox(height: 10),
                Text('Select Icon', style: AppTypography.labelMd),
                const SizedBox(height: 8),
                SizedBox(
                  height: 42,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: widget.iconChoices.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final choice = widget.iconChoices[index];
                      final active = _selectedIcon == choice.key;
                      return ChoiceChip(
                        avatar: Icon(
                          choice.icon,
                          size: 16,
                          color: active ? Colors.white : AppColors.primary,
                        ),
                        label: Text(choice.label),
                        selected: active,
                        showCheckmark: false,
                        selectedColor: AppColors.primaryContainer,
                        backgroundColor: AppColors.surfaceLow,
                        labelStyle: AppTypography.labelSm.copyWith(
                          color: active
                              ? Colors.white
                              : AppColors.onSurfaceVariant,
                        ),
                        onSelected: (_) =>
                            setState(() => _selectedIcon = choice.key),
                      );
                    },
                  ),
                ),
                if (errorMessage != null) ...<Widget>[
                  const SizedBox(height: 12),
                  Text(
                    errorMessage,
                    style: AppTypography.bodySm.copyWith(color: AppColors.error),
                  ),
                ],
                const SizedBox(height: 20),
                PrimaryCtaButton(
                  label: isEditing ? 'Save Changes' : 'Create Service',
                  isLoading: _isSubmitting,
                  onPressed: _submit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
