import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:pasteboard/pasteboard.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../services/qr_image.dart';

/// Text → QR code, with copy-to-clipboard and save-to-file actions.
class GeneratePanel extends StatefulWidget {
  const GeneratePanel({super.key, required this.onBusy});

  /// Called with `true` before a native dialog opens and `false` after, so the
  /// host can keep the popover from auto-hiding.
  final ValueChanged<bool> onBusy;

  @override
  State<GeneratePanel> createState() => _GeneratePanelState();
}

class _GeneratePanelState extends State<GeneratePanel> {
  final _controller = TextEditingController();
  String? _data;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _generate() {
    final text = _controller.text.trim();
    setState(() => _data = text.isEmpty ? null : text);
  }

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

  Future<void> _copyImage() async {
    final data = _data;
    if (data == null) return;
    final bytes = await QrImageRenderer.toPngBytes(data);
    if (bytes == null) {
      _toast('Could not render QR code.');
      return;
    }
    await Pasteboard.writeImage(bytes);
    _toast('QR image copied to clipboard');
  }

  Future<void> _save() async {
    final data = _data;
    if (data == null) return;
    final bytes = await QrImageRenderer.toPngBytes(data);
    if (bytes == null) {
      _toast('Could not render QR code.');
      return;
    }

    widget.onBusy(true);
    try {
      const typeGroup = XTypeGroup(label: 'PNG image', extensions: ['png']);
      final location = await getSaveLocation(
        suggestedName: 'qrcode.png',
        acceptedTypeGroups: [typeGroup],
      );
      if (location == null) return; // cancelled
      final file = XFile.fromData(
        bytes,
        mimeType: 'image/png',
        name: 'qrcode.png',
      );
      await file.saveTo(location.path);
      _toast('Saved to ${location.path}');
    } finally {
      widget.onBusy(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final data = _data;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Generate',
          style: theme.textTheme.labelLarge?.copyWith(
            color: theme.colorScheme.primary,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextField(
                controller: _controller,
                autofocus: true,
                minLines: 1,
                maxLines: 3,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _generate(),
                decoration: const InputDecoration(
                  isDense: true,
                  hintText: 'Text or URL to encode…',
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: _generate,
              child: const Text('Send'),
            ),
          ],
        ),
        if (data != null) ...[
          const SizedBox(height: 14),
          Center(
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: theme.dividerColor),
              ),
              child: QrImageView(
                data: data,
                version: QrVersions.auto,
                size: 200,
                gapless: true,
                backgroundColor: Colors.white,
                // ignore: deprecated_member_use
                foregroundColor: Colors.black,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              OutlinedButton.icon(
                onPressed: _copyImage,
                icon: const Icon(Icons.copy, size: 16),
                label: const Text('Copy'),
              ),
              const SizedBox(width: 10),
              OutlinedButton.icon(
                onPressed: _save,
                icon: const Icon(Icons.save_alt, size: 16),
                label: const Text('Save'),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
