import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

/// Resilient salon cover/thumbnail widget supporting Base64 strings, data URIs,
/// network URLs, and an offline luxury gradient fallback.
class SalonImage extends StatefulWidget {
  /// Creates a [SalonImage] rendering [imageUrl] (Base64 payload or HTTP URL).
  const SalonImage({
    super.key,
    required this.imageUrl,
    this.height,
    this.width,
    this.borderRadius = 0,
    this.fit = BoxFit.cover,
  });

  /// Raw Base64 image data, `data:image/...;base64,...` URI, or HTTP/HTTPS URL.
  final String imageUrl;

  /// Optional fixed height.
  final double? height;

  /// Optional fixed width.
  final double? width;

  /// Rounded corner radius.
  final double borderRadius;

  /// Image fit mode.
  final BoxFit fit;

  /// Attempts to decode a raw Base64 string or `data:image/...;base64,...` URI
  /// into image bytes, returning `null` when [source] is an HTTP URL or invalid.
  static Uint8List? tryDecodeBase64(String source) {
    final trimmed = source.trim();
    if (trimmed.isEmpty) return null;

    final lower = trimmed.toLowerCase();
    if (lower.startsWith('http://') || lower.startsWith('https://')) {
      return null;
    }

    var payload = trimmed;
    if (lower.startsWith('data:image')) {
      final commaIndex = payload.indexOf(',');
      if (commaIndex == -1 || commaIndex + 1 >= payload.length) {
        return null;
      }
      payload = payload.substring(commaIndex + 1);
    }

    // Strip line breaks or spaces commonly inserted by backend base64 encoders.
    final compact = payload.replaceAll(RegExp(r'\s+'), '');
    if (compact.isEmpty) return null;

    try {
      return base64Decode(base64.normalize(compact));
    } catch (_) {
      return null;
    }
  }

  @override
  State<SalonImage> createState() => _SalonImageState();
}

class _SalonImageState extends State<SalonImage> {
  Uint8List? _decodedBytes;
  bool _isNetworkUrl = false;

  @override
  void initState() {
    super.initState();
    _resolveSource();
  }

  @override
  void didUpdateWidget(covariant SalonImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imageUrl != widget.imageUrl) {
      _resolveSource();
    }
  }

  /// Parses [widget.imageUrl] once per source change to avoid decoding per frame.
  void _resolveSource() {
    final trimmed = widget.imageUrl.trim();
    final lower = trimmed.toLowerCase();
    if (lower.startsWith('http://') || lower.startsWith('https://')) {
      _isNetworkUrl = true;
      _decodedBytes = null;
      return;
    }
    _isNetworkUrl = false;
    _decodedBytes = SalonImage.tryDecodeBase64(trimmed);
  }

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      height: widget.height,
      width: widget.width,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            Color(0xFFE9E2D8),
            Color(0xFFD6CCBE),
            Color(0xFFBFA994),
          ],
        ),
      ),
      child: Center(
        child: Icon(
          Icons.storefront_rounded,
          color: AppColors.onSurface.withValues(alpha: 0.45),
          size: (widget.height != null && widget.height! < 70) ? 24 : 44,
        ),
      ),
    );

    final Widget content;
    if (_decodedBytes != null) {
      content = Image.memory(
        _decodedBytes!,
        fit: widget.fit,
        gaplessPlayback: true,
        errorBuilder: (context, error, stackTrace) => placeholder,
      );
    } else if (_isNetworkUrl) {
      content = Image.network(
        widget.imageUrl.trim(),
        fit: widget.fit,
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return placeholder;
        },
        errorBuilder: (context, error, stackTrace) => placeholder,
      );
    } else {
      content = placeholder;
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.borderRadius),
      child: SizedBox(
        height: widget.height,
        width: widget.width,
        child: content,
      ),
    );
  }
}
