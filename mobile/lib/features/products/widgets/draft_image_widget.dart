import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/services/api_config.dart';

/// Displays any product image (HTTP/HTTPS URL, /uploads/... path, data URI, or local File)
/// and opens a full-screen zoomable gallery preview when tapped.
class DraftImageWidget extends StatelessWidget {
  final String? imagePath;
  final List<String> allImages;
  final BoxFit fit;
  final double? width;
  final double? height;
  final bool enablePreviewOnTap;
  final Widget? placeholder;

  const DraftImageWidget({
    super.key,
    required this.imagePath,
    this.allImages = const [],
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.enablePreviewOnTap = true,
    this.placeholder,
  });

  static Widget buildRawImage(
    String path, {
    BoxFit fit = BoxFit.cover,
    double? width,
    double? height,
    Widget? placeholder,
  }) {
    final fallback = placeholder ??
        Container(
          width: width,
          height: height,
          color: AppColors.warmBeige.withValues(alpha: 0.45),
          child: const Center(
            child: Icon(Icons.image_outlined, color: AppColors.textSecondary, size: 32),
          ),
        );

    final trimmed = path.trim();
    if (trimmed.isEmpty) return fallback;

    if (trimmed.startsWith('data:')) {
      try {
        final b64 = trimmed.contains(',') ? trimmed.split(',').last : trimmed;
        return Image.memory(
          base64Decode(b64),
          fit: fit,
          width: width,
          height: height,
          errorBuilder: (_, __, ___) => fallback,
        );
      } catch (_) {
        return fallback;
      }
    }

    final resolved = ApiConfig.resolveImageUrl(trimmed);
    if (resolved.startsWith('http://') || resolved.startsWith('https://')) {
      return Image.network(
        resolved,
        fit: fit,
        width: width,
        height: height,
        loadingBuilder: (_, child, progress) {
          if (progress == null) return child;
          return Container(
            width: width,
            height: height,
            color: AppColors.warmBeige.withValues(alpha: 0.25),
            child: const Center(
              child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.brown),
            ),
          );
        },
        errorBuilder: (_, __, ___) => fallback,
      );
    }

    return Image.file(
      File(trimmed),
      fit: fit,
      width: width,
      height: height,
      errorBuilder: (_, __, ___) => fallback,
    );
  }

  static void openGalleryPreview(
    BuildContext context, {
    required List<String> images,
    int initialIndex = 0,
  }) {
    if (images.isEmpty) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _DraftGalleryPreviewScreen(
          images: images,
          initialIndex: initialIndex.clamp(0, images.length - 1),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final path = imagePath ?? (allImages.isNotEmpty ? allImages.first : null);
    if (path == null || path.trim().isEmpty) {
      return placeholder ?? const SizedBox.shrink();
    }

    final img = buildRawImage(
      path,
      fit: fit,
      width: width,
      height: height,
      placeholder: placeholder,
    );

    if (!enablePreviewOnTap) return img;

    final gallery = allImages.isNotEmpty ? allImages : [path];
    final idx = gallery.indexOf(path);

    return GestureDetector(
      onTap: () => openGalleryPreview(
        context,
        images: gallery,
        initialIndex: idx >= 0 ? idx : 0,
      ),
      child: img,
    );
  }
}

class _DraftGalleryPreviewScreen extends StatefulWidget {
  final List<String> images;
  final int initialIndex;

  const _DraftGalleryPreviewScreen({
    required this.images,
    required this.initialIndex,
  });

  @override
  State<_DraftGalleryPreviewScreen> createState() => _DraftGalleryPreviewScreenState();
}

class _DraftGalleryPreviewScreenState extends State<_DraftGalleryPreviewScreen> {
  late PageController _pageCtrl;
  late int _current;

  @override
  void initState() {
    super.initState();
    _current = widget.initialIndex;
    _pageCtrl = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text('Preview (${_current + 1} / ${widget.images.length})'),
      ),
      body: PageView.builder(
        controller: _pageCtrl,
        itemCount: widget.images.length,
        onPageChanged: (i) => setState(() => _current = i),
        itemBuilder: (_, i) {
          return Center(
            child: InteractiveViewer(
              minScale: 0.8,
              maxScale: 5.0,
              child: DraftImageWidget.buildRawImage(
                widget.images[i],
                fit: BoxFit.contain,
              ),
            ),
          );
        },
      ),
    );
  }
}
