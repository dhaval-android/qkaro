import 'dart:io';
import 'dart:typed_data';

import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart';

/// Saves [bytes] into the device's Photos/Gallery using `gal`, falling back to
/// Downloads/Documents storage when gallery permissions or channels are absent.
Future<String> savePosterPng({
  required Uint8List bytes,
  required String fileName,
}) async {
  final nameWithoutExt =
      fileName.endsWith('.png') ? fileName.substring(0, fileName.length - 4) : fileName;

  try {
    final hasAccess = await Gal.hasPermission(toAlbum: false);
    if (!hasAccess) {
      await Gal.requestPermission(toAlbum: false);
    }
    await Gal.putImageBytes(bytes, name: nameWithoutExt);
    return 'QR poster saved to your device Gallery / Photos.';
  } catch (_) {
    final dir = await getDownloadsDirectory() ??
        await getApplicationDocumentsDirectory();
    final target = File('${dir.path}/$fileName');
    await target.writeAsBytes(bytes, flush: true);
    return 'QR poster saved to ${target.path}';
  }
}
