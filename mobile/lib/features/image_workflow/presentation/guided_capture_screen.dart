import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/image_workflow_models.dart';
import '../services/image_workflow_service.dart';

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

  CameraController? _controller;
  List<CameraDescription> _cameras = [];
  int _camIdx = 0;
  FlashMode _flashMode = FlashMode.off;
  bool _showGrid = true;
  bool _camReady = false;
  bool _busy = false;
  bool _showGuideSheet = true;

  String? _capturedPath;
  WorkflowSlot? _inspectedSlot;

  @override
  void initState() {
    super.initState();
    _initCamera();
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
      if (mounted) setState(() => _camReady = true);
    } catch (_) {}
  }

  @override
  void dispose() {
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
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _showErr('Quality check failed: $e');
    }
  }

  void _retake() {
    setState(() {
      _capturedPath = null;
      _inspectedSlot = null;
    });
  }

  void _showErr(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.slot.captureInstructions;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(
          'IMAGE ${(widget.slot.sequence + 1).toString().padLeft(2, '0')} – ${widget.slot.title}',
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: 'Toggle Grid',
            onPressed: () => setState(() => _showGrid = !_showGrid),
            icon: Icon(_showGrid ? Icons.grid_on : Icons.grid_off),
          ),
          IconButton(
            tooltip: 'Capture Guide',
            onPressed: () => setState(() => _showGuideSheet = !_showGuideSheet),
            icon: Icon(_showGuideSheet ? Icons.info : Icons.info_outline),
          ),
        ],
      ),
      body: _capturedPath != null ? _buildPreviewAndQuality() : _buildCameraView(g),
    );
  }

  Widget _buildCameraView(CaptureGuidance g) {
    return Stack(
      children: [
        if (_camReady && _controller != null)
          Positioned.fill(child: CameraPreview(_controller!))
        else
          const Center(
            child: Text(
              'Camera initializing...\nOr choose a photo from Gallery below.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white70),
            ),
          ),
        if (_showGrid) Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _GridPainter()))),
        if (_showGuideSheet)
          Positioned(
            top: 10,
            left: 12,
            right: 12,
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.94),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Capture Guide · ${widget.project.category}',
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                  const SizedBox(height: 6),
                  _guideLine('Angle', g.angle),
                  _guideLine('Position', g.positioning),
                  _guideLine('Distance', g.distance),
                  _guideLine('Lighting', g.lighting),
                  _guideLine('Background', g.background),
                  _guideLine('Must show', g.mustBeVisible),
                  _guideLine('Avoid', g.avoid),
                ],
              ),
            ),
          ),
        Positioned(
          bottom: 24,
          left: 16,
          right: 16,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              IconButton(
                onPressed: _pickGallery,
                icon: const Icon(Icons.photo_library_outlined, color: Colors.white, size: 28),
              ),
              IconButton(
                onPressed: _toggleFlash,
                icon: Icon(
                  _flashMode == FlashMode.torch
                      ? Icons.flash_on
                      : (_flashMode == FlashMode.auto ? Icons.flash_auto : Icons.flash_off),
                  color: Colors.white,
                  size: 26,
                ),
              ),
              GestureDetector(
                onTap: _capturePhoto,
                child: Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 4),
                    color: Colors.white24,
                  ),
                  child: Center(
                    child: Container(
                      width: 56,
                      height: 56,
                      decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
                    ),
                  ),
                ),
              ),
              IconButton(
                onPressed: _switchCamera,
                icon: const Icon(Icons.cameraswitch_outlined, color: Colors.white, size: 26),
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
          color: Colors.white,
          padding: const EdgeInsets.all(16),
          child: _busy
              ? const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircularProgressIndicator(color: Color(0xFF111111), strokeWidth: 2.5),
                    SizedBox(width: 12),
                    Text('Inspecting blur, lighting & framing...'),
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
                            qr.passed ? Icons.check_circle : Icons.warning_amber_rounded,
                            color: qr.passed ? const Color(0xFF2E6F40) : const Color(0xFFB3261E),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            qr.passed ? 'Quality Check Passed' : 'Quality Check Failed — Retake Recommended',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: qr.passed ? const Color(0xFF2E6F40) : const Color(0xFFB3261E),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${qr.width}x${qr.height}px · Blur ${qr.blurScore.toStringAsFixed(0)} · Brightness ${qr.brightness.toStringAsFixed(0)}',
                        style: const TextStyle(fontSize: 12, color: Color(0xFF666666)),
                      ),
                      ...qr.issues.map((i) => Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text('• $i', style: const TextStyle(color: Color(0xFFB3261E), fontSize: 12.5)),
                          )),
                      ...qr.recommendations.map((r) => Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text('• $r', style: const TextStyle(color: Color(0xFF8A5A00), fontSize: 12.5)),
                          )),
                    ],
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _retake,
                            style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFF111111)),
                            child: const Text('Retake'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton(
                            style: FilledButton.styleFrom(backgroundColor: const Color(0xFF111111)),
                            onPressed: (qr != null && qr.passed)
                                ? () => Navigator.pop(context, _inspectedSlot)
                                : null,
                            child: const Text('Accept Photo'),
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

  Widget _guideLine(String label, String val) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(text: '$label: ', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 11.5)),
            TextSpan(text: val, style: const TextStyle(fontSize: 11.5, color: Color(0xFF333333))),
          ],
        ),
      ),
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
      ..color = Colors.white.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawRect(
      Rect.fromLTRB(size.width * 0.1, size.height * 0.15, size.width * 0.9, size.height * 0.82),
      framePaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
