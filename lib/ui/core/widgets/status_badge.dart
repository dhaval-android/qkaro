import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';

/// Animated pulsing dot indicator used alongside live status and queue labels.
class PulsingDot extends StatefulWidget {
  /// Creates a [PulsingDot] with [color] and [size].
  const PulsingDot({
    super.key,
    this.color = AppColors.liveGreen,
    this.size = 8,
  });

  /// Core dot color.
  final Color color;

  /// Core dot diameter in logical pixels.
  final double size;

  @override
  State<PulsingDot> createState() => _PulsingDotState();
}

class _PulsingDotState extends State<PulsingDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween<double>(begin: 0.45, end: 1.0).animate(_controller),
      child: Container(
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(
          color: widget.color,
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}

/// Pill-shaped semantic status badge used across salon and token cards.
class StatusBadge extends StatelessWidget {
  /// Creates a [StatusBadge].
  const StatusBadge({
    super.key,
    required this.label,
    this.backgroundColor = AppColors.liveSubtle,
    this.textColor = AppColors.secondary,
    this.dotColor,
    this.icon,
    this.pulsing = false,
  });

  /// Badge text.
  final String label;

  /// Pill fill color.
  final Color backgroundColor;

  /// Label and icon foreground color.
  final Color textColor;

  /// Optional leading status dot color.
  final Color? dotColor;

  /// Optional leading icon.
  final IconData? icon;

  /// Whether the leading dot pulses smoothly.
  final bool pulsing;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(9999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (dotColor != null) ...<Widget>[
            pulsing
                ? PulsingDot(color: dotColor!, size: 7)
                : Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: dotColor,
                      shape: BoxShape.circle,
                    ),
                  ),
            const SizedBox(width: 6),
          ] else if (icon != null) ...<Widget>[
            Icon(icon, size: 13, color: textColor),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              style: AppTypography.labelSm.copyWith(color: textColor),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

/// Live open/closing indicator pill driven by [SalonOpenStatus].
class SalonOpenStatusBadge extends StatelessWidget {
  /// Creates a [SalonOpenStatusBadge] for [status].
  const SalonOpenStatusBadge({super.key, required this.status});

  /// Real-time open/closing classification for a salon's schedule.
  final SalonOpenStatus status;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, dot, pulse) = switch (status) {
      SalonOpenStatus.open => (
          AppColors.liveSubtle,
          AppColors.secondary,
          AppColors.liveGreen,
          true,
        ),
      SalonOpenStatus.closingSoon => (
          const Color(0xFFFEF3C7),
          const Color(0xFFB45309),
          AppColors.warningAmber,
          true,
        ),
      SalonOpenStatus.alreadyClosed => (
          AppColors.errorContainer.withValues(alpha: 0.7),
          AppColors.error,
          AppColors.error,
          false,
        ),
    };

    return StatusBadge(
      label: status.label,
      backgroundColor: bg,
      textColor: fg,
      dotColor: dot,
      pulsing: pulse,
    );
  }
}
