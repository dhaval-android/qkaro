import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/validators.dart';
import '../../../../domain/models/salon.dart';
import '../../../core/widgets/primary_cta_button.dart';
import '../../../core/widgets/qkaro_app_bar.dart';
import '../../../core/widgets/qkaro_brand_logo.dart';
import '../../../core/widgets/responsive_frame.dart';
import '../../../core/widgets/status_badge.dart';
import '../view_models/scan_qr_view_model.dart';

/// Screen allowing walk-in patrons to scan a salon QR code or enter a sequence ID.
class ScanQrScreen extends ConsumerStatefulWidget {
  /// Creates the [ScanQrScreen].
  const ScanQrScreen({super.key});

  @override
  ConsumerState<ScanQrScreen> createState() => _ScanQrScreenState();
}

class _ScanQrScreenState extends ConsumerState<ScanQrScreen>
    with SingleTickerProviderStateMixin {
  final TextEditingController _codeController = TextEditingController();
  final ImagePicker _imagePicker = ImagePicker();
  late final AnimationController _laserController;
  MobileScannerController? _scannerController;

  bool _scannerInitialized = false;
  bool _hasValidationError = false;

  @override
  void initState() {
    super.initState();
    _laserController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);
    _initCameraController();
  }

  /// Lazily creates [MobileScannerController] on supported platforms.
  void _initCameraController() {
    try {
      _scannerController = MobileScannerController(
        detectionSpeed: DetectionSpeed.noDuplicates,
        facing: CameraFacing.back,
      );
      _scannerInitialized = true;
    } catch (_) {
      _scannerInitialized = false;
    }
  }

  @override
  void dispose() {
    _laserController.dispose();
    _codeController.dispose();
    _scannerController?.dispose();
    super.dispose();
  }

  /// Handles QR barcode callbacks from [MobileScanner].
  Future<void> _onBarcodeDetected(BarcodeCapture capture) async {
    final rawPayload = capture.barcodes
        .map((barcode) => barcode.rawValue)
        .whereType<String>()
        .firstOrNull;
    if (rawPayload == null || rawPayload.trim().isEmpty) return;

    final parsed = Formatters.parseQrPayload(rawPayload);
    final normalized = Formatters.normalizeSalonCode(rawPayload);
    _codeController.text = normalized;
    await _proceedWithCode(rawPayload, salonName: parsed.name);
  }

  /// Toggles camera torch when supported and updates ViewModel flash indicator.
  Future<void> _handleToggleFlash() async {
    ref.read(scanQrViewModelProvider.notifier).toggleTorch();
    try {
      await _scannerController?.toggleTorch();
    } catch (_) {
      // Ignore torch errors on simulators or browsers without hardware flash.
    }
  }

  /// Picks an image from the gallery and scans it for a salon QR code.
  Future<void> _handlePickFromGallery() async {
    try {
      final file = await _imagePicker.pickImage(source: ImageSource.gallery);
      if (file == null || !mounted) return;

      if (!kIsWeb && _scannerController != null) {
        final capture = await _scannerController!.analyzeImage(file.path);
        final rawCode = capture?.barcodes.firstOrNull?.rawValue;
        if (rawCode != null && rawCode.trim().isNotEmpty) {
          final parsed = Formatters.parseQrPayload(rawCode);
          _codeController.text = Formatters.normalizeSalonCode(rawCode);
          await _proceedWithCode(rawCode, salonName: parsed.name);
          return;
        }
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not detect a QR code in that image. Try entering the Salon ID manually.',
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Gallery scanning is unavailable on this device.'),
        ),
      );
    }
  }

  /// Pastes a salon code from the system clipboard into the manual input field.
  Future<void> _handlePasteCode() async {
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      final text = data?.text?.trim();
      if (text != null && text.isNotEmpty) {
        _codeController.text = Formatters.normalizeSalonCode(text);
        setState(() => _hasValidationError = false);
        ref.read(scanQrViewModelProvider.notifier).clearError();
        return;
      }
    } catch (_) {
      // Clipboard read may be blocked by browser permissions.
    }

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Clipboard is empty. Tap the search box to find a salon.'),
      ),
    );
  }

  /// Validates [rawCode], calls `/api/qkaro/salon/about/us`, persists locally,
  /// and replaces the route stack with Salon Detail Home.
  Future<void> _proceedWithCode(
    String rawCode, {
    String salonName = '',
    int? profileId,
    String salonUserId = '',
  }) async {
    if (profileId == null && salonUserId.trim().isEmpty) {
      final validationError = Validators.salonCode(rawCode);
      if (validationError != null) {
        setState(() => _hasValidationError = true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(validationError)),
        );
        return;
      }
    }

    setState(() => _hasValidationError = false);
    final salon = await ref
        .read(scanQrViewModelProvider.notifier)
        .resolveSalonCode(
          rawCode,
          salonName: salonName,
          profileId: profileId,
          salonUserId: salonUserId,
        );

    if (!mounted) return;
    if (salon != null) {
      context.goNamed(
        AppRoutes.salonDetailName,
        pathParameters: <String, String>{'salonCode': salon.preferredRouteCode},
      );
    }
  }

  /// Opens the interactive Salon Search modal bottom sheet.
  Future<void> _openSalonSearchSheet() async {
    ref.read(scanQrViewModelProvider.notifier).clearError();
    final selected = await showModalBottomSheet<SalonSearchResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surfaceLowest,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _SalonSearchBottomSheet(
        initialQuery: _codeController.text.trim(),
      ),
    );
    if (!mounted || selected == null) return;

    _codeController.text = selected.preferredLookup;
    await _proceedWithCode(
      selected.preferredLookup,
      salonName: selected.name,
      profileId: selected.profileId > 0 ? selected.profileId : null,
      salonUserId: selected.salonUserId,
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(scanQrViewModelProvider);

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: ResponsiveFrame(
        child: Scaffold(
          backgroundColor: AppColors.surface,
          appBar: QKaroAppBar(
            title: 'Book Token',
            showProfileIcon: false,
            onBack: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.goNamed(AppRoutes.welcomeName);
              }
            },
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _ScannerCard(
                  isTorchEnabled: state.isTorchEnabled,
                  scannerController:
                      _scannerInitialized ? _scannerController : null,
                  laserAnimation: _laserController,
                  onToggleFlash: _handleToggleFlash,
                  onPickFromGallery: _handlePickFromGallery,
                  onBarcodeDetected: _onBarcodeDetected,
                ),
                const SizedBox(height: 24),
                Row(
                  children: <Widget>[
                    const Expanded(
                      child: Divider(color: AppColors.surfaceHighest, height: 1),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Text(
                        'OR SEARCH MANUALLY',
                        style: AppTypography.labelSm.copyWith(
                          color: AppColors.outline,
                          letterSpacing: 1.0,
                        ),
                      ),
                    ),
                    const Expanded(
                      child: Divider(color: AppColors.surfaceHighest, height: 1),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(
                    'Search Salon',
                    style: AppTypography.labelMd,
                  ),
                ),
                const SizedBox(height: 8),
                _ManualCodeField(
                  controller: _codeController,
                  hasError: _hasValidationError || state.errorMessage != null,
                  onTap: _openSalonSearchSheet,
                  onPasteTap: _handlePasteCode,
                ),
                if (state.errorMessage != null) ...<Widget>[
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Text(
                      state.errorMessage!,
                      style: AppTypography.bodySm.copyWith(
                        color: AppColors.error,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 22),
                PrimaryCtaButton(
                  label: 'Proceed to Salon',
                  trailingIcon: Icons.arrow_forward_rounded,
                  isLoading: state.isSubmitting,
                  loadingLabel: 'Locating Salon...',
                  onPressed: () => _proceedWithCode(_codeController.text),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    const Icon(
                      Icons.lock_outline_rounded,
                      size: 14,
                      color: AppColors.outline,
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        'No sign-up or login required to take a token',
                        style: AppTypography.bodySm.copyWith(
                          color: AppColors.outline,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                const Center(
                  child: Opacity(
                    opacity: 0.9,
                    child: QKaroBrandWordmark(height: 22),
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

/// Elevated QR viewfinder card with flash/gallery controls and animated reticle.
class _ScannerCard extends StatelessWidget {
  const _ScannerCard({
    required this.isTorchEnabled,
    required this.scannerController,
    required this.laserAnimation,
    required this.onToggleFlash,
    required this.onPickFromGallery,
    required this.onBarcodeDetected,
  });

  final bool isTorchEnabled;
  final MobileScannerController? scannerController;
  final Animation<double> laserAnimation;
  final VoidCallback onToggleFlash;
  final VoidCallback onPickFromGallery;
  final Future<void> Function(BarcodeCapture) onBarcodeDetected;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceLowest,
        borderRadius: BorderRadius.circular(AppConstants.radiusLg),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Text('Scan Salon QR', style: AppTypography.headlineSm),
              Row(
                children: <Widget>[
                  _ScannerIconButton(
                    icon: isTorchEnabled
                        ? Icons.flash_on_rounded
                        : Icons.bolt_rounded,
                    tooltip: 'Toggle Flashlight',
                    isActive: isTorchEnabled,
                    onTap: onToggleFlash,
                  ),
                  const SizedBox(width: 8),
                  _ScannerIconButton(
                    icon: Icons.photo_library_outlined,
                    tooltip: 'Upload QR from Gallery',
                    onTap: onPickFromGallery,
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Point your camera at the desk standee or mirror sticker to instantly fetch live wait times.',
            style: AppTypography.bodySm,
          ),
          const SizedBox(height: 16),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 280),
              child: AspectRatio(
                aspectRatio: 1,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(28),
                  child: Stack(
                    fit: StackFit.expand,
                    children: <Widget>[
                      _SimulatedDotViewfinder(),
                      if (scannerController != null)
                        MobileScanner(
                          controller: scannerController!,
                          onDetect: onBarcodeDetected,
                          errorBuilder: (context, error) =>
                              _SimulatedDotViewfinder(),
                        ),
                      Center(
                        child: SizedBox(
                          width: 192,
                          height: 192,
                          child: Stack(
                            children: <Widget>[
                              CustomPaint(
                                size: const Size(192, 192),
                                painter: _ReticleCornersPainter(),
                              ),
                              AnimatedBuilder(
                                animation: laserAnimation,
                                builder: (context, _) {
                                  return Positioned(
                                    top: 14 + (laserAnimation.value * 160),
                                    left: 8,
                                    right: 8,
                                    child: Container(
                                      height: 2.5,
                                      decoration: const BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: <Color>[
                                            Colors.transparent,
                                            AppColors.primaryContainer,
                                            Colors.transparent,
                                          ],
                                        ),
                                        boxShadow: <BoxShadow>[
                                          BoxShadow(
                                            color: AppColors.primaryContainer,
                                            blurRadius: 12,
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                              Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    Icon(
                                      Icons.qr_code_2_rounded,
                                      size: 64,
                                      color: Colors.white.withValues(alpha: 0.42),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'ALIGN QR CODE',
                                      style: AppTypography.labelSm.copyWith(
                                        color:
                                            Colors.white.withValues(alpha: 0.65),
                                        letterSpacing: 1.2,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Positioned(
                        bottom: 12,
                        left: 0,
                        right: 0,
                        child: Center(
                          child: StatusBadge(
                            label: 'Scanner Active',
                            backgroundColor:
                                AppColors.onSurface.withValues(alpha: 0.72),
                            textColor: Colors.white,
                            dotColor: const Color(0xFF6FFBBE),
                            pulsing: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.surfaceLow,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: <Widget>[
                const Icon(
                  Icons.lightbulb_outline_rounded,
                  size: 18,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Having trouble scanning? Enter the salon ID code below.',
                    style: AppTypography.bodySm,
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

/// Circular action icon button inside the scanner header (Flash / Gallery).
class _ScannerIconButton extends StatelessWidget {
  const _ScannerIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.isActive = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(9999),
        onTap: onTap,
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: isActive
                ? AppColors.primaryContainer
                : AppColors.surfaceContainer,
            shape: BoxShape.circle,
          ),
          child: Icon(
            icon,
            size: 19,
            color: isActive ? Colors.white : AppColors.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

/// Dark dotted background rendered behind the QR reticle when camera is inactive.
class _SimulatedDotViewfinder extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.bottomLeft,
          end: Alignment.topRight,
          colors: <Color>[
            Color(0xFF191B24),
            Color(0xFF333849),
            Color(0xFF191B24),
          ],
        ),
      ),
      child: CustomPaint(painter: _DotGridPainter()),
    );
  }
}

/// Paints a subtle dot matrix grid matching the scanner viewfinder mockup.
class _DotGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.white.withValues(alpha: 0.16);
    const step = 16.0;
    for (double x = 8; x < size.width; x += step) {
      for (double y = 8; y < size.height; y += step) {
        canvas.drawCircle(Offset(x, y), 1.1, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Paints four electric-blue rounded corner brackets for the QR target reticle.
class _ReticleCornersPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.primaryContainer
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;

    const arm = 26.0;
    const r = 12.0;
    final w = size.width;
    final h = size.height;

    canvas.drawPath(
      Path()
        ..moveTo(0, arm)
        ..lineTo(0, r)
        ..quadraticBezierTo(0, 0, r, 0)
        ..lineTo(arm, 0),
      paint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(w - arm, 0)
        ..lineTo(w - r, 0)
        ..quadraticBezierTo(w, 0, w, r)
        ..lineTo(w, arm),
      paint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(0, h - arm)
        ..lineTo(0, h - r)
        ..quadraticBezierTo(0, h, r, h)
        ..lineTo(arm, h),
      paint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(w - arm, h)
        ..lineTo(w - r, h)
        ..quadraticBezierTo(w, h, w, h - r)
        ..lineTo(w, h - arm),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Pill-shaped salon search trigger field with integrated Paste button.
class _ManualCodeField extends StatelessWidget {
  const _ManualCodeField({
    required this.controller,
    required this.hasError,
    required this.onTap,
    required this.onPasteTap,
  });

  final TextEditingController controller;
  final bool hasError;
  final VoidCallback onTap;
  final VoidCallback onPasteTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 54,
      decoration: BoxDecoration(
        color: AppColors.surfaceLowest,
        borderRadius: BorderRadius.circular(9999),
        border: Border.all(
          color: hasError ? AppColors.error : AppColors.surfaceHighest,
          width: hasError ? 1.8 : 1.0,
        ),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x080F172A),
            blurRadius: 10,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: <Widget>[
          const SizedBox(width: 16),
          const Icon(
            Icons.search_rounded,
            color: AppColors.primary,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: controller,
              readOnly: true,
              onTap: onTap,
              style: AppTypography.bodyLg,
              decoration: InputDecoration(
                border: InputBorder.none,
                hintText: 'Search salon by id, or name, or city',
                hintStyle: AppTypography.bodyMd.copyWith(
                  color: AppColors.outlineVariant,
                ),
                isDense: true,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: TextButton(
              onPressed: onPasteTap,
              style: TextButton.styleFrom(
                backgroundColor: AppColors.surfaceLow,
                foregroundColor: AppColors.primary,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                shape: const StadiumBorder(),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                'Paste',
                style: AppTypography.labelSm.copyWith(color: AppColors.primary),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Modal bottom sheet allowing customers to search salons by ID, name, or city
/// via `/api/qkaro/salon/search` and select one to open its detail & booking flow.
class _SalonSearchBottomSheet extends ConsumerStatefulWidget {
  const _SalonSearchBottomSheet({this.initialQuery = ''});

  final String initialQuery;

  @override
  ConsumerState<_SalonSearchBottomSheet> createState() =>
      _SalonSearchBottomSheetState();
}

class _SalonSearchBottomSheetState
    extends ConsumerState<_SalonSearchBottomSheet> {
  static const int _pageSize = 10;

  late final TextEditingController _searchController;
  late final ScrollController _scrollController;
  Timer? _debounce;
  bool _isLoading = false;
  bool _isLoadingMore = false;
  bool _hasSearched = false;
  bool _hasMore = false;
  int _currentPage = 1;
  int _searchRequestId = 0;
  String? _errorMessage;
  List<SalonSearchResult> _results = const <SalonSearchResult>[];

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(text: widget.initialQuery);
    _scrollController = ScrollController()..addListener(_handleScroll);
    if (widget.initialQuery.trim().isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _runSearch(widget.initialQuery);
      });
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _scrollController
      ..removeListener(_handleScroll)
      ..dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _handleScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 120) {
      _loadMore();
    }
  }

  void _onQueryChanged(String value) {
    setState(() {});
    _debounce?.cancel();
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      setState(() {
        _hasSearched = false;
        _isLoading = false;
        _errorMessage = null;
        _results = const <SalonSearchResult>[];
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 350), () {
      _runSearch(trimmed);
    });
  }

  Future<void> _runSearch(String rawQuery) async {
    _debounce?.cancel();
    final requestId = ++_searchRequestId;
    final query = rawQuery.trim();
    if (query.isEmpty) {
      setState(() {
        _isLoading = false;
        _isLoadingMore = false;
        _hasSearched = false;
        _hasMore = false;
        _currentPage = 1;
        _errorMessage = null;
        _results = const <SalonSearchResult>[];
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _isLoadingMore = false;
      _hasMore = false;
      _currentPage = 1;
      _errorMessage = null;
    });

    final result = await ref
        .read(scanQrViewModelProvider.notifier)
        .searchSalons(query, page: 1, limit: _pageSize);
    if (!mounted || requestId != _searchRequestId) return;

    result.when(
      onSuccess: (items) {
        setState(() {
          _isLoading = false;
          _hasSearched = true;
          _currentPage = 1;
          _results = items;
          _hasMore = items.length >= _pageSize;
        });
      },
      onFailure: (error) {
        setState(() {
          _isLoading = false;
          _hasSearched = true;
          _hasMore = false;
          _errorMessage = error.message;
          _results = const <SalonSearchResult>[];
        });
      },
    );
  }

  Future<void> _loadMore() async {
    final query = _searchController.text.trim();
    if (_isLoading || _isLoadingMore || !_hasMore || query.isEmpty) {
      return;
    }

    final requestId = _searchRequestId;
    final nextPage = _currentPage + 1;
    setState(() {
      _isLoadingMore = true;
    });

    final result = await ref
        .read(scanQrViewModelProvider.notifier)
        .searchSalons(query, page: nextPage, limit: _pageSize);
    if (!mounted || requestId != _searchRequestId) return;

    result.when(
      onSuccess: (items) {
        final seen = _results
            .map((e) => '${e.profileId}_${e.salonUserId}_${e.name}')
            .toSet();
        final newItems = items.where((item) {
          final key = '${item.profileId}_${item.salonUserId}_${item.name}';
          return seen.add(key);
        }).toList();

        setState(() {
          _isLoadingMore = false;
          _currentPage = nextPage;
          _results = <SalonSearchResult>[..._results, ...newItems];
          _hasMore = items.length >= _pageSize && newItems.isNotEmpty;
        });
      },
      onFailure: (error) {
        setState(() {
          _isLoadingMore = false;
        });
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(content: Text(error.message)),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final bottomInset = media.viewInsets.bottom;
    final availableHeight = math.max(280.0, media.size.height - bottomInset - 24);
    final fixedSheetHeight = math.min(media.size.height * 0.78, availableHeight);

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SizedBox(
        height: fixedSheetHeight,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const SizedBox(height: 10),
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
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 6),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text('Find a Salon', style: AppTypography.headlineMd),
                        const SizedBox(height: 2),
                        Text(
                          'Search salon by ID, name, or city',
                          style: AppTypography.bodySm,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Container(
                height: 52,
                decoration: BoxDecoration(
                  color: AppColors.surfaceLow,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.surfaceHighest),
                ),
                child: Row(
                  children: <Widget>[
                    const SizedBox(width: 12),
                    const Icon(
                      Icons.search_rounded,
                      color: AppColors.primary,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        autofocus: true,
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(
                          border: InputBorder.none,
                          hintText: 'Search salon by id, or name, or city',
                          hintStyle: AppTypography.bodyMd.copyWith(
                            color: AppColors.outlineVariant,
                          ),
                          isDense: true,
                        ),
                        onChanged: _onQueryChanged,
                        onSubmitted: _runSearch,
                      ),
                    ),
                    if (_searchController.text.isNotEmpty)
                      IconButton(
                        icon: const Icon(Icons.clear_rounded, size: 18),
                        tooltip: 'Clear search',
                        onPressed: () {
                          _searchController.clear();
                          _onQueryChanged('');
                        },
                      ),
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: FilledButton(
                        onPressed: _isLoading
                            ? null
                            : () => _runSearch(_searchController.text),
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          minimumSize: Size.zero,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: const Text('Search'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(),
                    )
                  : _errorMessage != null
                      ? Padding(
                          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                          child: Center(
                            child: Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: AppColors.error.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                _errorMessage!,
                                style: AppTypography.bodyMd.copyWith(
                                  color: AppColors.error,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ),
                        )
                      : !_hasSearched
                          ? Padding(
                              padding: const EdgeInsets.fromLTRB(
                                20,
                                8,
                                20,
                                28,
                              ),
                              child: Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    const Icon(
                                      Icons.store_mall_directory_outlined,
                                      size: 38,
                                      color: AppColors.outline,
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      'Enter a Salon User ID, Salon Name, or City to view matching salons.',
                                      textAlign: TextAlign.center,
                                      style: AppTypography.bodyMd.copyWith(
                                        color: AppColors.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : _results.isEmpty
                              ? Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    20,
                                    12,
                                    20,
                                    28,
                                  ),
                                  child: Center(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: <Widget>[
                                        const Icon(
                                          Icons.search_off_rounded,
                                          size: 38,
                                          color: AppColors.outline,
                                        ),
                                        const SizedBox(height: 10),
                                        Text(
                                          'No salons matched "${_searchController.text.trim()}".',
                                          textAlign: TextAlign.center,
                                          style: AppTypography.bodyLg.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          'Try another Salon ID, name, or city.',
                                          textAlign: TextAlign.center,
                                          style: AppTypography.bodySm,
                                        ),
                                      ],
                                    ),
                                  ),
                                )
                              : ListView.separated(
                                  controller: _scrollController,
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    0,
                                    16,
                                    20,
                                  ),
                                  itemCount:
                                      _results.length + (_hasMore ? 1 : 0),
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(height: 10),
                                  itemBuilder: (context, index) {
                                    if (index >= _results.length) {
                                      return Center(
                                        child: OutlinedButton(
                                          onPressed:
                                              _isLoadingMore ? null : _loadMore,
                                          child: _isLoadingMore
                                              ? const SizedBox(
                                                  width: 18,
                                                  height: 18,
                                                  child:
                                                      CircularProgressIndicator(
                                                    strokeWidth: 2,
                                                  ),
                                                )
                                              : const Text('Load More'),
                                        ),
                                      );
                                    }
                                    final item = _results[index];
                                    return Material(
                                      color: AppColors.surfaceLow,
                                      borderRadius: BorderRadius.circular(14),
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(14),
                                        onTap: () =>
                                            Navigator.of(context).pop(item),
                                        child: Padding(
                                          padding: const EdgeInsets.all(14),
                                          child: Row(
                                            children: <Widget>[
                                              Container(
                                                width: 44,
                                                height: 44,
                                                decoration: BoxDecoration(
                                                  color:
                                                      AppColors.primarySoftTint,
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                ),
                                                child: const Icon(
                                                  Icons.storefront_rounded,
                                                  color: AppColors.primary,
                                                ),
                                              ),
                                              const SizedBox(width: 12),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: <Widget>[
                                                    Text(
                                                      item.name,
                                                      style: AppTypography
                                                          .bodyLg
                                                          .copyWith(
                                                            fontWeight:
                                                                FontWeight.w700,
                                                          ),
                                                    ),
                                                    const SizedBox(height: 2),
                                                    Text(
                                                      item.city.isNotEmpty
                                                          ? '${item.tagline} • ${item.city}'
                                                          : item.tagline,
                                                      style:
                                                          AppTypography.bodySm,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                    ),
                                                    if (item.displayCode
                                                        .isNotEmpty) ...<Widget>[
                                                      const SizedBox(height: 4),
                                                      Text(
                                                        item.displayCode,
                                                        style: AppTypography
                                                            .labelSm
                                                            .copyWith(
                                                          color:
                                                              AppColors.primary,
                                                        ),
                                                      ),
                                                    ],
                                                  ],
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              const Icon(
                                                Icons.arrow_forward_ios_rounded,
                                                size: 16,
                                                color: AppColors.primary,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
            ),
          ],
        ),
      ),
    );
  }
}
