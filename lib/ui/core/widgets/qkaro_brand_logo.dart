import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';

/// Displays the crisp transparent QKaro wordmark logo (`qkaro_logo.png`) with
/// a graceful typography fallback for widget test harnesses without assets.
class QKaroBrandWordmark extends StatelessWidget {
  /// Creates a [QKaroBrandWordmark] sized to [height].
  const QKaroBrandWordmark({super.key, this.height = 56});

  /// Logical pixel height of the wordmark.
  final double height;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: height),
      child: Image.asset(
        'assets/images/qkaro_logo.png',
        height: height,
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) => Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.content_cut_rounded,
              color: AppColors.primary,
              size: (height * 0.6).clamp(20, 40),
            ),
            const SizedBox(width: 8),
            Text(
              'QKaro',
              style: AppTypography.headlineLg.copyWith(
                color: AppColors.primary,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Displays the signature forest-green QKaro Q + scissors app icon badge
/// (`qkaro_app_icon.png`).
class QKaroBrandIcon extends StatelessWidget {
  /// Creates a square [QKaroBrandIcon] of [size] x [size].
  const QKaroBrandIcon({super.key, this.size = 64});

  /// Width and height of the icon mark in logical pixels.
  final double size;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/images/qkaro_app_icon.png',
      width: size,
      height: size,
      fit: BoxFit.contain,
      errorBuilder: (context, error, stackTrace) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: AppColors.primaryContainer,
          borderRadius: BorderRadius.circular(size * 0.28),
        ),
        child: Icon(
          Icons.content_cut_rounded,
          color: Colors.white,
          size: size * 0.52,
        ),
      ),
    );
  }
}
