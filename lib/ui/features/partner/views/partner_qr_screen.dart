import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../../core/di/providers.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/qr_poster_exporter.dart';
import '../../../../domain/models/partner_owner.dart';
import '../../../core/widgets/qkaro_app_bar.dart';
import '../../../core/widgets/qkaro_brand_logo.dart';
import '../../../core/widgets/responsive_frame.dart';

/// Partner screen generating a printable/shareable QKaro QR code poster for the
/// authenticated salon with its bottom Salon ID, Share Image, and Download actions.
class PartnerQrScreen extends ConsumerStatefulWidget {
  /// Creates the [PartnerQrScreen].
  const PartnerQrScreen({super.key});

  @override
  ConsumerState<PartnerQrScreen> createState() => _PartnerQrScreenState();
}

class _PartnerQrScreenState extends ConsumerState<PartnerQrScreen> {
  final GlobalKey _posterKey = GlobalKey();
  bool _isSharing = false;
  bool _isDownloading = false;

  /// Captures the [RepaintBoundary] QR poster as high-resolution PNG bytes.
  Future<Uint8List> _capturePosterPngBytes() {
    return QrPosterExporter.captureWidgetPng(_posterKey);
  }

  /// Generates a sanitized filename (`<salon_id>_qkaro_qr.png`).
  String _posterFileName(PartnerAccount owner) {
    final rawId =
        (owner.username.isNotEmpty ? owner.username : owner.salonName)
            .toLowerCase();
    final safeId = rawId.replaceAll(RegExp(r'[^a-z0-9_-]'), '_');
    return '${safeId.isEmpty ? 'salon' : safeId}_qkaro_qr.png';
  }

  Future<void> _copySalonId(String salonId) async {
    await Clipboard.setData(ClipboardData(text: salonId));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..removeCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text('Copied Salon ID: $salonId')),
      );
  }

  Future<void> _handleShare(PartnerAccount owner) async {
    if (_isSharing || _isDownloading) return;
    setState(() => _isSharing = true);
    try {
      final pngBytes = await _capturePosterPngBytes();
      final displayId = owner.username.isNotEmpty
          ? owner.username
          : owner.preferredRouteCode;
      await QrPosterExporter.sharePosterPng(
        bytes: pngBytes,
        fileName: _posterFileName(owner),
        subject: '${owner.salonName} • QKaro Walk-In QR',
        shareText:
            'Book your walk-in queue token at ${owner.salonName} on QKaro! '
            'Scan the attached QR code or search Salon ID: $displayId',
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..removeCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            backgroundColor: AppColors.error,
            content: Text('Unable to share QR image: $error'),
          ),
        );
    } finally {
      if (mounted) {
        setState(() => _isSharing = false);
      }
    }
  }

  Future<void> _handleDownload(PartnerAccount owner) async {
    if (_isSharing || _isDownloading) return;
    setState(() => _isDownloading = true);
    try {
      final pngBytes = await _capturePosterPngBytes();
      final statusMessage = await QrPosterExporter.downloadPosterPng(
        bytes: pngBytes,
        fileName: _posterFileName(owner),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..removeCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(statusMessage)));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..removeCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            backgroundColor: AppColors.error,
            content: Text('Unable to save QR image: $error'),
          ),
        );
    } finally {
      if (mounted) {
        setState(() => _isDownloading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final owner = ref.watch(activePartnerOwnerProvider);

    if (owner == null) {
      return const Scaffold(
        backgroundColor: AppColors.surface,
        body: Center(child: Text('No partner session active.')),
      );
    }

    final displaySalonId = owner.username.isNotEmpty
        ? owner.username
        : owner.preferredRouteCode;
    final qrPayload = Formatters.buildSalonQrPayload(
      profileId: owner.profileId,
      salonUserId: owner.username,
      salonName: owner.salonName,
    );

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: ResponsiveFrame(
        child: Scaffold(
          backgroundColor: AppColors.surface,
          appBar: const QKaroAppBar(
            title: 'Salon QR Code',
            showProfileIcon: false,
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                // Exportable / Printable Salon Counter QR Poster
                RepaintBoundary(
                  key: _posterKey,
                  child: _SalonQrPosterCard(
                    owner: owner,
                    displaySalonId: displaySalonId,
                    qrPayload: qrPayload,
                  ),
                ),
                const SizedBox(height: 16),
                // Quick Copy Salon ID bar
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceLowest,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.surfaceHigh),
                  ),
                  child: Row(
                    children: <Widget>[
                      const Icon(
                        Icons.badge_outlined,
                        size: 20,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'Salon ID',
                              style: AppTypography.labelSm.copyWith(
                                color: AppColors.onSurfaceVariant,
                              ),
                            ),
                            Text(
                              displaySalonId,
                              style: AppTypography.bodyLg.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () => _copySalonId(displaySalonId),
                        icon: const Icon(Icons.copy_rounded, size: 17),
                        label: const Text('Copy ID'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                // Primary Share & Download actions
                Row(
                  children: <Widget>[
                    Expanded(
                      child: SizedBox(
                        height: 52,
                        child: OutlinedButton.icon(
                          onPressed: (_isSharing || _isDownloading)
                              ? null
                              : () => _handleShare(owner),
                          style: OutlinedButton.styleFrom(
                            backgroundColor: AppColors.surfaceLowest,
                            foregroundColor: AppColors.primary,
                            side: const BorderSide(
                              color: AppColors.primary,
                              width: 1.4,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          icon: _isSharing
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.share_rounded, size: 20),
                          label: Text(
                            _isSharing ? 'Preparing...' : 'Share Image',
                            style: AppTypography.labelMd.copyWith(
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: SizedBox(
                        height: 52,
                        child: FilledButton.icon(
                          onPressed: (_isSharing || _isDownloading)
                              ? null
                              : () => _handleDownload(owner),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          icon: _isDownloading
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.download_rounded, size: 20),
                          label: Text(
                            _isDownloading ? 'Saving...' : 'Download QR',
                            style: AppTypography.labelMd.copyWith(
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'Print or share this QR standee so walk-in patrons can scan and book tokens in seconds.',
                  textAlign: TextAlign.center,
                  style: AppTypography.bodySm,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// High-contrast QKaro poster card captured into PNG for sharing and download.
class _SalonQrPosterCard extends StatelessWidget {
  const _SalonQrPosterCard({
    required this.owner,
    required this.displaySalonId,
    required this.qrPayload,
  });

  final PartnerAccount owner;
  final String displaySalonId;
  final String qrPayload;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.surfaceHigh),
        boxShadow: AppTheme.floatingShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // Branded Top Poster Header
          Container(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[
                  AppColors.primary,
                  AppColors.primaryContainer,
                ],
              ),
            ),
            child: Column(
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(9999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const QKaroBrandIcon(size: 18),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'QKARO • WALK-IN TOKEN COUNTER',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.labelSm.copyWith(
                            color: Colors.white,
                            letterSpacing: 0.7,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  owner.salonName,
                  textAlign: TextAlign.center,
                  style: AppTypography.headlineMd.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (owner.fullAddress.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 4),
                  Text(
                    owner.fullAddress,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodySm.copyWith(
                      color: Colors.white.withValues(alpha: 0.9),
                    ),
                  ),
                ],
              ],
            ),
          ),
          // QR Frame + Bottom Salon ID
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 22),
            child: Column(
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: AppColors.primaryFixed,
                      width: 2,
                    ),
                    boxShadow: const <BoxShadow>[
                      BoxShadow(
                        color: Color(0x14154638),
                        blurRadius: 18,
                        offset: Offset(0, 6),
                      ),
                    ],
                  ),
                  child: QrImageView(
                    data: qrPayload,
                    version: QrVersions.auto,
                    size: 210,
                    backgroundColor: Colors.white,
                    gapless: true,
                    eyeStyle: const QrEyeStyle(
                      eyeShape: QrEyeShape.square,
                      color: Color(0xFF0F172A),
                    ),
                    dataModuleStyle: const QrDataModuleStyle(
                      dataModuleShape: QrDataModuleShape.square,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                // Prominent Bottom Salon ID Card inside the poster
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primarySoftTint,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppColors.primaryFixed,
                    ),
                  ),
                  child: Column(
                    children: <Widget>[
                      Text(
                        'SALON ID',
                        style: AppTypography.labelSm.copyWith(
                          color: AppColors.primary,
                          letterSpacing: 1.1,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        displaySalonId,
                        textAlign: TextAlign.center,
                        style: AppTypography.headlineSm.copyWith(
                          color: AppColors.onSurface,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Scan with the QKaro App to view live queue & book your token',
                  textAlign: TextAlign.center,
                  style: AppTypography.bodySm.copyWith(
                    color: AppColors.onSurfaceVariant,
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
