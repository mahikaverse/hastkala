import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_dimensions.dart';
import '../../app/theme/app_text_styles.dart';

/// Pure-Flutter free-hand & aspect-ratio image cropper.
/// Returns the cropped [String] file path when confirmed, or `null` if cancelled.
class ImageCropScreen extends StatefulWidget {
  final String imagePath;
  final bool allowSkip;

  const ImageCropScreen({
    super.key,
    required this.imagePath,
    this.allowSkip = true,
  });

  @override
  State<ImageCropScreen> createState() => _ImageCropScreenState();
}

enum _CropAspect { free, square, fourThree, sixteenNine }

class _ImageCropScreenState extends State<ImageCropScreen> {
  ui.Image? _uiImage;
  bool _isLoading = true;
  bool _isSaving = false;
  _CropAspect _aspect = _CropAspect.free;

  /// Normalized crop rect in [0..1] image coordinates
  Rect _cropRect = const Rect.fromLTRB(0.08, 0.08, 0.92, 0.92);
  int? _activeHandle; // 0=TL, 1=TR, 2=BL, 3=BR, 4=move

  @override
  void initState() {
    super.initState();
    _loadImage();
  }

  Future<void> _loadImage() async {
    try {
      final bytes = await File(widget.imagePath).readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      if (!mounted) return;
      setState(() {
        _uiImage = frame.image;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  void _setAspect(_CropAspect aspect) {
    setState(() {
      _aspect = aspect;
      if (aspect == _CropAspect.free || _uiImage == null) return;
      final imgRatio = _uiImage!.width / _uiImage!.height;
      final targetRatio = switch (aspect) {
        _CropAspect.square => 1.0,
        _CropAspect.fourThree => 4 / 3,
        _CropAspect.sixteenNine => 16 / 9,
        _CropAspect.free => imgRatio,
      };
      // Fit centered rect in normalized [0..1] coords
      double w = 0.84;
      double h = (w * imgRatio) / targetRatio;
      if (h > 0.84) {
        h = 0.84;
        w = (h * targetRatio) / imgRatio;
      }
      final left = (1.0 - w) / 2;
      final top = (1.0 - h) / 2;
      _cropRect = Rect.fromLTWH(left, top, w, h);
    });
  }

  Future<void> _cropAndReturn() async {
    if (_uiImage == null || _isSaving) return;
    setState(() => _isSaving = true);
    try {
      final img = _uiImage!;
      final srcRect = Rect.fromLTRB(
        (_cropRect.left * img.width).clamp(0, img.width - 1).toDouble(),
        (_cropRect.top * img.height).clamp(0, img.height - 1).toDouble(),
        (_cropRect.right * img.width).clamp(1, img.width).toDouble(),
        (_cropRect.bottom * img.height).clamp(1, img.height).toDouble(),
      );

      final outW = math.max(1, srcRect.width.round());
      final outH = math.max(1, srcRect.height.round());

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawImageRect(
        img,
        srcRect,
        Rect.fromLTWH(0, 0, outW.toDouble(), outH.toDouble()),
        Paint()..filterQuality = FilterQuality.high,
      );
      final picture = recorder.endRecording();
      final croppedImg = await picture.toImage(outW, outH);
      final byteData = await croppedImg.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) throw Exception('Failed to encode cropped image');

      final Uint8List pngBytes = byteData.buffer.asUint8List();
      final outFile = File(
        '${Directory.systemTemp.path}/hastkala_crop_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await outFile.writeAsBytes(pngBytes);

      if (!mounted) return;
      Navigator.pop(context, outFile.path);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not crop image: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: AppColors.brown,
        foregroundColor: AppColors.cream,
        title: const Text('Crop Product Photo'),
        actions: [
          if (widget.allowSkip)
            TextButton(
              onPressed: _isSaving ? null : () => Navigator.pop(context, widget.imagePath),
              child: const Text(
                'Skip',
                style: TextStyle(color: AppColors.cream, fontWeight: FontWeight.w600),
              ),
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppColors.terracotta))
          : _uiImage == null
              ? const Center(
                  child: Text(
                    'Failed to load image',
                    style: TextStyle(color: Colors.white),
                  ),
                )
              : Column(
                  children: [
                    Expanded(
                      child: Center(
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final img = _uiImage!;
                            final imgAspect = img.width / img.height;
                            final boxAspect = constraints.maxWidth / constraints.maxHeight;
                            double dispW, dispH;
                            if (imgAspect > boxAspect) {
                              dispW = constraints.maxWidth - 24;
                              dispH = dispW / imgAspect;
                            } else {
                              dispH = constraints.maxHeight - 24;
                              dispW = dispH * imgAspect;
                            }

                            return SizedBox(
                              width: dispW,
                              height: dispH,
                              child: GestureDetector(
                                onPanStart: (d) => _onPanStart(d.localPosition, dispW, dispH),
                                onPanUpdate: (d) => _onPanUpdate(d.delta, dispW, dispH),
                                onPanEnd: (_) => _activeHandle = null,
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    Image.file(File(widget.imagePath), fit: BoxFit.fill),
                                    CustomPaint(
                                      painter: _CropOverlayPainter(_cropRect),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    Container(
                      color: const Color(0xFF1A1412),
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                      child: SafeArea(
                        top: false,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              children: [
                                _aspectChip('Free', _CropAspect.free),
                                _aspectChip('1:1', _CropAspect.square),
                                _aspectChip('4:3', _CropAspect.fourThree),
                                _aspectChip('16:9', _CropAspect.sixteenNine),
                              ],
                            ),
                            const SizedBox(height: 14),
                            SizedBox(
                              width: double.infinity,
                              height: 48,
                              child: ElevatedButton.icon(
                                onPressed: _isSaving ? null : _cropAndReturn,
                                icon: _isSaving
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Icon(Icons.crop_rounded),
                                label: Text(
                                  _isSaving ? 'Cropping...' : 'Crop & Continue',
                                  style: AppTextStyles.buttonMedium.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.terracotta,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
    );
  }

  Widget _aspectChip(String label, _CropAspect aspect) {
    final selected = _aspect == aspect;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => _setAspect(aspect),
      selectedColor: AppColors.terracotta,
      backgroundColor: Colors.white12,
      labelStyle: TextStyle(
        color: selected ? Colors.white : Colors.white70,
        fontWeight: FontWeight.bold,
        fontSize: 12,
      ),
      side: BorderSide.none,
    );
  }

  void _onPanStart(Offset pos, double w, double h) {
    final nx = pos.dx / w;
    final ny = pos.dy / h;
    const hitRadius = 0.09;
    final corners = [
      _cropRect.topLeft,
      _cropRect.topRight,
      _cropRect.bottomLeft,
      _cropRect.bottomRight,
    ];
    for (int i = 0; i < corners.length; i++) {
      if ((Offset(nx, ny) - corners[i]).distance <= hitRadius) {
        _activeHandle = i;
        return;
      }
    }
    if (_cropRect.contains(Offset(nx, ny))) {
      _activeHandle = 4;
    } else {
      _activeHandle = null;
    }
  }

  void _onPanUpdate(Offset delta, double w, double h) {
    if (_activeHandle == null) return;
    final dx = delta.dx / w;
    final dy = delta.dy / h;
    const minSize = 0.12;

    setState(() {
      double l = _cropRect.left;
      double t = _cropRect.top;
      double r = _cropRect.right;
      double b = _cropRect.bottom;

      if (_activeHandle == 4) {
        final width = r - l;
        final height = b - t;
        l = (l + dx).clamp(0.0, 1.0 - width);
        t = (t + dy).clamp(0.0, 1.0 - height);
        r = l + width;
        b = t + height;
      } else {
        if (_activeHandle == 0 || _activeHandle == 2) {
          l = (l + dx).clamp(0.0, r - minSize);
        }
        if (_activeHandle == 1 || _activeHandle == 3) {
          r = (r + dx).clamp(l + minSize, 1.0);
        }
        if (_activeHandle == 0 || _activeHandle == 1) {
          t = (t + dy).clamp(0.0, b - minSize);
        }
        if (_activeHandle == 2 || _activeHandle == 3) {
          b = (b + dy).clamp(t + minSize, 1.0);
        }
        _aspect = _CropAspect.free;
      }
      _cropRect = Rect.fromLTRB(l, t, r, b);
    });
  }
}

class _CropOverlayPainter extends CustomPainter {
  final Rect cropRect;
  const _CropOverlayPainter(this.cropRect);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTRB(
      cropRect.left * size.width,
      cropRect.top * size.height,
      cropRect.right * size.width,
      cropRect.bottom * size.height,
    );

    final overlayPaint = Paint()..color = Colors.black.withValues(alpha: 0.55);
    final outer = Path()..addRect(Offset.zero & size);
    final inner = Path()..addRect(rect);
    canvas.drawPath(Path.combine(PathOperation.difference, outer, inner), overlayPaint);

    final borderPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawRect(rect, borderPaint);

    // Grid thirds
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.35)
      ..strokeWidth = 0.8;
    for (int i = 1; i <= 2; i++) {
      final gx = rect.left + rect.width * (i / 3);
      final gy = rect.top + rect.height * (i / 3);
      canvas.drawLine(Offset(gx, rect.top), Offset(gx, rect.bottom), gridPaint);
      canvas.drawLine(Offset(rect.left, gy), Offset(rect.right, gy), gridPaint);
    }

    // Corner handles
    final handlePaint = Paint()..color = AppColors.terracotta;
    for (final c in [rect.topLeft, rect.topRight, rect.bottomLeft, rect.bottomRight]) {
      canvas.drawCircle(c, 8, handlePaint);
      canvas.drawCircle(c, 8, borderPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _CropOverlayPainter oldDelegate) =>
      oldDelegate.cropRect != cropRect;
}
