import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:qr_flutter/qr_flutter.dart';

/// Renders QR codes to PNG bytes so they can be copied to the clipboard or
/// saved to disk.
class QrImageRenderer {
  /// Returns PNG bytes for [data] rendered as a [size]×[size] QR code with a
  /// white background and a quiet-zone margin. Returns `null` on failure
  /// (e.g. the data is too long to encode).
  static Future<Uint8List?> toPngBytes(String data, {double size = 1024}) async {
    try {
      final painter = QrPainter(
        data: data,
        version: QrVersions.auto,
        gapless: true,
        // ignore: deprecated_member_use
        color: const ui.Color(0xFF000000),
        // ignore: deprecated_member_use
        emptyColor: const ui.Color(0xFFFFFFFF),
      );
      final imageData = await painter.toImageData(
        size,
        format: ui.ImageByteFormat.png,
      );
      return imageData?.buffer.asUint8List();
    } catch (_) {
      return null;
    }
  }
}
