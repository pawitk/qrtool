import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/qr_decoder.dart';

const _kImageExtensions = {
  'png', 'jpg', 'jpeg', 'gif', 'bmp', 'webp', 'tiff', 'tif',
};

/// Scan a QR code by either capturing a screen region or dropping an image
/// file onto the drop zone. Shows + copies the decoded text.
class ScanPanel extends StatefulWidget {
  const ScanPanel({
    super.key,
    required this.captureScreen,
    required this.onBusy,
  });

  /// Hides the popover, runs the interactive capture, restores the popover, and
  /// returns the captured PNG bytes (or null if cancelled).
  final Future<Uint8List?> Function() captureScreen;

  /// Lets the host suppress popover auto-hide while we're working.
  final ValueChanged<bool> onBusy;

  @override
  State<ScanPanel> createState() => _ScanPanelState();
}

class _ScanPanelState extends State<ScanPanel> {
  bool _busy = false;
  bool _dragging = false;
  String? _result;
  String? _status;

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(milliseconds: 1400),
        ),
      );
  }

  /// Runs [bytes] through the decoder and updates the UI with the outcome.
  void _decodeBytes(Uint8List? bytes, {required String emptyMessage}) {
    if (bytes == null) {
      setState(() => _status = emptyMessage);
      return;
    }
    final text = QrDecoder.decodeImageBytes(bytes);
    setState(() {
      if (text == null) {
        _status = 'No QR code found.';
      } else {
        _result = text;
      }
    });
  }

  Future<void> _capture() async {
    setState(() {
      _busy = true;
      _status = null;
      _result = null;
    });
    widget.onBusy(true);
    try {
      final bytes = await widget.captureScreen();
      _decodeBytes(bytes, emptyMessage: 'Capture cancelled.');
    } catch (e) {
      setState(() => _status = 'Capture failed: $e');
    } finally {
      widget.onBusy(false);
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _onDrop(DropDoneDetails detail) async {
    final imageFiles = detail.files.where((f) {
      final name = f.name.toLowerCase();
      final dot = name.lastIndexOf('.');
      if (dot < 0) return false;
      return _kImageExtensions.contains(name.substring(dot + 1));
    });
    final imageFile = imageFiles.isEmpty ? null : imageFiles.first;

    if (imageFile == null) {
      setState(() {
        _status = 'Drop a PNG, JPG, or other image file.';
        _result = null;
      });
      return;
    }

    setState(() {
      _busy = true;
      _status = null;
      _result = null;
    });
    try {
      final bytes = await imageFile.readAsBytes();
      _decodeBytes(bytes, emptyMessage: 'Could not read the image.');
    } catch (e) {
      setState(() => _status = 'Could not read file: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _copyResult() async {
    final result = _result;
    if (result == null) return;
    await Clipboard.setData(ClipboardData(text: result));
    _toast('Copied to clipboard');
  }

  bool get _looksLikeUrl {
    final r = _result;
    return r != null && (r.startsWith('http://') || r.startsWith('https://'));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final result = _result;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Scan',
          style: theme.textTheme.labelLarge?.copyWith(
            color: theme.colorScheme.primary,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        FilledButton.tonalIcon(
          onPressed: _busy ? null : _capture,
          icon: _busy
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.crop, size: 18),
          label: Text(_busy ? 'Working…' : 'Capture screen region'),
        ),
        const SizedBox(height: 10),
        _DropZone(
          dragging: _dragging,
          onEnter: () => setState(() => _dragging = true),
          onExit: () => setState(() => _dragging = false),
          onDrop: (detail) {
            setState(() => _dragging = false);
            _onDrop(detail);
          },
        ),
        if (_status != null) ...[
          const SizedBox(height: 10),
          Text(
            _status!,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
        if (result != null) ...[
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: theme.dividerColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      _looksLikeUrl ? Icons.link : Icons.text_snippet,
                      size: 14,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _looksLikeUrl ? 'URL' : 'Text',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                SelectableText(
                  result,
                  style: theme.textTheme.bodyMedium,
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: _copyResult,
              icon: const Icon(Icons.copy, size: 16),
              label: const Text('Copy'),
            ),
          ),
        ],
      ],
    );
  }
}

class _DropZone extends StatelessWidget {
  const _DropZone({
    required this.dragging,
    required this.onEnter,
    required this.onExit,
    required this.onDrop,
  });

  final bool dragging;
  final VoidCallback onEnter;
  final VoidCallback onExit;
  final ValueChanged<DropDoneDetails> onDrop;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = dragging
        ? theme.colorScheme.primary
        : theme.colorScheme.outlineVariant;

    return DropTarget(
      onDragEntered: (_) => onEnter(),
      onDragExited: (_) => onExit(),
      onDragDone: onDrop,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        height: 84,
        decoration: BoxDecoration(
          color: dragging
              ? theme.colorScheme.primary.withValues(alpha: 0.08)
              : theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: color,
            width: dragging ? 2 : 1,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.image_outlined,
              size: 22,
              color: color,
            ),
            const SizedBox(height: 4),
            Text(
              dragging ? 'Drop to scan' : 'Drop an image here to scan',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
