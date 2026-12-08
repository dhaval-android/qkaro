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
import '../../../../core/utils/qr_poster_exporter.dart';
import '../../../../domain/models/customer_details.dart';
import '../../../../domain/models/salon.dart';
import '../../../../domain/models/token_booking.dart';
import '../../../core/widgets/primary_cta_button.dart';
import '../../../core/widgets/qkaro_app_bar.dart';
import '../../../core/widgets/responsive_frame.dart';

/// Token booking confirmation slip ("On Token Book Status") screen.
class TokenConfirmationScreen extends ConsumerStatefulWidget {
  /// Creates the [TokenConfirmationScreen] for [tokenId].
  const TokenConfirmationScreen({super.key, required this.tokenId});

  /// Confirmed `queu_id` string from route path.
  final String tokenId;

  @override
  ConsumerState<TokenConfirmationScreen> createState() =>
      _TokenConfirmationScreenState();
}

class _TokenConfirmationScreenState
    extends ConsumerState<TokenConfirmationScreen> {
  final GlobalKey _slipBoundaryKey = GlobalKey();
  bool _isExportingImage = false;

  String _slipSummaryText(TokenBooking booking) {
    final buffer = StringBuffer()
      ..writeln('${booking.salonName} - Token Slip')
      ..writeln('Token: #${booking.queuNumber}')
      ..writeln('Visitor: ${booking.customer.fullName}')
      ..writeln('Contact: ${booking.customer.mobileNumber}')
      ..writeln('Salon Desk: ${booking.profileName}')
      ..writeln('Time: ${booking.bookedDateDisplay}')
      ..writeln(
        booking.expectedDuration.isNotEmpty
            ? 'Expected Duration: ${booking.expectedDuration}'
            : '',
      )
      ..writeln('Location: ${booking.salonLocation}');
    return buffer.toString().replaceAll('\n\n', '\n');
  }

  /// Generates a PNG image of the Token Slip and opens the Share sheet
  /// (used for both Print Token Ticket and Share on WhatsApp).
  Future<void> _generateAndShareTokenImage(
    TokenBooking booking, {
    required String subject,
    required String fallbackMessage,
  }) async {
    if (_isExportingImage) return;
    setState(() => _isExportingImage = true);
    try {
      final pngBytes = await QrPosterExporter.captureWidgetPng(
        _slipBoundaryKey,
      );
      final safeSalon = booking.salonName
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9_-]'), '_');
      final fileName =
          'qkaro_token_${booking.queuNumber}_${safeSalon.isEmpty ? 'slip' : safeSalon}.png';
      try {
        await QrPosterExporter.sharePosterPng(
          bytes: pngBytes,
          fileName: fileName,
          subject: subject,
          shareText: _slipSummaryText(booking),
        );
      } catch (_) {
        // Fallback when native share sheet is unavailable (e.g., desktop/tests).
        final savedNote = await QrPosterExporter.downloadPosterPng(
          bytes: pngBytes,
          fileName: fileName,
        );
        await Clipboard.setData(
          ClipboardData(text: _slipSummaryText(booking)),
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$fallbackMessage ($savedNote)')),
        );
      }
    } catch (error) {
      await Clipboard.setData(
        ClipboardData(text: _slipSummaryText(booking)),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Unable to render slip image ($error). Summary copied instead.',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isExportingImage = false);
      }
    }
  }

  /// Resolves the active [TokenBooking] from Riverpod state or returns a safe fallback.
  TokenBooking _resolveBooking(WidgetRef ref) {
    final active = ref.read(activeTokenBookingProvider);
    if (active != null) return active;

    final salon = ref.read(activeSalonProvider);
    return TokenBooking(
      queuId: int.tryParse(widget.tokenId) ?? 38,
      queuNumber: '001',
      profileId: salon?.profileId ?? 2,
      profileName: salon?.name ?? 'Maruti Salon',
      salonName: salon?.name ?? 'Maruti Salon',
      salonTagline: salon?.tagline ?? 'Welcome to Salon',
      salonLocation:
          salon?.address ?? 'A-203, New IOC Road, Orange Mall, Chandkheda',
      emergencyContact: salon?.emergencyPhone ?? '+91 8200282067',
      customer: const CustomerDetails(
        fullName: 'Rahul Sharma',
        mobileNumber: '9876543210',
        gender: Gender.male,
        age: 28,
      ),
      bookedDateDisplay: '09:35 AM',
      paymentStatus: 'paid',
      totalPaidAmount: salon?.totalAmount ?? 12.0,
      paymentReference: 'pay_test123456',
    );
  }

  void _navigateToHome(Salon? activeSalon) {
    final code = activeSalon?.preferredRouteCode ?? '';
    if (code.isEmpty) {
      context.goNamed(AppRoutes.welcomeName);
    } else {
      context.goNamed(
        AppRoutes.salonDetailName,
        pathParameters: <String, String>{'salonCode': code},
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(activeTokenBookingProvider);
    final booking = _resolveBooking(ref);
    final activeSalon = ref.watch(activeSalonProvider);
    final feeText = Formatters.inr(booking.totalPaidAmount, showDecimals: true);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _navigateToHome(activeSalon);
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.surface,
        body: ResponsiveFrame(
          child: Scaffold(
            backgroundColor: AppColors.surface,
            appBar: QKaroAppBar(
              title: 'Book Token',
              onBack: () => _navigateToHome(activeSalon),
            ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                RepaintBoundary(
                  key: _slipBoundaryKey,
                  child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.surfaceLowest,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.surfaceContainer),
                    boxShadow: AppTheme.cardShadow,
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: <Widget>[
                      Container(
                        color: AppColors.slipHeaderNavy,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        child: Row(
                          children: <Widget>[
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.storefront_outlined,
                                color: AppColors.primaryFixed,
                                size: 24,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    booking.salonName,
                                    style: AppTypography.headlineSm.copyWith(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    booking.salonTagline,
                                    style: AppTypography.bodySm.copyWith(
                                      color: const Color(0xFFCBD5E1),
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.slipBadgeRose,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                'OPD TOKEN SLIP',
                                style: AppTypography.labelSm.copyWith(
                                  color: Colors.white,
                                  fontSize: 10,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: <Widget>[
                            CustomPaint(
                              painter: _DashedBorderPainter(
                                color: AppColors.primaryContainer
                                    .withValues(alpha: 0.45),
                                radius: 12,
                              ),
                              child: Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 20,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.primarySoftTint,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Column(
                                  children: <Widget>[
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: <Widget>[
                                        const Icon(
                                          Icons.confirmation_number_outlined,
                                          size: 18,
                                          color: AppColors.primary,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          'YOUR TOKEN NUMBER',
                                          style: AppTypography.labelSm.copyWith(
                                            color: AppColors.primary,
                                            letterSpacing: 1.0,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      booking.queuNumber,
                                      style: AppTypography.tokenDisplay.copyWith(
                                        fontSize: 50,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: <Widget>[
                                        Text(
                                          'Status: ',
                                          style: AppTypography.bodyMd,
                                        ),
                                        Container(
                                          width: 8,
                                          height: 8,
                                          decoration: const BoxDecoration(
                                            color: AppColors.warningAmber,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                        const SizedBox(width: 5),
                                        Text(
                                          booking.status.label,
                                          style: AppTypography.labelMd.copyWith(
                                            color: AppColors.warningAmberText,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.liveSubtle,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: AppColors.liveBorder),
                              ),
                              child: Row(
                                children: <Widget>[
                                  const Icon(
                                    Icons.check_circle_outline_rounded,
                                    color: AppColors.secondary,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      'Advance Payment Verified: $feeText (Ref: ${booking.paymentReference})',
                                      style: AppTypography.labelSm.copyWith(
                                        color: AppColors.secondary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceLow,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: AppColors.surfaceHigh),
                              ),
                              child: Column(
                                children: <Widget>[
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Expanded(
                                        child: _SlipInfoCell(
                                          icon: Icons.person_outline_rounded,
                                          label: 'VISITOR NAME',
                                          value: booking.customer.fullName,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: _SlipInfoCell(
                                          icon: Icons.call_outlined,
                                          label: 'CONTACT / AGE',
                                          value:
                                              '${booking.customer.mobileNumber} (${booking.customer.age} Yrs)',
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 14),
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Expanded(
                                        child: _SlipInfoCell(
                                          icon: Icons.badge_outlined,
                                          label: 'DEPARTMENT / PURPOSE',
                                          value: booking.profileName,
                                          valueColor: const Color(0xFF832600),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: _SlipInfoCell(
                                          icon: Icons.calendar_today_outlined,
                                          label: 'DATE & TIME',
                                          value: booking.bookedDateDisplay
                                                  .isNotEmpty
                                              ? booking.bookedDateDisplay
                                              : booking.expectedDuration,
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (booking
                                      .expectedDuration.isNotEmpty) ...<Widget>[
                                    const SizedBox(height: 14),
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Expanded(
                                          child: _SlipInfoCell(
                                            icon: Icons.schedule_rounded,
                                            label: 'EXPECTED DURATION',
                                            value: booking.expectedDuration,
                                            valueColor: AppColors.primary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            _SlipAddressCard(
                              icon: Icons.location_on_outlined,
                              accentColor: AppColors.tertiary,
                              title: 'SALON LOCATION',
                              body: booking.salonLocation,
                            ),
                            const SizedBox(height: 10),
                            _SlipAddressCard(
                              icon: Icons.call_outlined,
                              accentColor: AppColors.secondary,
                              title: 'EMERGENCY CONTACT',
                              body: booking.emergencyContact,
                            ),
                            const SizedBox(height: 14),
                            const Divider(
                              height: 1,
                              color: AppColors.surfaceHighest,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Please present this Token Slip at the consultation counter when your number is called.',
                              textAlign: TextAlign.center,
                              style: AppTypography.labelSm.copyWith(
                                color: AppColors.onSurface,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Thank you for visiting! Powered by QKaro Queue Management',
                              textAlign: TextAlign.center,
                              style: AppTypography.bodySm.copyWith(fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 48,
                  child: FilledButton.icon(
                    onPressed: _isExportingImage
                        ? null
                        : () => _generateAndShareTokenImage(
                              booking,
                              subject:
                                  '${booking.salonName} • Token #${booking.queuNumber}',
                              fallbackMessage:
                                  'Token slip #${booking.queuNumber} image ready!',
                            ),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.printPlum,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: _isExportingImage
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.print_outlined, size: 20),
                    label: Text(
                      _isExportingImage
                          ? 'Generating Slip Image...'
                          : 'Print / Share Token Slip',
                      style: AppTypography.labelMd.copyWith(
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                PrimaryCtaButton(
                  label: 'Track Live Token Queue',
                  leadingIcon: Icons.radar_rounded,
                  borderRadius: 14,
                  onPressed: () => context.pushNamed(
                    AppRoutes.liveTokenStatusName,
                    pathParameters: <String, String>{
                      'tokenId': booking.tokenRouteId,
                    },
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 46,
                  child: FilledButton.icon(
                    onPressed: _isExportingImage
                        ? null
                        : () => _generateAndShareTokenImage(
                              booking,
                              subject:
                                  '${booking.salonName} • Token #${booking.queuNumber}',
                              fallbackMessage:
                                  'WhatsApp token slip image ready!',
                            ),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.surfaceContainer,
                      foregroundColor: AppColors.primary,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.share_outlined, size: 18),
                    label: Text(
                      'Share Token on WhatsApp',
                      style: AppTypography.labelMd.copyWith(
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: () => _navigateToHome(activeSalon),
                  icon: const Icon(Icons.arrow_back_rounded, size: 16),
                  label: const Text('Back to Salon Home'),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
    );
  }
}

/// Paints a dashed rounded border around the confirmation token number box.
class _DashedBorderPainter extends CustomPainter {
  _DashedBorderPainter({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;

    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    final path = Path()..addRRect(rrect);

    const dashWidth = 6.0;
    const dashSpace = 4.0;
    for (final metric in path.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        final next = distance + dashWidth;
        canvas.drawPath(
          metric.extractPath(distance, next.clamp(0, metric.length)),
          paint,
        );
        distance += dashWidth + dashSpace;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedBorderPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.radius != radius;
}

/// Single metadata cell inside the confirmation visitor summary grid.
class _SlipInfoCell extends StatelessWidget {
  const _SlipInfoCell({
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Icon(icon, size: 14, color: AppColors.onSurfaceVariant),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                label,
                style: AppTypography.labelSm.copyWith(fontSize: 10),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: AppTypography.headlineSm.copyWith(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: valueColor ?? AppColors.onSurface,
          ),
        ),
      ],
    );
  }
}

/// Outlined info box showing Salon Location or Emergency Contact on the slip.
class _SlipAddressCard extends StatelessWidget {
  const _SlipAddressCard({
    required this.icon,
    required this.accentColor,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final Color accentColor;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surfaceLowest,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.surfaceHigh),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(icon, size: 16, color: accentColor),
              const SizedBox(width: 5),
              Text(
                title,
                style: AppTypography.labelSm.copyWith(color: accentColor),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            body,
            style: AppTypography.bodyMd.copyWith(
              color: AppColors.onSurface,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
