import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:share_plus/share_plus.dart';

import 'qr_poster_exporter_io.dart'
    if (dart.library.js_interop) 'qr_poster_exporter_web.dart' as impl;

/// Cross-platform utility for capturing, downloading, and sharing PNG images
/// (such as salon counter QR posters and customer token slips).
class QrPosterExporter {
  QrPosterExporter._();

  /// Captures the widget subtree attached to [boundaryKey] into raw PNG bytes.
  static Future<Uint8List> captureWidgetPng(
    GlobalKey boundaryKey, {
    double pixelRatio = 3.0,
  }) async {
    final renderObject = boundaryKey.currentContext?.findRenderObject();
    if (renderObject is! RenderRepaintBoundary) {
      throw StateError('Graphic is not ready to export yet.');
    }
    final image = await renderObject.toImage(pixelRatio: pixelRatio);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (byteData == null) {
      throw StateError('Unable to encode PNG image.');
    }
    return byteData.buffer.asUint8List();
  }

  /// Saves [bytes] as a PNG file named [fileName] (browser download on Web, or
  /// Photos/Gallery / Downloads on mobile platforms) and returns a status note.
  static Future<String> downloadPosterPng({
    required Uint8List bytes,
    required String fileName,
  }) {
    return impl.savePosterPng(bytes: bytes, fileName: fileName);
  }

  /// Opens the native share sheet with the rendered PNG [bytes] attached.
  static Future<void> sharePosterPng({
    required Uint8List bytes,
    required String fileName,
    required String shareText,
    String? subject,
  }) async {
    await SharePlus.instance.share(
      ShareParams(
        files: <XFile>[
          XFile.fromData(
            bytes,
            mimeType: 'image/png',
            name: fileName,
          ),
        ],
        text: shareText,
        subject: subject,
      ),
    );
  }
}
