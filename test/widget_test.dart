import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:qrtool/services/qr_decoder.dart';
import 'package:qrtool/services/screen_capture.dart';

void main() {
  test('QrDecoder returns null for non-image bytes', () {
    final result = QrDecoder.decodeImageBytes(
      Uint8List.fromList([0, 1, 2, 3, 4]),
    );
    expect(result, isNull);
  });

  test('QrDecoder decodes a real QR PNG', () {
    final bytes = File('test/fixtures/sample_qr.png').readAsBytesSync();
    final result = QrDecoder.decodeImageBytes(bytes);
    expect(result, 'https://qrtool.test/hello-world');
  });

  test('ScreenCapture is reachable', () {
    // Smoke test that the API surface exists; actual capture needs macOS.
    expect(ScreenCapture.captureRegion, isA<Function>());
  });
}
