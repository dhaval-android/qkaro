import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// Triggers an instant browser download for the PNG poster [bytes] on Web.
Future<String> savePosterPng({
  required Uint8List bytes,
  required String fileName,
}) async {
  final blob = web.Blob(
    <JSUint8Array>[bytes.toJS].toJS,
    web.BlobPropertyBag(type: 'image/png'),
  );
  final objectUrl = web.URL.createObjectURL(blob);
  final anchor = web.HTMLAnchorElement()
    ..href = objectUrl
    ..download = fileName;
  anchor.click();
  web.URL.revokeObjectURL(objectUrl);
  return 'Downloaded $fileName';
}
