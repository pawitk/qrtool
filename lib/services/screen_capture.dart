import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

/// Captures a user-selected region of the screen using macOS' built-in
/// `screencapture` tool in interactive mode.
class ScreenCapture {
  /// Launches the interactive region selector. Returns the captured PNG bytes,
  /// or `null` if the user cancelled (Escape) or nothing was captured.
  static Future<Uint8List?> captureRegion() async {
    if (!Platform.isMacOS) {
      throw UnsupportedError('Screen capture is only supported on macOS.');
    }

    final dir = await getTemporaryDirectory();
    final file = File(
      '${dir.path}/qrtool_capture_${DateTime.now().millisecondsSinceEpoch}.png',
    );

    // -i: interactive selection, -x: silent (no camera sound), -r: no shadow.
    final result = await Process.run('screencapture', [
      '-i',
      '-x',
      '-r',
      file.path,
    ]);

    if (result.exitCode != 0) {
      throw ProcessException(
        'screencapture',
        ['-i'],
        result.stderr.toString(),
        result.exitCode,
      );
    }

    if (!await file.exists()) {
      // User pressed Escape — screencapture exits 0 but writes no file.
      return null;
    }

    final bytes = await file.readAsBytes();
    // Clean up the temp file; we keep only the bytes in memory.
    try {
      await file.delete();
    } catch (_) {}

    return bytes.isEmpty ? null : bytes;
  }
}
