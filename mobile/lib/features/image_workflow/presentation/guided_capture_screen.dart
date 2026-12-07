import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/localization/language_provider.dart';
import '../../../core/widgets/dual_language_selector_sheet.dart';
import '../../../core/widgets/voice_mute_button.dart';
import '../models/image_workflow_models.dart';
import '../services/image_workflow_service.dart';
import '../services/workflow_voice_service.dart';

class GuidedCaptureScreen extends StatefulWidget {
  final WorkflowProject project;
  final WorkflowSlot slot;

  const GuidedCaptureScreen({
    super.key,
    required this.project,
    required this.slot,
  });

  @override
  State<GuidedCaptureScreen> createState() => _GuidedCaptureScreenState();
}

class _GuidedCaptureScreenState extends State<GuidedCaptureScreen> {
  final _service = ImageWorkflowService();
  final _voice = WorkflowVoiceService();

  bool get _isUiHindi =>
      (LanguageProvider.maybeOf(context)?.langCode ?? 'en') == 'hi';

  CameraController? _controller;
  List<CameraDescription> _cameras = [];
  int _camIdx = 0;
  FlashMode _flashMode = FlashMode.off;
  bool _showGrid = true;
  bool _camReady = false;
  bool _busy = false;
  bool _listening = false;
  double _minZoom = 1.0;
  double _maxZoom = 1.0;
  double _currentZoom = 1.0;
  double _baseZoom = 1.0;

  String? _capturedPath;
  WorkflowSlot? _inspectedSlot;

  @override
  void initState() {
    super.initState();
    _initVoiceAndCamera();
  }

  Future<void> _initVoiceAndCamera() async {
    await _voice.init();
    await _voice.speakForRole(widget.slot.role);
    await _initCamera();
  }

  Future<void> _initCamera() async {
    try {
      _cameras = await availableCameras();
      if (_cameras.isEmpty) return;
      await _startController(_cameras[_camIdx]);
    } catch (_) {}
  }

  Future<void> _startController(CameraDescription desc) async {
    await _controller?.dispose();
    final ctrl = CameraController(desc, ResolutionPreset.high, enableAudio: false);
    _controller = ctrl;
    try {
      await ctrl.initialize();
      await ctrl.setFlashMode(_flashMode);
      _minZoom = await ctrl.getMinZoomLevel();
      _maxZoom = await ctrl.getMaxZoomLevel();
      _currentZoom = _minZoom;
      if (mounted) setState(() => _camReady = true);
    } catch (_) {}
  }

  @override
  void dispose() {
    _voice.stop();
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _toggleFlash() async {
    final next = _flashMode == FlashMode.off
        ? FlashMode.auto
        : (_flashMode == FlashMode.auto ? FlashMode.torch : FlashMode.off);
    setState(() => _flashMode = next);
    try {
      await _controller?.setFlashMode(next);
    } catch (_) {}
  }

  Future<void> _switchCamera() async {
    if (_cameras.length < 2) return;
    setState(() {
      _camReady = false;
      _camIdx = (_camIdx + 1) % _cameras.length;
    });
    await _startController(_cameras[_camIdx]);
  }

  Future<void> _capturePhoto() async {
    if (_controller == null || !_controller!.value.isInitialized || _busy) return;
    try {
      final file = await _controller!.takePicture();
      await _inspectFile(file.path);
    } catch (e) {
      _showErr('Capture failed: $e');
    }
  }

  Future<void> _pickGallery() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 95);
    if (picked == null) return;
    await _inspectFile(picked.path);
  }

  Future<void> _inspectFile(String path) async {
    setState(() {
      _capturedPath = path;
      _busy = true;
    });
    try {
      final updatedProj = await _service.uploadSlotPhoto(
        projectId: widget.project.id,
        slotId: widget.slot.id,
        filePath: path,
      );
      final updatedSlot = updatedProj.slots.firstWhere((s) => s.id == widget.slot.id);
      if (!mounted) return;
      setState(() {
        _inspectedSlot = updatedSlot;
        _busy = false;
      });
      final qr = updatedSlot.qualityReport;
      if (qr != null) {
        await _voice.speakQualityFeedback(qr.passed, qr.issues);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _showErr('Photo check failed: $e');
    }
  }

  Future<void> _startVoiceCommand() async {
    setState(() => _listening = true);
    await _voice.listenForCommand(
      onCommand: (cmd) async {
        if (!mounted) return;
        setState(() => _listening = false);
        switch (cmd) {
          case VoiceStudioCommand.takePhoto:
            if (_capturedPath == null) await _capturePhoto();
            break;
          case VoiceStudioCommand.retake:
            _retake();
            break;
          case VoiceStudioCommand.openGallery:
            await _pickGallery();
            break;
          case VoiceStudioCommand.approve:
            if (_inspectedSlot?.qualityReport?.passed == true) {
              Navigator.pop(context, _inspectedSlot);
            }
            break;
          default:
            break;
        }
      },
      onError: (msg) {
        if (mounted) setState(() => _listening = false);
        _showErr(msg);
      },
    );
  }

  void _retake() {
    setState(() {
      _capturedPath = null;
      _inspectedSlot = null;
    });
    _voice.speakForRole(widget.slot.role);
  }

  void _showErr(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(
          '${(widget.slot.sequence + 1).toString().padLeft(2, '0')} · ${widget.slot.title}',
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        actions: [
          InkWell(
            onTap: () async {
              await DualLanguageSelectorSheet.show(context);
              if (mounted) {
                setState(() {});
                await _voice.speakForRole(widget.slot.role);
              }
            },
            borderRadius: BorderRadius.circular(20),
            child: Container(
              margin: const EdgeInsets.symmetric(vertical: 10),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white12,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white30),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.record_voice_over_rounded, color: Colors.white, size: 15),
                  const SizedBox(width: 5),
                  Text(
                    LanguageProvider.maybeOf(context)?.currentAiVoiceLanguage.nativeName ??
                        (_voice.isHindi ? 'हिंदी' : 'English'),
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
          const VoiceMuteButton(color: Colors.white),
          IconButton(
            tooltip: 'Replay Voice',
            onPressed: _voice.replay,
            icon: const Icon(Icons.volume_up_rounded),
          ),
          IconButton(
            tooltip: 'Voice Command',
            onPressed: _listening ? null : _startVoiceCommand,
            icon: Icon(_listening ? Icons.mic : Icons.mic_none_rounded,
                color: _listening ? Colors.greenAccent : Colors.white),
          ),
          IconButton(
            tooltip: 'Toggle Grid',
            onPressed: () => setState(() => _showGrid = !_showGrid),
            icon: Icon(_showGrid ? Icons.grid_on : Icons.grid_off),
          ),
        ],
      ),
      body: _capturedPath != null ? _buildPreviewAndQuality() : _buildCameraView(),
    );
  }

  Widget _buildCameraView() {
    final promptText = _voice.rolePromptText(widget.slot.role);
    return Stack(
      children: [
        if (_camReady && _controller != null)
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onScaleStart: (_) => _baseZoom = _currentZoom,
              onScaleUpdate: (details) async {
                if (_maxZoom <= _minZoom) return;
                final next = (_baseZoom * details.scale).clamp(_minZoom, _maxZoom);
                if ((next - _currentZoom).abs() < 0.02) return;
                setState(() => _currentZoom = next);
                try {
                  await _controller?.setZoomLevel(next);
                } catch (_) {}
              },
              child: CameraPreview(_controller!),
            ),
          )
        else
          Center(
            child: Text(
              _isUiHindi
                  ? 'कैमरा शुरू हो रहा है...\nया नीचे गैलरी बटन दबाएं।'
                  : 'Camera starting...\nOr tap Gallery below.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70, fontSize: 15),
            ),
          ),
        if (_camReady && _maxZoom > _minZoom)
          Positioned(
            bottom: 118,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.brown.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  '${_currentZoom.toStringAsFixed(1)}x',
                  style: const TextStyle(color: AppColors.cream, fontWeight: FontWeight.w700, fontSize: 12.5),
                ),
              ),
            ),
          ),
        if (_showGrid) Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _GridPainter()))),
        Positioned(
          top: 12,
          left: 12,
          right: 12,
          child: InkWell(
            onTap: _voice.replay,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.94),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  const CircleAvatar(
                    radius: 18,
                    backgroundColor: Color(0xFF111111),
                    child: Icon(Icons.volume_up_rounded, color: Colors.white, size: 18),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      promptText,
                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: Color(0xFF111111)),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.pause_circle_outline, color: Color(0xFF111111)),
                    onPressed: _voice.pauseOrResume,
                  ),
                ],
              ),
            ),
          ),
        ),
        Positioned(
          bottom: 26,
          left: 16,
          right: 16,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              IconButton(
                onPressed: _pickGallery,
                icon: const Icon(Icons.photo_library_rounded, color: Colors.white, size: 32),
              ),
              IconButton(
                onPressed: _toggleFlash,
                icon: Icon(
                  _flashMode == FlashMode.torch
                      ? Icons.flash_on
                      : (_flashMode == FlashMode.auto ? Icons.flash_auto : Icons.flash_off),
                  color: Colors.white,
                  size: 28,
                ),
              ),
              GestureDetector(
                onTap: _capturePhoto,
                child: Container(
                  width: 78,
                  height: 78,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 4),
                    color: Colors.white24,
                  ),
                  child: Center(
                    child: Container(
                      width: 60,
                      height: 60,
                      decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
                    ),
                  ),
                ),
              ),
              IconButton(
                onPressed: _switchCamera,
                icon: const Icon(Icons.cameraswitch_rounded, color: Colors.white, size: 28),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPreviewAndQuality() {
    final qr = _inspectedSlot?.qualityReport;
    return Column(
      children: [
        Expanded(
          child: Container(
            color: const Color(0xFF151515),
            child: Center(child: Image.file(File(_capturedPath!), fit: BoxFit.contain)),
          ),
        ),
        Container(
          width: double.infinity,
          color: AppColors.background,
          padding: const EdgeInsets.all(18),
          child: _busy
              ? Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const CircularProgressIndicator(color: AppColors.brown, strokeWidth: 2.5),
                    const SizedBox(width: 12),
                    Text(_isUiHindi ? 'फोटो की जांच हो रही है...' : 'Checking photo clarity & light...'),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (qr != null) ...[
                      Row(
                        children: [
                          Icon(
                            qr.passed ? Icons.check_circle_rounded : Icons.warning_amber_rounded,
                            size: 26,
                            color: qr.passed ? AppColors.oliveGreen : AppColors.error,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              qr.passed
                                  ? (_isUiHindi ? 'फोटो बिल्कुल साफ है!' : 'Photo looks great!')
                                  : (_isUiHindi ? 'कृपया दोबारा फोटो लें' : 'Please retake this photo'),
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: qr.passed ? AppColors.oliveGreen : AppColors.error,
                              ),
                            ),
                          ),
                        ],
                      ),
                      ...qr.issues.map((i) => Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text('• $i', style: const TextStyle(color: AppColors.error, fontSize: 13)),
                          )),
                    ],
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _retake,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.brown,
                              side: const BorderSide(color: AppColors.brown),
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                            icon: const Icon(Icons.refresh_rounded),
                            label: Text(_isUiHindi ? 'दोबारा लें' : 'Retake'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.oliveGreen,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                            onPressed: (qr != null && qr.passed)
                                ? () => Navigator.pop(context, _inspectedSlot)
                                : null,
                            icon: const Icon(Icons.check_rounded),
                            label: Text(_isUiHindi ? 'यह फोटो रखें' : 'Use Photo'),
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

class _GridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.35)
      ..strokeWidth = 1;
    for (int i = 1; i <= 2; i++) {
      final dx = size.width * i / 3;
      final dy = size.height * i / 3;
      canvas.drawLine(Offset(dx, 0), Offset(dx, size.height), paint);
      canvas.drawLine(Offset(0, dy), Offset(size.width, dy), paint);
    }
    final framePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.65)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawRect(
      Rect.fromLTRB(size.width * 0.1, size.height * 0.16, size.width * 0.9, size.height * 0.80),
      framePaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
