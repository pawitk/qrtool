import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:screen_retriever/screen_retriever.dart';
import 'package:tray_manager/tray_manager.dart';
import 'package:window_manager/window_manager.dart';

import 'services/screen_capture.dart';
import 'widgets/generate_panel.dart';
import 'widgets/scan_panel.dart';

const double _kWindowWidth = 360;
const double _kWindowHeight = 600;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await windowManager.ensureInitialized();

  const windowOptions = WindowOptions(
    size: Size(_kWindowWidth, _kWindowHeight),
    center: false,
    skipTaskbar: true,
    backgroundColor: Colors.transparent,
    titleBarStyle: TitleBarStyle.hidden,
    windowButtonVisibility: false,
    alwaysOnTop: true,
  );

  await windowManager.waitUntilReadyToShow(windowOptions, () async {
    await windowManager.setAsFrameless();
    await windowManager.setResizable(false);
    await windowManager.setMovable(false);
    await windowManager.setVisibleOnAllWorkspaces(
      true,
      visibleOnFullScreen: true,
    );
    // Start hidden — the app lives in the menu bar and is revealed on click.
    await windowManager.hide();
  });

  runApp(const QrToolApp());
}

class QrToolApp extends StatelessWidget {
  const QrToolApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'qrtool',
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF0A84FF),
        brightness: Brightness.light,
        visualDensity: VisualDensity.compact,
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF0A84FF),
        brightness: Brightness.dark,
        visualDensity: VisualDensity.compact,
      ),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with TrayListener, WindowListener {
  /// When true, the popover won't auto-hide on blur (e.g. while a native save
  /// dialog or the screen-capture overlay is in front).
  bool _suppressHide = false;

  @override
  void initState() {
    super.initState();
    trayManager.addListener(this);
    windowManager.addListener(this);
    _initTray();
  }

  @override
  void dispose() {
    trayManager.removeListener(this);
    windowManager.removeListener(this);
    super.dispose();
  }

  Future<void> _initTray() async {
    await trayManager.setIcon(
      'assets/tray_icon.png',
      isTemplate: true,
    );
    await trayManager.setToolTip('qrtool — QR generate & scan');
    // Right-click menu (left click toggles the popover).
    await trayManager.setContextMenu(
      Menu(
        items: [
          MenuItem(key: 'show', label: 'Open qrtool'),
          MenuItem.separator(),
          MenuItem(key: 'quit', label: 'Quit qrtool'),
        ],
      ),
    );
  }

  // ----- Tray events -----

  @override
  void onTrayIconMouseDown() {
    _toggleWindow();
  }

  @override
  void onTrayIconRightMouseDown() {
    trayManager.popUpContextMenu();
  }

  @override
  void onTrayMenuItemClick(MenuItem menuItem) {
    switch (menuItem.key) {
      case 'show':
        _showWindow();
        break;
      case 'quit':
        _quit();
        break;
    }
  }

  // ----- Window events -----

  @override
  void onWindowBlur() {
    if (!_suppressHide) {
      windowManager.hide();
    }
  }

  // ----- Window helpers -----

  Future<void> _toggleWindow() async {
    if (await windowManager.isVisible()) {
      await windowManager.hide();
    } else {
      await _showWindow();
    }
  }

  Future<void> _showWindow() async {
    await _positionNearTray();
    await windowManager.show();
    await windowManager.focus();
  }

  /// Positions the popover horizontally centred under the cursor (the clicked
  /// menu-bar icon), just below the menu bar, clamped to the screen.
  Future<void> _positionNearTray() async {
    try {
      final cursor = await screenRetriever.getCursorScreenPoint();
      final primary = await screenRetriever.getPrimaryDisplay();
      final screenSize = primary.size;
      const margin = 8.0;
      const menuBarHeight = 24.0;

      var x = cursor.dx - _kWindowWidth / 2;
      final y = menuBarHeight + margin;

      if (x + _kWindowWidth + margin > screenSize.width) {
        x = screenSize.width - _kWindowWidth - margin;
      }
      if (x < margin) x = margin;

      await windowManager.setPosition(Offset(x, y));
    } catch (_) {
      // Fall back to whatever position the window already has.
    }
  }

  Future<void> _quit() async {
    await trayManager.destroy();
    await windowManager.destroy();
    exit(0);
  }

  /// Hides the popover, runs the interactive screen capture, then restores the
  /// popover. Returns the captured PNG bytes (or null if cancelled).
  Future<Uint8List?> _captureScreen() async {
    _suppressHide = true;
    await windowManager.hide();
    try {
      // Give the window a moment to disappear before the capture overlay.
      await Future<void>.delayed(const Duration(milliseconds: 150));
      return await ScreenCapture.captureRegion();
    } finally {
      await _showWindow();
      _suppressHide = false;
    }
  }

  void _setBusy(bool busy) => _suppressHide = busy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Header(onQuit: _quit),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  GeneratePanel(onBusy: _setBusy),
                  const SizedBox(height: 12),
                  const Divider(height: 1),
                  const SizedBox(height: 12),
                  ScanPanel(
                    captureScreen: _captureScreen,
                    onBusy: _setBusy,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.onQuit});

  final VoidCallback onQuit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
      child: Row(
        children: [
          Icon(Icons.qr_code_2, size: 20, color: theme.colorScheme.primary),
          const SizedBox(width: 8),
          Text(
            'qrtool',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const Spacer(),
          IconButton(
            tooltip: 'Quit',
            iconSize: 18,
            visualDensity: VisualDensity.compact,
            onPressed: onQuit,
            icon: const Icon(Icons.power_settings_new),
          ),
        ],
      ),
    );
  }
}
