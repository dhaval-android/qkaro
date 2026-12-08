import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';

/// Consistent top navigation bar matching the Electric Queue screen designs.
class QKaroAppBar extends StatelessWidget implements PreferredSizeWidget {
  /// Creates a [QKaroAppBar] with [title] and optional [onBack] / [onProfileTap].
  const QKaroAppBar({
    super.key,
    this.title = 'Book Token',
    this.onBack,
    this.onProfileTap,
    this.showBackButton = true,
    this.showProfileIcon = true,
    this.actions = const <Widget>[],
  });

  /// Header title displayed beside the back arrow.
  final String title;

  /// Custom back callback; falls back to `Navigator.maybePop` when omitted.
  final VoidCallback? onBack;

  /// Optional tap handler for the top-right blue profile avatar button.
  final VoidCallback? onProfileTap;

  /// Whether to render the leading back navigation button.
  final bool showBackButton;

  /// Whether to show the `person` icon inside the top-right blue circle.
  final bool showProfileIcon;

  /// Optional trailing action widgets displayed instead of the default avatar.
  final List<Widget> actions;

  @override
  Size get preferredSize => const Size.fromHeight(60);

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.94),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x08000000),
            blurRadius: 8,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: 60,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: <Widget>[
                if (showBackButton) ...<Widget>[
                  IconButton(
                    tooltip: 'Back',
                    onPressed: onBack ?? () => Navigator.of(context).maybePop(),
                    icon: const Icon(
                      Icons.arrow_back_rounded,
                      color: AppColors.onSurface,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 4),
                ] else
                  const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: AppTypography.headlineSm,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (actions.isNotEmpty)
                  ...actions
                else
                  GestureDetector(
                    onTap: onProfileTap,
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: const BoxDecoration(
                        color: AppColors.primary,
                        shape: BoxShape.circle,
                      ),
                      child: showProfileIcon
                          ? const Icon(
                              Icons.person_outline_rounded,
                              color: Colors.white,
                              size: 18,
                            )
                          : null,
                    ),
                  ),
                const SizedBox(width: 4),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
