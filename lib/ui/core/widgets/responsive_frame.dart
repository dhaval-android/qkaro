import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';

/// Responsive shell that renders full-bleed on phones and centers a `440px`
/// mobile card viewport on wider tablet and web displays.
class ResponsiveFrame extends StatelessWidget {
  /// Creates a [ResponsiveFrame] wrapping [child].
  const ResponsiveFrame({
    super.key,
    required this.child,
    this.backgroundColor = AppColors.surface,
  });

  /// Screen content rendered inside the viewport.
  final Widget child;

  /// Background color applied inside the viewport container.
  final Color backgroundColor;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth > AppConstants.tabletBreakpoint;
        if (!isWide) {
          return ColoredBox(color: backgroundColor, child: child);
        }

        return ColoredBox(
          color: const Color(0xFFEEF2FA),
          child: Center(
            child: Container(
              constraints: const BoxConstraints(
                maxWidth: AppConstants.maxMobileViewportWidth,
              ),
              margin: const EdgeInsets.symmetric(vertical: 16),
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: backgroundColor,
                borderRadius: BorderRadius.circular(32),
                border: Border.all(color: AppColors.surfaceHighest, width: 1.5),
                boxShadow: const <BoxShadow>[
                  BoxShadow(
                    color: Color(0x180F172A),
                    blurRadius: 40,
                    offset: Offset(0, 16),
                  ),
                ],
              ),
              child: child,
            ),
          ),
        );
      },
    );
  }
}
