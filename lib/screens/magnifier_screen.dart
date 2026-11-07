import 'package:silver_suite/core/analytics/event_logger.dart';
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:silver_suite/core/constants/theme.dart';

/// False in widget tests and on platforms without the camera plugin; the
/// magnifier then opens on the typed-text mode.
final cameraMagnifierSupportedProvider = Provider<bool>(
  (ref) =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS),
);

enum _Mode { camera, text }

/// Two ways to read small print:
/// - Camera (default): live rear-camera view with a zoom slider, the light,
///   and Freeze to hold the picture still (then pinch to zoom further).
/// - Type text: type or paste words and see them huge, in high contrast.
/// Nothing is recorded or saved.
class MagnifierScreen extends ConsumerStatefulWidget {
  const MagnifierScreen({super.key});

  @override
  ConsumerState<MagnifierScreen> createState() => _MagnifierScreenState();
}

class _MagnifierScreenState extends ConsumerState<MagnifierScreen> {
  late _Mode _mode;

  @override
  void initState() {
    super.initState();
    EventLogger.log('magnifier_open');
    _mode = ref.read(cameraMagnifierSupportedProvider)
        ? _Mode.camera
        : _Mode.text;
  }

  @override
  Widget build(BuildContext context) {
    final supported = ref.watch(cameraMagnifierSupportedProvider);
    final camera = _mode == _Mode.camera;
    return Scaffold(
      backgroundColor: camera ? Colors.black : AppTheme.bg,
      appBar: AppBar(
        title: const Text('Magnifier'),
        backgroundColor: camera ? Colors.black : AppTheme.bg,
        foregroundColor: camera ? Colors.white : AppTheme.ink,
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: SizedBox(
                width: double.infinity,
                child: SegmentedButton<_Mode>(
                  showSelectedIcon: false,
                  style: SegmentedButton.styleFrom(
                    backgroundColor: camera ? Colors.white12 : AppTheme.surface,
                    foregroundColor: camera ? Colors.white : AppTheme.ink,
                    selectedBackgroundColor: AppTheme.blue,
                    selectedForegroundColor: Colors.white,
                    minimumSize: const Size(48, 52),
                  ),
                  segments: const [
                    ButtonSegment(
                      value: _Mode.camera,
                      icon: Icon(Icons.photo_camera_outlined),
                      label: Text('Camera', style: TextStyle(fontSize: 17)),
                    ),
                    ButtonSegment(
                      value: _Mode.text,
                      icon: Icon(Icons.keyboard_alt_outlined),
                      label: Text('Type text', style: TextStyle(fontSize: 17)),
                    ),
                  ],
                  selected: {_mode},
                  onSelectionChanged: (s) => setState(() => _mode = s.first),
                ),
              ),
            ),
            Expanded(
              child: camera
                  ? (supported
                        ? _CameraMagnifier(
                            onUseText: () => setState(() => _mode = _Mode.text),
                          )
                        : _CameraMessage(
                            message:
                                'The camera magnifier is not available on '
                                'this device.',
                            onUseText: () => setState(() => _mode = _Mode.text),
                          ))
                  : const _TextMagnifier(),
            ),
          ],
        ),
      ),
    );
  }
}

class _CameraMagnifier extends StatefulWidget {
  final VoidCallback onUseText;
  const _CameraMagnifier({required this.onUseText});

  @override
  State<_CameraMagnifier> createState() => _CameraMagnifierState();
}

class _CameraMagnifierState extends State<_CameraMagnifier>
    with WidgetsBindingObserver {
  CameraController? _controller;
  String? _error;
  bool _starting = true;
  double _minZoom = 1;
  double _maxZoom = 1;
  double _zoom = 1;
  bool _torch = false;
  bool _torchFailed = false;
  bool _frozen = false;
  final _viewer = TransformationController();

  /// More than about 8x is just blur on most phone sensors.
  static const _zoomCap = 8.0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    _viewer.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The camera is released while the app is in the background.
    final c = _controller;
    if (state == AppLifecycleState.inactive) {
      _controller = null;
      c?.dispose();
      if (mounted) {
        setState(() {
          _torch = false;
          _frozen = false;
          _starting = true;
        });
      }
    } else if (state == AppLifecycleState.resumed && c == null) {
      _start();
    }
  }

  Future<void> _start() async {
    setState(() {
      _starting = true;
      _error = null;
    });
    try {
      final cams = await availableCameras();
      if (cams.isEmpty) throw CameraException('NoCamera', null);
      final back = cams.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cams.first,
      );
      final controller = CameraController(
        back,
        ResolutionPreset.high,
        enableAudio: false, // never uses the microphone
      );
      await controller.initialize();
      final minZ = await controller.getMinZoomLevel();
      final maxZ = await controller.getMaxZoomLevel();
      final startZoom = (minZ * 2).clamp(minZ, maxZ.clamp(minZ, _zoomCap));
      await controller.setZoomLevel(startZoom);
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _controller = controller;
        _minZoom = minZ;
        _maxZoom = maxZ.clamp(minZ, _zoomCap);
        _zoom = startZoom;
        _starting = false;
      });
    } on CameraException catch (e) {
      if (!mounted) return;
      setState(() {
        _starting = false;
        _error = _describe(e.code);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _starting = false;
        _error = "The camera couldn't start.";
      });
    }
  }

  String _describe(String code) {
    if (code.contains('AccessDenied') ||
        code.contains('AccessRestricted') ||
        code.contains('Permission')) {
      return 'Silver Suite is not allowed to use the camera. You can allow '
          'it in Settings, under Silver Suite, then Camera.';
    }
    if (code == 'NoCamera') return 'This device has no camera.';
    return "The camera couldn't start.";
  }

  Future<void> _setZoom(double z) async {
    final c = _controller;
    if (c == null) return;
    final v = z.clamp(_minZoom, _maxZoom);
    setState(() => _zoom = v);
    try {
      await c.setZoomLevel(v);
    } catch (_) {}
  }

  Future<void> _toggleTorch() async {
    final c = _controller;
    if (c == null) return;
    HapticFeedback.selectionClick();
    final on = !_torch;
    try {
      await c.setFlashMode(on ? FlashMode.torch : FlashMode.off);
      if (mounted) setState(() => _torch = on);
    } catch (_) {
      if (mounted) setState(() => _torchFailed = true);
    }
  }

  Future<void> _toggleFreeze() async {
    final c = _controller;
    if (c == null) return;
    HapticFeedback.mediumImpact();
    try {
      if (_frozen) {
        await c.resumePreview();
        _viewer.value = Matrix4.identity();
      } else {
        await c.pausePreview();
      }
      if (mounted) setState(() => _frozen = !_frozen);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return _CameraMessage(
        message: _error!,
        onUseText: widget.onUseText,
        onRetry: _start,
      );
    }
    final c = _controller;
    if (_starting || c == null || !c.value.isInitialized) {
      return const Center(
        child: CircularProgressIndicator(color: Colors.white),
      );
    }
    return Column(
      children: [
        Expanded(
          child: Semantics(
            label: _frozen
                ? 'Frozen camera picture. Pinch to zoom in more.'
                : 'Live camera picture, zoomed ${_zoom.toStringAsFixed(1)} '
                      'times',
            child: ClipRect(
              child: InteractiveViewer(
                transformationController: _viewer,
                panEnabled: _frozen,
                scaleEnabled: _frozen,
                maxScale: 4,
                child: SizedBox.expand(
                  child: FittedBox(
                    fit: BoxFit.cover,
                    child: SizedBox(
                      width: c.value.previewSize?.height ?? 1080,
                      height: c.value.previewSize?.width ?? 1920,
                      child: CameraPreview(c),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        Container(
          color: Colors.black,
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: 'Zoom out',
                    iconSize: 32,
                    color: Colors.white,
                    onPressed: _frozen ? null : () => _setZoom(_zoom - 0.5),
                    icon: const Icon(Icons.zoom_out_rounded),
                  ),
                  Expanded(
                    child: Slider(
                      min: _minZoom,
                      max: _maxZoom,
                      value: _zoom.clamp(_minZoom, _maxZoom),
                      activeColor: AppTheme.blue,
                      label: '${_zoom.toStringAsFixed(1)}×',
                      semanticFormatterCallback: (v) =>
                          'Zoom ${v.toStringAsFixed(1)} times',
                      onChanged: _frozen || _maxZoom <= _minZoom
                          ? null
                          : _setZoom,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Zoom in',
                    iconSize: 32,
                    color: Colors.white,
                    onPressed: _frozen ? null : () => _setZoom(_zoom + 0.5),
                    icon: const Icon(Icons.zoom_in_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: _BigToggle(
                      icon: _torch
                          ? Icons.flashlight_on_rounded
                          : Icons.flashlight_off_rounded,
                      label: _torchFailed
                          ? 'No light'
                          : (_torch ? 'Light on' : 'Light off'),
                      active: _torch,
                      onTap: _torchFailed || _frozen ? null : _toggleTorch,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _BigToggle(
                      icon: _frozen
                          ? Icons.play_arrow_rounded
                          : Icons.pause_rounded,
                      label: _frozen ? 'Live' : 'Freeze',
                      active: _frozen,
                      onTap: _toggleFreeze,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _BigToggle extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback? onTap;

  const _BigToggle({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      style: FilledButton.styleFrom(
        backgroundColor: active ? AppTheme.amber : Colors.white,
        foregroundColor: active ? Colors.black : AppTheme.ink,
        disabledBackgroundColor: Colors.white24,
        minimumSize: const Size(48, 60),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      onPressed: onTap,
      icon: Icon(icon, size: 28),
      label: Text(
        label,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
      ),
    );
  }
}

class _CameraMessage extends StatelessWidget {
  final String message;
  final VoidCallback onUseText;
  final VoidCallback? onRetry;

  const _CameraMessage({
    required this.message,
    required this.onUseText,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.no_photography_outlined,
              color: Colors.white,
              size: 56,
            ),
            const SizedBox(height: 14),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 19,
                fontWeight: FontWeight.w700,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 18),
            if (onRetry != null) ...[
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Colors.white, width: 2),
                  minimumSize: const Size(48, 56),
                ),
                onPressed: onRetry,
                child: const Text('Try again', style: TextStyle(fontSize: 18)),
              ),
              const SizedBox(height: 10),
            ],
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.blue,
                minimumSize: const Size(48, 56),
              ),
              onPressed: onUseText,
              child: const Text(
                'Type text instead',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The original magnifier: type or paste small text and read it huge.
class _TextMagnifier extends StatefulWidget {
  const _TextMagnifier();

  @override
  State<_TextMagnifier> createState() => _TextMagnifierState();
}

class _TextMagnifierState extends State<_TextMagnifier> {
  final TextEditingController _ctrl = TextEditingController();
  double _scale = 56;
  bool _highContrast = false;
  bool _bold = true;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fg = _highContrast ? Colors.yellow : AppTheme.ink;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              IconButton(
                tooltip: _highContrast
                    ? 'Turn off high contrast'
                    : 'Turn on high contrast',
                icon: Icon(
                  _highContrast
                      ? Icons.wb_sunny_outlined
                      : Icons.nightlight_outlined,
                  color: AppTheme.ink,
                ),
                onPressed: () => setState(() => _highContrast = !_highContrast),
              ),
              IconButton(
                tooltip: _bold ? 'Use regular letters' : 'Use bold letters',
                icon: Icon(
                  _bold ? Icons.format_bold : Icons.format_italic,
                  color: AppTheme.ink,
                ),
                onPressed: () => setState(() => _bold = !_bold),
              ),
            ],
          ),
        ),
        Expanded(
          child: Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: _highContrast ? Colors.black : Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: _highContrast
                    ? Colors.yellow.withValues(alpha: 0.5)
                    : AppTheme.outline,
              ),
            ),
            child: SingleChildScrollView(
              child: Text(
                _ctrl.text.isEmpty
                    ? 'Your magnified text shows up here.\n\nType below to try it.'
                    : _ctrl.text,
                style: TextStyle(
                  fontSize: _scale,
                  fontWeight: _bold ? FontWeight.w800 : FontWeight.w500,
                  color: fg,
                  height: 1.3,
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: [
              const Icon(Icons.text_decrease, size: 22),
              Expanded(
                child: Slider(
                  min: 24,
                  max: 120,
                  divisions: 24,
                  value: _scale,
                  activeColor: AppTheme.blue,
                  label: _scale.round().toString(),
                  semanticFormatterCallback: (v) => 'Text size ${v.round()}',
                  onChanged: (v) {
                    HapticFeedback.selectionClick();
                    setState(() => _scale = v);
                  },
                ),
              ),
              const Icon(Icons.text_increase, size: 30),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
          child: TextField(
            controller: _ctrl,
            minLines: 1,
            maxLines: 3,
            onChanged: (_) => setState(() {}),
            style: const TextStyle(fontSize: 18, color: AppTheme.ink),
            decoration: InputDecoration(
              filled: true,
              fillColor: AppTheme.surface,
              hintText: 'Type or paste text to magnify…',
              hintStyle: TextStyle(
                color: AppTheme.ink.withValues(alpha: 0.6),
                fontSize: 18,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: AppTheme.outline),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: AppTheme.outline),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: AppTheme.blue, width: 2),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
