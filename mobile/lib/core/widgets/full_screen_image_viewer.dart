import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../app/theme/app_colors.dart';
import 'adaptive_product_image.dart';
import 'image_crop_screen.dart';

/// Full-screen interactive image viewer with free-hand pinch/pan zoom
/// and an optional Crop/Edit button.
class FullScreenImageViewer extends StatefulWidget {
  final String imageUrl;
  final ValueChanged<String>? onImageCropped;

  const FullScreenImageViewer({
    super.key,
    required this.imageUrl,
    this.onImageCropped,
  });

  @override
  State<FullScreenImageViewer> createState() => _FullScreenImageViewerState();
}

class _FullScreenImageViewerState extends State<FullScreenImageViewer> {
  final TransformationController _transformCtrl = TransformationController();
  late String _currentImage;
  bool _preparingCrop = false;

  @override
  void initState() {
    super.initState();
    _currentImage = widget.imageUrl;
  }

  @override
  void dispose() {
    _transformCtrl.dispose();
    super.dispose();
  }

  Future<void> _openCrop() async {
    if (_preparingCrop) return;
    setState(() => _preparingCrop = true);
    try {
      String? localPath;
      if (_currentImage.startsWith('data:')) {
        final b64 = _currentImage.contains(',') ? _currentImage.split(',').last : _currentImage;
        final bytes = base64Decode(b64);
        final tmp = File('${Directory.systemTemp.path}/hastkala_view_${DateTime.now().millisecondsSinceEpoch}.jpg');
        await tmp.writeAsBytes(bytes);
        localPath = tmp.path;
      } else if (_currentImage.startsWith('http')) {
        final resp = await http.get(Uri.parse(_currentImage)).timeout(const Duration(seconds: 15));
        if (resp.statusCode == 200) {
          final tmp = File('${Directory.systemTemp.path}/hastkala_view_${DateTime.now().millisecondsSinceEpoch}.jpg');
          await tmp.writeAsBytes(resp.bodyBytes);
          localPath = tmp.path;
        }
      } else if (File(_currentImage).existsSync()) {
        localPath = _currentImage;
      }

      if (!mounted) return;
      setState(() => _preparingCrop = false);

      if (localPath == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not load image for cropping')),
        );
        return;
      }

      final croppedPath = await Navigator.push<String>(
        context,
        MaterialPageRoute(
          builder: (_) => ImageCropScreen(imagePath: localPath!, allowSkip: false),
        ),
      );
      if (croppedPath != null && mounted) {
        setState(() {
          _currentImage = croppedPath;
          _transformCtrl.value = Matrix4.identity();
        });
        widget.onImageCropped?.call(croppedPath);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _preparingCrop = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Crop failed: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black87,
        foregroundColor: Colors.white,
        title: const Text('Product Photo'),
        actions: [
          IconButton(
            onPressed: () => _transformCtrl.value = Matrix4.identity(),
            icon: const Icon(Icons.zoom_out_map_rounded),
            tooltip: 'Reset Zoom',
          ),
          if (widget.onImageCropped != null)
            IconButton(
              onPressed: _preparingCrop ? null : _openCrop,
              icon: _preparingCrop
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.crop_rounded),
              tooltip: 'Edit / Crop',
            ),
        ],
      ),
      body: Center(
        child: InteractiveViewer(
          transformationController: _transformCtrl,
          minScale: 0.5,
          maxScale: 5.0,
          panEnabled: true,
          scaleEnabled: true,
          boundaryMargin: const EdgeInsets.all(80),
          child: AdaptiveProductImage(
            imageUrl: _currentImage,
            fit: BoxFit.contain,
          ),
        ),
      ),
      bottomNavigationBar: widget.onImageCropped != null
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: ElevatedButton.icon(
                  onPressed: _preparingCrop ? null : _openCrop,
                  icon: const Icon(Icons.crop_rounded),
                  label: const Text('Edit / Crop Photo'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.terracotta,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                  ),
                ),
              ),
            )
          : null,
    );
  }
}
