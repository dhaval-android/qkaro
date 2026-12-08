import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';

/// Pill-shaped primary action button with Level 3 electric blue glow.
class PrimaryCtaButton extends StatefulWidget {
  /// Creates a [PrimaryCtaButton].
  const PrimaryCtaButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.leadingIcon,
    this.trailingIcon,
    this.isLoading = false,
    this.loadingLabel,
    this.backgroundColor = AppColors.primaryContainer,
    this.borderRadius = 9999,
  });

  /// Primary button text.
  final String label;

  /// Callback invoked when tapped; disables the button when `null`.
  final VoidCallback? onPressed;

  /// Optional icon rendered before [label].
  final IconData? leadingIcon;

  /// Optional icon rendered after [label].
  final IconData? trailingIcon;

  /// Whether to render an inline progress indicator instead of [label].
  final bool isLoading;

  /// Optional text shown beside the spinner while [isLoading] is `true`.
  final String? loadingLabel;

  /// Fill color of the CTA button.
  final Color backgroundColor;

  /// Corner radius (`9999` for full pill, `16` for rounded rectangle).
  final double borderRadius;

  @override
  State<PrimaryCtaButton> createState() => _PrimaryCtaButtonState();
}

class _PrimaryCtaButtonState extends State<PrimaryCtaButton> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final isEnabled = widget.onPressed != null && !widget.isLoading;

    return AnimatedScale(
      scale: _isPressed && isEnabled ? 0.98 : 1.0,
      duration: const Duration(milliseconds: 110),
      child: Opacity(
        opacity: widget.onPressed == null ? 0.55 : 1.0,
        child: Container(
          height: 52,
          width: double.infinity,
          decoration: BoxDecoration(
            color: _isPressed && isEnabled
                ? AppColors.primary
                : widget.backgroundColor,
            borderRadius: BorderRadius.circular(widget.borderRadius),
            boxShadow: isEnabled ? AppTheme.primaryButtonGlow : const <BoxShadow>[],
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(widget.borderRadius),
              onTap: isEnabled ? widget.onPressed : null,
              onHighlightChanged: (pressed) {
                if (mounted) {
                  setState(() => _isPressed = pressed);
                }
              },
              child: Center(
                child: widget.isLoading
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          ),
                          if (widget.loadingLabel != null) ...<Widget>[
                            const SizedBox(width: 10),
                            Text(
                              widget.loadingLabel!,
                              style: AppTypography.labelLg,
                            ),
                          ],
                        ],
                      )
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          if (widget.leadingIcon != null) ...<Widget>[
                            Icon(widget.leadingIcon, color: Colors.white, size: 20),
                            const SizedBox(width: 8),
                          ],
                          Flexible(
                            child: Text(
                              widget.label,
                              style: AppTypography.labelLg,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (widget.trailingIcon != null) ...<Widget>[
                            const SizedBox(width: 8),
                            Icon(widget.trailingIcon, color: Colors.white, size: 20),
                          ],
                        ],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
