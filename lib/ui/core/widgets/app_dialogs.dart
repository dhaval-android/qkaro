import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/config/app_config.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';

/// Displays a prominent alert dialog for server errors or account-approval notices.
Future<void> showServerMessageDialog(
  BuildContext context, {
  required String message,
  String? title,
}) async {
  if (!context.mounted) return;

  final lower = message.toLowerCase();
  final isPendingApproval = lower.contains('waiting') ||
      lower.contains('approval') ||
      lower.contains('not approved') ||
      lower.contains('pending');

  final resolvedTitle = title ??
      (isPendingApproval ? 'Account Pending Approval' : 'Unable to Complete');

  await showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      icon: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: isPendingApproval
              ? const Color(0xFFFEF3C7)
              : AppColors.errorContainer,
          shape: BoxShape.circle,
        ),
        child: Icon(
          isPendingApproval
              ? Icons.hourglass_top_rounded
              : Icons.error_outline_rounded,
          color: isPendingApproval ? AppColors.warningAmber : AppColors.error,
          size: 26,
        ),
      ),
      title: Text(
        resolvedTitle,
        textAlign: TextAlign.center,
        style: AppTypography.headlineSm,
      ),
      content: Text(
        message,
        textAlign: TextAlign.center,
        style: AppTypography.bodyMd.copyWith(color: AppColors.onSurface),
      ),
      actionsAlignment: MainAxisAlignment.center,
      actions: <Widget>[
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primary,
            shape: const StadiumBorder(),
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 10),
          ),
          child: const Text('OK'),
        ),
      ],
    ),
  );
}

/// Opens [url] externally and falls back to [fallbackDialog] when unavailable.
Future<void> _openLegalUrl(
  BuildContext context, {
  required String url,
  required Future<void> Function(BuildContext) fallbackDialog,
}) async {
  try {
    final launched = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );
    if (!launched && context.mounted) {
      await fallbackDialog(context);
    }
  } catch (_) {
    if (context.mounted) {
      await fallbackDialog(context);
    }
  }
}

/// Opens QKaro's live Terms & Conditions URL or falls back to the in-app dialog.
Future<void> openTermsAndConditions(BuildContext context) {
  return _openLegalUrl(
    context,
    url: AppConfig.termsAndConditionsUrl,
    fallbackDialog: showTermsAndConditionsDialog,
  );
}

/// Opens QKaro's live Privacy Policy URL or falls back to the in-app dialog.
Future<void> openPrivacyPolicy(BuildContext context) {
  return _openLegalUrl(
    context,
    url: AppConfig.privacyPolicyUrl,
    fallbackDialog: showPrivacyPolicyDialog,
  );
}

/// Opens QKaro's Terms & Conditions dialog.
Future<void> showTermsAndConditionsDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text('Terms & Conditions'),
      content: const SingleChildScrollView(
        child: Text(
          'Welcome to QKaro Salon.\n\n'
          '1. Account Approval: Partner salon accounts are reviewed prior to activation. You must maintain accurate salon details, operating hours, and payout bank information.\n\n'
          '2. Queue & Token Management: Walk-in tokens are issued in real time. Salons agree to honour confirmed queue tokens fairly and update live statuses promptly.\n\n'
          '3. Service Listings & Fees: Advance booking fees, taxes, and platform fees displayed during checkout apply per salon configuration.\n\n'
          '4. Acceptable Use: Misuse, spam bookings, or unauthorized access attempts may result in account suspension.\n\n'
          'For questions, contact support@qkaro.in.',
          style: TextStyle(height: 1.45),
        ),
      ),
      actions: <Widget>[
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}

/// Opens QKaro's Privacy Policy dialog.
Future<void> showPrivacyPolicyDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Text('Privacy Policy'),
      content: const SingleChildScrollView(
        child: Text(
          'QKaro Privacy Policy\n\n'
          '1. Information We Collect: For salon partners, we collect salon profile details, city/address, contact number, and settlement bank details. For walk-in customers, we collect name, mobile number, gender, age, and optional service preferences.\n\n'
          '2. How Data Is Used: Your details are used solely to issue walk-in queue tokens, display live queue updates, manage salon listings, and reconcile settlements.\n\n'
          '3. Camera & Storage Permissions: Camera access is used to scan salon QR codes or upload salon storefront photos. Storage/Gallery access is used to save or share QR posters and token slips.\n\n'
          '4. Support & Data Requests: Reach out to support@qkaro.in or +91 8200282067 for account updates or deletion.',
          style: TextStyle(height: 1.45),
        ),
      ),
      actions: <Widget>[
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}

/// Clickable legal consent notice supporting tappable `Terms & Conditions` and
/// `Privacy Policy` links.
class LegalConsentText extends StatefulWidget {
  /// Creates a [LegalConsentText] widget.
  const LegalConsentText({
    super.key,
    required this.prefix,
    this.middle = ' and ',
    this.suffix = '.',
    this.textAlign = TextAlign.center,
    this.style,
  });

  /// Leading text before `Terms & Conditions`.
  final String prefix;

  /// Separator between `Terms & Conditions` and `Privacy Policy`.
  final String middle;

  /// Trailing punctuation or text after `Privacy Policy`.
  final String suffix;

  /// Alignment for the rich text paragraph.
  final TextAlign textAlign;

  /// Base text style; defaults to [AppTypography.bodySm].
  final TextStyle? style;

  @override
  State<LegalConsentText> createState() => _LegalConsentTextState();
}

class _LegalConsentTextState extends State<LegalConsentText> {
  late final TapGestureRecognizer _termsRecognizer;
  late final TapGestureRecognizer _privacyRecognizer;

  @override
  void initState() {
    super.initState();
    _termsRecognizer = TapGestureRecognizer()
      ..onTap = () => openTermsAndConditions(context);
    _privacyRecognizer = TapGestureRecognizer()
      ..onTap = () => openPrivacyPolicy(context);
  }

  @override
  void dispose() {
    _termsRecognizer.dispose();
    _privacyRecognizer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final baseStyle = widget.style ??
        AppTypography.bodySm.copyWith(color: AppColors.outline);
    final linkStyle = baseStyle.copyWith(
      color: AppColors.primary,
      fontWeight: FontWeight.w600,
      decoration: TextDecoration.underline,
      decorationColor: AppColors.primary,
    );

    return RichText(
      textAlign: widget.textAlign,
      text: TextSpan(
        style: baseStyle,
        children: <InlineSpan>[
          TextSpan(text: widget.prefix),
          TextSpan(
            text: 'Terms & Conditions',
            style: linkStyle,
            recognizer: _termsRecognizer,
          ),
          TextSpan(text: widget.middle),
          TextSpan(
            text: 'Privacy Policy',
            style: linkStyle,
            recognizer: _privacyRecognizer,
          ),
          if (widget.suffix.isNotEmpty) TextSpan(text: widget.suffix),
        ],
      ),
    );
  }
}

/// Wraps a root Home screen to confirm before exiting on system Back press.
class ConfirmExitScope extends StatelessWidget {
  /// Creates a [ConfirmExitScope].
  const ConfirmExitScope({
    super.key,
    required this.child,
    this.title = 'Exit QKaro?',
    this.message = 'Are you sure you want to close or leave this screen?',
  });

  /// Home screen subtree.
  final Widget child;

  /// Confirmation dialog title.
  final String title;

  /// Confirmation dialog body copy.
  final String message;

  Future<void> _confirmExit(BuildContext context) async {
    final shouldExit = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(title, style: AppTypography.headlineSm),
        content: Text(message, style: AppTypography.bodyMd),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Stay'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('Yes, Exit'),
          ),
        ],
      ),
    );
    if (shouldExit == true) {
      await SystemNavigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
          return;
        }
        _confirmExit(context);
      },
      child: child,
    );
  }
}
