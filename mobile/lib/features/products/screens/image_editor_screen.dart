import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/localization/language_provider.dart';

/// Exact theme colors specified for camera and image editor:
const Color _kActionRed = Color(0xFFFF2D35);
const Color _kHighlightYellow = Color(0xFFFFD400);
const Color _kDarkControl = Color(0xFF1F1F1F);

class ImageEditorScreen extends StatefulWidget {
  final String imagePath;

  const ImageEditorScreen({
    super.key,
    required this.imagePath,
  });

  @override
  State<ImageEditorScreen> createState() => _ImageEditorScreenState();
}

class _ImageEditorScreenState extends State<ImageEditorScreen> {
  late File _originalFile;
  ui.Image? _decodedImage;
  bool _isLoading = true;
  bool _isSaving = false;

  // Transformations
  int _rotationDegrees = 0; // 0, 90, 180, 270
  bool _flipHorizontal = false;
  bool _flipVertical = false;

  // Aspect ratio & crop: normalized coordinates (0.0 to 1.0)
  String _selectedAspectRatio = 'Free'; // 'Free', '1:1', '4:3', '16:9'
  Rect _cropRect = const Rect.fromLTWH(0.05, 0.05, 0.90, 0.90);

  // Zoom & Pan for fine adjustments
  final TransformationController _transformController = TransformationController();

  @override
  void initState() {
    super.initState();
    _originalFile = File(widget.imagePath);
    _loadImage();
  }

  @override
  void dispose() {
    _transformController.dispose();
    super.dispose();
  }

  Future<void> _loadImage() async {
    try {
      final bytes = await _originalFile.readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      if (mounted) {
        setState(() {
          _decodedImage = frame.image;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        Navigator.pop(context);
      }
    }
  }

  void _resetAll() {
    setState(() {
      _rotationDegrees = 0;
      _flipHorizontal = false;
      _flipVertical = false;
      _selectedAspectRatio = 'Free';
      _cropRect = const Rect.fromLTWH(0.05, 0.05, 0.90, 0.90);
      _transformController.value = Matrix4.identity();
    });
  }

  void _rotateClockwise() {
    setState(() {
      _rotationDegrees = (_rotationDegrees + 90) % 360;
    });
  }

  void _rotateCounterClockwise() {
    setState(() {
      _rotationDegrees = (_rotationDegrees - 90 + 360) % 360;
    });
  }

  void _toggleFlipHorizontal() {
    setState(() {
      _flipHorizontal = !_flipHorizontal;
    });
  }

  void _toggleFlipVertical() {
    setState(() {
      _flipVertical = !_flipVertical;
    });
  }

  void _setAspectRatio(String ratio) {
    setState(() {
      _selectedAspectRatio = ratio;
      double targetRatio = 1.0;
      if (ratio == '1:1') {
        targetRatio = 1.0;
      } else if (ratio == '4:3') {
        targetRatio = 4.0 / 3.0;
      } else if (ratio == '16:9') {
        targetRatio = 16.0 / 9.0;
      } else {
        // Free
        return;
      }

      // Adjust crop rect centered to fit target ratio
      double w = 0.85;
      double h = w / targetRatio;
      if (h > 0.85) {
        h = 0.85;
        w = h * targetRatio;
      }
      final left = (1.0 - w) / 2.0;
      final top = (1.0 - h) / 2.0;
      _cropRect = Rect.fromLTWH(left, top, w, h);
    });
  }

  Future<void> _applyAndSave() async {
    if (_decodedImage == null || _isSaving) return;
    setState(() => _isSaving = true);

    try {
      final srcImage = _decodedImage!;
      final double srcWidth = srcImage.width.toDouble();
      final double srcHeight = srcImage.height.toDouble();

      final bool isSwapped = (_rotationDegrees % 180 != 0);
      final double transformedWidth = isSwapped ? srcHeight : srcWidth;
      final double transformedHeight = isSwapped ? srcWidth : srcHeight;

      final double cropX = (_cropRect.left * transformedWidth).clamp(0.0, transformedWidth);
      final double cropY = (_cropRect.top * transformedHeight).clamp(0.0, transformedHeight);
      final double cropW = (_cropRect.width * transformedWidth).clamp(1.0, transformedWidth - cropX);
      final double cropH = (_cropRect.height * transformedHeight).clamp(1.0, transformedHeight - cropY);

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, cropW, cropH));

      // Translate so crop origin is at (0, 0)
      canvas.translate(-cropX, -cropY);

      // Apply transformations around center
      canvas.translate(transformedWidth / 2, transformedHeight / 2);
      if (_flipHorizontal) canvas.scale(-1.0, 1.0);
      if (_flipVertical) canvas.scale(1.0, -1.0);
      if (_rotationDegrees != 0) {
        canvas.rotate((_rotationDegrees * math.pi) / 180.0);
      }

      canvas.drawImage(
        srcImage,
        Offset(-srcWidth / 2, -srcHeight / 2),
        Paint()..filterQuality = FilterQuality.high,
      );

      final picture = recorder.endRecording();
      final finalImage = await picture.toImage(cropW.round(), cropH.round());
      final byteData = await finalImage.toByteData(format: ui.ImageByteFormat.png);
      final pngBytes = byteData!.buffer.asUint8List();

      final tempDir = await getTemporaryDirectory();
      final outputPath = '${tempDir.path}/edited_rackai_${DateTime.now().millisecondsSinceEpoch}.png';
      final file = File(outputPath);
      await file.writeAsBytes(pngBytes);

      if (mounted) {
        Navigator.pop(context, outputPath);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to process edited image. Please try again.'),
            backgroundColor: _kDarkControl,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = LanguageProvider.of(context);

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator(color: _kHighlightYellow))
            : Column(
                children: [
                  _buildTopBar(lang),
                  Expanded(child: _buildCenterPreview()),
                  _buildBottomControls(lang),
                ],
              ),
      ),
    );
  }

  Widget _buildTopBar(LanguageProvider lang) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppDimensions.md, vertical: 8),
      color: Colors.black,
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.pop(context, null),
            icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 22),
          ),
          const SizedBox(width: 8),
          Text(
            lang.t('editImage'),
            style: AppTextStyles.titleMedium.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
          const Spacer(),
          TextButton.icon(
            onPressed: _resetAll,
            icon: const Icon(Icons.restart_alt_rounded, color: _kHighlightYellow, size: 18),
            label: Text(
              lang.t('reset'),
              style: const TextStyle(
                color: _kHighlightYellow,
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCenterPreview() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double boxWidth = constraints.maxWidth;
        final double boxHeight = constraints.maxHeight;

        return Stack(
          alignment: Alignment.center,
          children: [
            // Rotated, flipped, scaled image preview
            ClipRect(
              child: InteractiveViewer(
                transformationController: _transformController,
                minScale: 0.8,
                maxScale: 3.5,
                child: Center(
                  child: Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.identity()
                      ..scale(_flipHorizontal ? -1.0 : 1.0, _flipVertical ? -1.0 : 1.0, 1.0)
                      ..rotateZ((_rotationDegrees * math.pi) / 180.0),
                    child: Image.file(
                      _originalFile,
                      fit: BoxFit.contain,
                      width: boxWidth * 0.95,
                      height: boxHeight * 0.95,
                    ),
                  ),
                ),
              ),
            ),

            // Interactive Crop Box & Handles
            Positioned.fill(
              child: _buildCropOverlay(boxWidth, boxHeight),
            ),

            // Saving Indicator
            if (_isSaving)
              Container(
                color: Colors.black.withValues(alpha: 0.7),
                child: const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(color: _kHighlightYellow),
                      SizedBox(height: 16),
                      Text(
                        'Applying edits...',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildCropOverlay(double width, double height) {
    final double left = _cropRect.left * width;
    final double top = _cropRect.top * height;
    final double w = _cropRect.width * width;
    final double h = _cropRect.height * height;

    return Stack(
      children: [
        // Darkened mask outside crop box
        CustomPaint(
          size: Size(width, height),
          painter: _CropMaskPainter(rect: Rect.fromLTWH(left, top, w, h)),
        ),

        // Draggable Crop Area
        Positioned(
          left: left,
          top: top,
          width: w,
          height: h,
          child: GestureDetector(
            onPanUpdate: (details) {
              setState(() {
                final double dLeft = details.delta.dx / width;
                final double dTop = details.delta.dy / height;
                final newLeft = (_cropRect.left + dLeft).clamp(0.0, 1.0 - _cropRect.width);
                final newTop = (_cropRect.top + dTop).clamp(0.0, 1.0 - _cropRect.height);
                _cropRect = Rect.fromLTWH(newLeft, newTop, _cropRect.width, _cropRect.height);
              });
            },
            child: Container(
              decoration: BoxDecoration(
                border: Border.all(color: _kHighlightYellow, width: 1.8),
              ),
              child: Stack(
                children: [
                  // Rule of thirds lines
                  CustomPaint(
                    size: Size(w, h),
                    painter: _GridLinesPainter(),
                  ),
                ],
              ),
            ),
          ),
        ),

        // Corner Handles
        _buildCornerHandle(
          left: left - 12,
          top: top - 12,
          onDrag: (dx, dy) => _resizeCrop(dx, dy, width, height, isTop: true, isLeft: true),
        ),
        _buildCornerHandle(
          left: left + w - 12,
          top: top - 12,
          onDrag: (dx, dy) => _resizeCrop(dx, dy, width, height, isTop: true, isLeft: false),
        ),
        _buildCornerHandle(
          left: left - 12,
          top: top + h - 12,
          onDrag: (dx, dy) => _resizeCrop(dx, dy, width, height, isTop: false, isLeft: true),
        ),
        _buildCornerHandle(
          left: left + w - 12,
          top: top + h - 12,
          onDrag: (dx, dy) => _resizeCrop(dx, dy, width, height, isTop: false, isLeft: false),
        ),
      ],
    );
  }

  void _resizeCrop(
    double dx,
    double dy,
    double screenW,
    double screenH, {
    required bool isTop,
    required bool isLeft,
  }) {
    setState(() {
      final double ndx = dx / screenW;
      final double ndy = dy / screenH;

      double newLeft = _cropRect.left;
      double newTop = _cropRect.top;
      double newRight = _cropRect.right;
      double newBottom = _cropRect.bottom;

      if (isLeft) {
        newLeft = (newLeft + ndx).clamp(0.0, newRight - 0.15);
      } else {
        newRight = (newRight + ndx).clamp(newLeft + 0.15, 1.0);
      }

      if (isTop) {
        newTop = (newTop + ndy).clamp(0.0, newBottom - 0.15);
      } else {
        newBottom = (newBottom + ndy).clamp(newTop + 0.15, 1.0);
      }

      _cropRect = Rect.fromLTRB(newLeft, newTop, newRight, newBottom);
    });
  }

  Widget _buildCornerHandle({
    required double left,
    required double top,
    required Function(double dx, double dy) onDrag,
  }) {
    return Positioned(
      left: left,
      top: top,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanUpdate: (details) => onDrag(details.delta.dx, details.delta.dy),
        child: Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: _kHighlightYellow,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 2.5),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.5),
                blurRadius: 4,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBottomControls(LanguageProvider lang) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      decoration: BoxDecoration(
        color: _kDarkControl.withValues(alpha: 0.95),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Aspect Ratio Selector
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildAspectButton('Free'),
              const SizedBox(width: 8),
              _buildAspectButton('1:1'),
              const SizedBox(width: 8),
              _buildAspectButton('4:3'),
              const SizedBox(width: 8),
              _buildAspectButton('16:9'),
            ],
          ),
          const SizedBox(height: 14),

          // Transformation Actions: Rotate, Flip
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildToolIconButton(
                icon: Icons.rotate_left_rounded,
                label: '-90°',
                onTap: _rotateCounterClockwise,
              ),
              _buildToolIconButton(
                icon: Icons.rotate_right_rounded,
                label: '+90°',
                onTap: _rotateClockwise,
              ),
              _buildToolIconButton(
                icon: Icons.flip_rounded,
                label: 'Flip H',
                isActive: _flipHorizontal,
                onTap: _toggleFlipHorizontal,
              ),
              _buildToolIconButton(
                icon: Icons.swap_vert_rounded,
                label: 'Flip V',
                isActive: _flipVertical,
                onTap: _toggleFlipVertical,
              ),
            ],
          ),
          const SizedBox(height: 18),

          // AI Background Studio Action
          SizedBox(
            width: double.infinity,
            height: 42,
            child: OutlinedButton.icon(
              onPressed: () async {
                final result = await Navigator.pushNamed(
                  context,
                  AppRoutes.productBackgroundStudio,
                  arguments: widget.imagePath,
                );
                if (result is Map<String, dynamic> && mounted) {
                  final savedPath = (result['primaryImagePath'] ?? result['imagePath']) as String?;
                  if (savedPath != null) {
                    Navigator.pop(context, savedPath);
                  }
                }
              },
              icon: const Icon(Icons.auto_awesome_rounded, color: _kHighlightYellow, size: 16),
              label: const Text(
                'AI Product Background Studio',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
              ),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: _kHighlightYellow),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Action Buttons: Cancel vs Apply
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context, null),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: BorderSide(color: Colors.white.withValues(alpha: 0.3)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: Text(
                      lang.t('cancel'),
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: ElevatedButton(
                    onPressed: _isSaving ? null : _applyAndSave,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _kActionRed,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.check_rounded, color: Colors.white, size: 20),
                        const SizedBox(width: 6),
                        Text(
                          lang.t('apply'),
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAspectButton(String label) {
    final bool isSelected = _selectedAspectRatio == label;
    return GestureDetector(
      onTap: () => _setAspectRatio(label),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? _kHighlightYellow : Colors.white.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? _kHighlightYellow : Colors.white.withValues(alpha: 0.2),
            width: 1.2,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? _kDarkControl : Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 13,
          ),
        ),
      ),
    );
  }

  Widget _buildToolIconButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool isActive = false,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: isActive
                  ? _kHighlightYellow.withValues(alpha: 0.25)
                  : Colors.white.withValues(alpha: 0.08),
              shape: BoxShape.circle,
              border: Border.all(
                color: isActive ? _kHighlightYellow : Colors.white.withValues(alpha: 0.15),
                width: 1.2,
              ),
            ),
            child: Icon(
              icon,
              color: isActive ? _kHighlightYellow : Colors.white,
              size: 22,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              color: isActive ? _kHighlightYellow : Colors.white70,
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _CropMaskPainter extends CustomPainter {
  final Rect rect;

  _CropMaskPainter({required this.rect});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.black.withValues(alpha: 0.65)
      ..style = PaintingStyle.fill;

    final backgroundPath = Path()..addRect(Rect.fromLTWH(0, 0, size.width, size.height));
    final cropPath = Path()..addRect(rect);
    final combinedPath = Path.combine(PathOperation.difference, backgroundPath, cropPath);

    canvas.drawPath(combinedPath, paint);
  }

  @override
  bool shouldRepaint(covariant _CropMaskPainter oldDelegate) => oldDelegate.rect != rect;
}

class _GridLinesPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.3)
      ..strokeWidth = 0.8;

    // Horizontal thirds
    canvas.drawLine(Offset(0, size.height / 3), Offset(size.width, size.height / 3), paint);
    canvas.drawLine(Offset(0, 2 * size.height / 3), Offset(size.width, 2 * size.height / 3), paint);

    // Vertical thirds
    canvas.drawLine(Offset(size.width / 3, 0), Offset(size.width / 3, size.height), paint);
    canvas.drawLine(Offset(2 * size.width / 3, 0), Offset(2 * size.width / 3, size.height), paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
