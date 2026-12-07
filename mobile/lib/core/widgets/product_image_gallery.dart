import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../services/api_config.dart';

class ProductImageGallery extends StatefulWidget {
  final String productId;
  final List<String> imageUrls;
  final double? height;
  final EdgeInsetsGeometry margin;
  final double borderRadius;
  final Widget? infoBelowPreview;

  const ProductImageGallery({
    super.key,
    required this.productId,
    required this.imageUrls,
    this.height,
    this.margin = const EdgeInsets.symmetric(horizontal: 16),
    this.borderRadius = 14,
    this.infoBelowPreview,
  });

  static String _canonicalImageKey(String resolved) {
    if (resolved.startsWith('data:image')) return resolved;
    final uri = Uri.tryParse(resolved);
    if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) {
      return '${uri.scheme}://${uri.authority}${uri.path}';
    }
    return resolved;
  }

  static List<String> normalizeImages(List<String> rawUrls) {
    final seen = <String>{};
    final result = <String>[];
    for (final raw in rawUrls) {
      final trimmed = raw.trim();
      if (trimmed.isEmpty) continue;
      final resolved = ApiConfig.resolveImageUrl(trimmed).trim();
      if (resolved.isEmpty) continue;
      final key = _canonicalImageKey(resolved);
      if (seen.add(key)) {
        result.add(resolved);
      }
    }
    return result;
  }

  @override
  State<ProductImageGallery> createState() => _ProductImageGalleryState();
}

class _ProductImageGalleryState extends State<ProductImageGallery> {
  late final PageController _pageController;
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  void didUpdateWidget(covariant ProductImageGallery oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.productId != widget.productId) {
      _currentIndex = 0;
      if (_pageController.hasClients) {
        _pageController.jumpToPage(0);
      }
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _openFullScreen(List<String> images, int initialIndex) {
    if (images.isEmpty) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => FullScreenImageGallery(
          productId: widget.productId,
          images: images,
          initialIndex: initialIndex,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final images = ProductImageGallery.normalizeImages(widget.imageUrls);
    final screenHeight = MediaQuery.sizeOf(context).height;
    final galleryHeight =
        widget.height ?? (screenHeight * 0.36).clamp(220.0, 360.0);

    if (images.isEmpty) {
      return Container(
        key: ValueKey('gallery_empty_${widget.productId}'),
        height: galleryHeight,
        margin: widget.margin,
        decoration: BoxDecoration(
          color: AppColors.frenchPorcelain,
          borderRadius: BorderRadius.circular(widget.borderRadius),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Center(
          child: Icon(
            Icons.image_outlined,
            size: 48,
            color: Colors.grey.shade400,
          ),
        ),
      );
    }

    final safeIndex = _currentIndex.clamp(0, images.length - 1);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          height: galleryHeight,
          margin: widget.margin,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(widget.borderRadius),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(widget.borderRadius),
            child: Stack(
              children: [
                PageView.builder(
                  key: ValueKey('gallery_pageview_${widget.productId}'),
                  controller: _pageController,
                  itemCount: images.length,
                  onPageChanged: (index) {
                    setState(() => _currentIndex = index);
                  },
                  itemBuilder: (context, index) {
                    return GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _openFullScreen(images, index),
                      child: Center(
                        child: _ResolvedImage(
                          key: ValueKey(
                            'gallery_img_${widget.productId}_${index}_${images[index]}',
                          ),
                          imageUrl: images[index],
                          fit: BoxFit.contain,
                          width: double.infinity,
                          height: galleryHeight,
                        ),
                      ),
                    );
                  },
                ),
                if (images.length > 1)
                  Positioned(
                    top: 10,
                    right: 10,
                    child: Container(
                      key: ValueKey('gallery_counter_${widget.productId}'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.68),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        '${safeIndex + 1} / ${images.length}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                Positioned(
                  bottom: 10,
                  right: 10,
                  child: GestureDetector(
                    onTap: () => _openFullScreen(images, safeIndex),
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.5),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.fullscreen_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (widget.infoBelowPreview != null) widget.infoBelowPreview!,
        if (images.length > 1) ...[
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(images.length, (index) {
              final active = index == safeIndex;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: active ? 18 : 7,
                height: 7,
                decoration: BoxDecoration(
                  color: active ? AppColors.terracotta : Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(4),
                ),
              );
            }),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 60,
            child: ListView.separated(
              padding: widget.margin,
              scrollDirection: Axis.horizontal,
              itemCount: images.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final isSelected = index == safeIndex;
                return GestureDetector(
                  key: ValueKey('gallery_thumb_${widget.productId}_$index'),
                  onTap: () {
                    setState(() => _currentIndex = index);
                    if (_pageController.hasClients) {
                      _pageController.animateToPage(
                        index,
                        duration: const Duration(milliseconds: 240),
                        curve: Curves.easeOut,
                      );
                    }
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isSelected
                            ? Colors.black87
                            : Colors.grey.shade300,
                        width: isSelected ? 2 : 1,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: _ResolvedImage(
                        key: ValueKey(
                          'gallery_thumb_img_${widget.productId}_${index}_${images[index]}',
                        ),
                        imageUrl: images[index],
                        fit: BoxFit.contain,
                        width: 60,
                        height: 60,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }
}

class FullScreenImageGallery extends StatefulWidget {
  final String productId;
  final List<String> images;
  final int initialIndex;

  const FullScreenImageGallery({
    super.key,
    required this.productId,
    required this.images,
    this.initialIndex = 0,
  });

  @override
  State<FullScreenImageGallery> createState() => _FullScreenImageGalleryState();
}

class _FullScreenImageGalleryState extends State<FullScreenImageGallery> {
  late final PageController _pageController;
  late int _currentIndex;
  bool _isZoomed = false;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex.clamp(0, widget.images.length - 1);
    _pageController = PageController(initialPage: _currentIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            PageView.builder(
              key: ValueKey('fullscreen_pageview_${widget.productId}'),
              controller: _pageController,
              physics: _isZoomed
                  ? const NeverScrollableScrollPhysics()
                  : const PageScrollPhysics(),
              itemCount: widget.images.length,
              onPageChanged: (index) {
                setState(() {
                  _currentIndex = index;
                  _isZoomed = false;
                });
              },
              itemBuilder: (context, index) {
                return _ZoomablePage(
                  key: ValueKey('fullscreen_zoom_${widget.productId}_$index'),
                  imageUrl: widget.images[index],
                  onZoomChanged: (zoomed) {
                    if (_isZoomed != zoomed && mounted) {
                      setState(() => _isZoomed = zoomed);
                    }
                  },
                );
              },
            ),
            Positioned(
              top: 12,
              left: 12,
              right: 12,
              child: Row(
                children: [
                  IconButton(
                    key: const ValueKey('fullscreen_close_button'),
                    onPressed: () => Navigator.of(context).pop(),
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.black.withValues(alpha: 0.6),
                    ),
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                  ),
                  const Spacer(),
                  if (widget.images.length > 1)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        '${_currentIndex + 1} / ${widget.images.length}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ZoomablePage extends StatefulWidget {
  final String imageUrl;
  final ValueChanged<bool> onZoomChanged;

  const _ZoomablePage({
    super.key,
    required this.imageUrl,
    required this.onZoomChanged,
  });

  @override
  State<_ZoomablePage> createState() => _ZoomablePageState();
}

class _ZoomablePageState extends State<_ZoomablePage> {
  final TransformationController _transformCtrl = TransformationController();
  TapDownDetails? _doubleTapDetails;

  @override
  void dispose() {
    _transformCtrl.dispose();
    super.dispose();
  }

  void _handleDoubleTap() {
    final currentScale = _transformCtrl.value.getMaxScaleOnAxis();
    if (currentScale > 1.05) {
      _transformCtrl.value = Matrix4.identity();
      widget.onZoomChanged(false);
    } else {
      final pos = _doubleTapDetails?.localPosition ?? Offset.zero;
      const zoomScale = 2.5;
      _transformCtrl.value = Matrix4.identity()
        ..translate(-pos.dx * (zoomScale - 1), -pos.dy * (zoomScale - 1))
        ..scale(zoomScale);
      widget.onZoomChanged(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onDoubleTapDown: (details) => _doubleTapDetails = details,
      onDoubleTap: _handleDoubleTap,
      child: InteractiveViewer(
        transformationController: _transformCtrl,
        minScale: 1.0,
        maxScale: 4.0,
        onInteractionEnd: (_) {
          final scale = _transformCtrl.value.getMaxScaleOnAxis();
          widget.onZoomChanged(scale > 1.05);
        },
        child: Center(
          child: _ResolvedImage(
            imageUrl: widget.imageUrl,
            fit: BoxFit.contain,
            width: double.infinity,
            height: double.infinity,
            darkBackground: true,
          ),
        ),
      ),
    );
  }
}

class _ResolvedImage extends StatelessWidget {
  final String imageUrl;
  final BoxFit fit;
  final double? width;
  final double? height;
  final bool darkBackground;

  const _ResolvedImage({
    super.key,
    required this.imageUrl,
    this.fit = BoxFit.contain,
    this.width,
    this.height,
    this.darkBackground = false,
  });

  Widget _neutralError() {
    return Container(
      width: width,
      height: height,
      color: darkBackground ? Colors.black : AppColors.frenchPorcelain,
      child: Center(
        child: Icon(
          Icons.image_outlined,
          size: 36,
          color: darkBackground ? Colors.grey.shade600 : Colors.grey.shade400,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final resolved = ApiConfig.resolveImageUrl(imageUrl).trim();
    if (resolved.isEmpty) return _neutralError();

    if (resolved.startsWith('data:image') ||
        (!resolved.startsWith('http://') &&
            !resolved.startsWith('https://') &&
            !resolved.startsWith('assets/') &&
            !resolved.contains('/') &&
            !resolved.contains('\\') &&
            resolved.length > 100)) {
      try {
        final b64 = resolved.contains(',') ? resolved.split(',').last : resolved;
        return Image.memory(
          base64Decode(b64),
          fit: fit,
          width: width,
          height: height,
          errorBuilder: (_, __, ___) => _neutralError(),
        );
      } catch (_) {
        return _neutralError();
      }
    }

    if (resolved.startsWith('http://') || resolved.startsWith('https://')) {
      return Image.network(
        resolved,
        fit: fit,
        width: width,
        height: height,
        errorBuilder: (_, __, ___) => _neutralError(),
      );
    }

    if (resolved.startsWith('assets/')) {
      return Image.asset(
        resolved,
        fit: fit,
        width: width,
        height: height,
        errorBuilder: (_, __, ___) => _neutralError(),
      );
    }

    try {
      final file = File(resolved);
      if (file.existsSync()) {
        return Image.file(
          file,
          fit: fit,
          width: width,
          height: height,
          errorBuilder: (_, __, ___) => _neutralError(),
        );
      }
    } catch (_) {}

    return _neutralError();
  }
}
