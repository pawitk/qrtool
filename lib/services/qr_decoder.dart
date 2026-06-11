import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:zxing2/qrcode.dart';

/// Decodes a QR code from raw image bytes (e.g. a captured PNG screenshot).
///
/// Returns the decoded text, or `null` if no QR code could be found.
class QrDecoder {
  static String? decodeImageBytes(Uint8List bytes) {
    img.Image? decoded;
    try {
      decoded = img.decodeImage(bytes);
    } catch (_) {
      // Corrupt or non-image bytes — some decoders throw instead of returning
      // null.
      return null;
    }
    if (decoded == null) return null;

    // Normalise to 8-bit RGB so luminance is computed correctly regardless of
    // the source format (grayscale, 1-bit, palette, etc.).
    var image = decoded.convert(format: img.Format.uint8, numChannels: 3);

    // zxing tends to read small/dense codes more reliably when the source has
    // a generous resolution, so upscale tiny captures before decoding.
    if (image.width < 600 && image.height < 600) {
      image = img.copyResize(image, width: image.width * 2);
    }

    final pixels = _toArgbInt32(image);
    final source = RGBLuminanceSource(image.width, image.height, pixels);
    final reader = QRCodeReader();

    final hints = DecodeHints()..put(DecodeHintType.tryHarder);

    // Try a couple of binarizers — hybrid handles photos/gradients, the global
    // histogram handles clean screenshots.
    for (final binarizer in [
      HybridBinarizer(source),
      GlobalHistogramBinarizer(source),
    ]) {
      try {
        final result = reader.decode(BinaryBitmap(binarizer), hints: hints);
        if (result.text.isNotEmpty) return result.text;
      } catch (_) {
        // NotFoundException / FormatException / ChecksumException — keep trying.
      }
    }
    return null;
  }

  static Int32List _toArgbInt32(img.Image image) {
    final out = Int32List(image.width * image.height);
    var i = 0;
    for (var y = 0; y < image.height; y++) {
      for (var x = 0; x < image.width; x++) {
        final p = image.getPixel(x, y);
        final r = p.r.toInt();
        final g = p.g.toInt();
        final b = p.b.toInt();
        out[i++] = (0xFF << 24) | (r << 16) | (g << 8) | b;
      }
    }
    return out;
  }
}
