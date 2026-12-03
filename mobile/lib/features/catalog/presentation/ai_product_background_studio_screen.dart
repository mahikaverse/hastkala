import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/localization/language_provider.dart';
import '../../../core/models/product_background.dart';
import '../../../core/services/image_composition_service.dart';
import '../../../core/utils/app_notification.dart';
import '../../../core/widgets/image_crop_screen.dart';
import '../../../core/widgets/product_background_painter.dart';

/// Item representing an image in the multi-image background studio workflow
class StudioItem {
  final String originalPath;
  Uint8List? transparentBytes;
  ProductBackground selectedBackground;
  Offset position;
  double scale;
  double? _rotation;
  double get rotation => _rotation ?? 0.0;
  set rotation(double value) => _rotation = value;
  double shadowIntensity;
  double lightingIntensity;
  double warmth;
  String lightingPreset;
  bool enableReflection;
  Uint8List? harmonizedPreviewBytes;
  bool isProcessing;
  bool isHarmonizing;

  // History stack for Undo
  final List<_StudioStateSnapshot> history = [];

  StudioItem({
    required this.originalPath,
    this.transparentBytes,
    required this.selectedBackground,
    this.position = Offset.zero,
    this.scale = 1.0,
    double rotation = 0.0,
    double? shadowIntensity,
    this.lightingIntensity = 1.0,
    this.warmth = 0.0,
    this.lightingPreset = 'soft_studio',
    this.enableReflection = false,
    this.harmonizedPreviewBytes,
    this.isProcessing = false,
    this.isHarmonizing = false,
  })  : _rotation = rotation,
        shadowIntensity = shadowIntensity ?? selectedBackground.shadowIntensity;

  void recordSnapshot() {
    history.add(_StudioStateSnapshot(
      background: selectedBackground,
      position: position,
      scale: scale,
      rotation: rotation,
      shadowIntensity: shadowIntensity,
      lightingIntensity: lightingIntensity,
      warmth: warmth,
      lightingPreset: lightingPreset,
      enableReflection: enableReflection,
    ));
    if (history.length > 20) {
      history.removeAt(0);
    }
  }

  bool undo() {
    if (history.isNotEmpty) {
      final snap = history.removeLast();
      selectedBackground = snap.background;
      position = snap.position;
      scale = snap.scale;
      rotation = snap.rotation;
      shadowIntensity = snap.shadowIntensity;
      lightingIntensity = snap.lightingIntensity;
      warmth = snap.warmth;
      lightingPreset = snap.lightingPreset;
      enableReflection = snap.enableReflection;
      harmonizedPreviewBytes = null;
      return true;
    }
    return false;
  }
}

class _StudioStateSnapshot {
  final ProductBackground background;
  final Offset position;
  final double scale;
  final double rotation;
  final double shadowIntensity;
  final double lightingIntensity;
  final double warmth;
  final String lightingPreset;
  final bool enableReflection;

  _StudioStateSnapshot({
    required this.background,
    required this.position,
    required this.scale,
    required this.rotation,
    required this.shadowIntensity,
    required this.lightingIntensity,
    required this.warmth,
    required this.lightingPreset,
    required this.enableReflection,
  });
}

class AIProductBackgroundStudioScreen extends StatefulWidget {
  final String initialImagePath;
  final List<String>? initialAdditionalImages;
  final String? initialTransparentBase64;
  final String? productCategory;
  final String? recommendedBackgroundId;
  final bool autoHarmonize;

  const AIProductBackgroundStudioScreen({
    super.key,
    required this.initialImagePath,
    this.initialAdditionalImages,
    this.initialTransparentBase64,
    this.productCategory,
    this.recommendedBackgroundId,
    this.autoHarmonize = false,
  });

  @override
  State<AIProductBackgroundStudioScreen> createState() =>
      _AIProductBackgroundStudioScreenState();
}

class _AIProductBackgroundStudioScreenState
    extends State<AIProductBackgroundStudioScreen> {
  static const double _minScale = 0.45;
  static const double _maxScale = 2.4;

  final ImageCompositionService _compositionService = ImageCompositionService();

  // Multi-image list
  final List<StudioItem> _items = [];
  int _currentIndex = 0;

  // Gesture & canvas tracking (prevents cumulative pinch zoom jumps)
  double _gestureStartScale = 1.0;
  double _gestureStartRotation = 0.0;
  Size _lastCanvasSize = const Size(350, 350);

  // UI state
  BackgroundCategory _selectedCategory = BackgroundCategory.all;
  String _searchQuery = '';
  final TextEditingController _searchCtrl = TextEditingController();
  bool _showBeforeAfter = false;
  bool _isSaving = false;
  bool _showPositionControls = false;
  bool _showLightingControls = false;
  bool _isEraserMode = false;
  bool _isErasingFrame = false;

  @override
  void initState() {
    super.initState();
    _initializeItems();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _initializeItems() async {
    Uint8List? primaryTransparent;
    if (widget.initialTransparentBase64 != null &&
        widget.initialTransparentBase64!.isNotEmpty) {
      try {
        final cleanB64 = widget.initialTransparentBase64!.contains(',')
            ? widget.initialTransparentBase64!.split(',').last
            : widget.initialTransparentBase64!;
        primaryTransparent = base64Decode(cleanB64);
      } catch (_) {}
    }

    // Check if reopening a previously saved studio image (preserves original cutout!)
    final savedProject = await _compositionService.loadStudioProject(widget.initialImagePath);
    String resolvedOriginalPath = widget.initialImagePath;
    if (savedProject != null) {
      if (savedProject['originalPath'] != null) {
        resolvedOriginalPath = savedProject['originalPath'].toString();
      }
      if (savedProject['cutoutBytes'] is Uint8List) {
        primaryTransparent = savedProject['cutoutBytes'] as Uint8List;
      }
    }

    // Pre-select recommended background for this category if available
    final recommendedList = ProductBackground.getRecommended(widget.productCategory);
    ProductBackground initialBg = recommendedList.isNotEmpty
        ? recommendedList.first
        : ProductBackground.defaultBackground;
    if (widget.recommendedBackgroundId != null &&
        widget.recommendedBackgroundId!.isNotEmpty) {
      final recMatch = ProductBackground.library
          .where((b) => b.id == widget.recommendedBackgroundId);
      if (recMatch.isNotEmpty) initialBg = recMatch.first;
    }
    if (savedProject != null && savedProject['backgroundId'] != null) {
      final savedId = savedProject['backgroundId'].toString();
      final found = ProductBackground.library.where((b) => b.id == savedId);
      if (found.isNotEmpty) initialBg = found.first;
    }

    final primaryItem = StudioItem(
      originalPath: resolvedOriginalPath,
      transparentBytes: primaryTransparent,
      selectedBackground: initialBg,
      shadowIntensity: (savedProject?['shadowIntensity'] as num?)?.toDouble() ?? initialBg.shadowIntensity,
      lightingIntensity: (savedProject?['lightingIntensity'] as num?)?.toDouble() ?? 1.0,
      warmth: (savedProject?['warmth'] as num?)?.toDouble() ?? 0.0,
      lightingPreset: savedProject?['lightingPreset']?.toString() ?? 'soft_studio',
      enableReflection: savedProject?['enableReflection'] as bool? ?? false,
      scale: (savedProject?['scale'] as num?)?.toDouble() ?? 1.0,
      position: Offset(
        (savedProject?['dx'] as num?)?.toDouble() ?? 0.0,
        (savedProject?['dy'] as num?)?.toDouble() ?? 0.0,
      ),
      rotation: (savedProject?['rotation'] as num?)?.toDouble() ?? 0.0,
    );
    _items.add(primaryItem);

    // If initial transparent wasn't provided, trigger background removal
    if (primaryTransparent == null) {
      _processBackgroundRemoval(primaryItem);
    } else if (widget.autoHarmonize && mounted) {
      // Automatically run AI scene harmonization when arriving via Auto Background
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _previewAIHarmonize();
      });
    }

    // Add any initial additional images
    if (widget.initialAdditionalImages != null) {
      for (final addPath in widget.initialAdditionalImages!) {
        final item = StudioItem(
          originalPath: addPath,
          selectedBackground: ProductBackground.defaultBackground,
        );
        _items.add(item);
        _processBackgroundRemoval(item);
      }
    }

    if (mounted) setState(() {});
  }

  Future<void> _processBackgroundRemoval(StudioItem item) async {
    setState(() => item.isProcessing = true);
    final res = await _compositionService.removeBackground(item.originalPath);

    if (mounted) {
      setState(() {
        item.isProcessing = false;
        if (res['success'] == true && res['transparentBase64'] != null) {
          final clean = (res['transparentBase64'] as String).split(',').last;
          item.transparentBytes = base64Decode(clean);
        }
      });
    }
  }

  StudioItem get _activeItem =>
      _items.isNotEmpty ? _items[_currentIndex] : StudioItem(
        originalPath: widget.initialImagePath,
        selectedBackground: ProductBackground.defaultBackground,
      );

  List<ProductBackground> get _filteredBackgrounds {
    if (_selectedCategory == BackgroundCategory.recommended) {
      final recs = ProductBackground.getRecommended(widget.productCategory);
      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        return recs
            .where((bg) =>
                bg.name.toLowerCase().contains(q) ||
                bg.description.toLowerCase().contains(q))
            .toList();
      }
      return recs;
    }

    return ProductBackground.library.where((bg) {
      // Category filter
      if (_selectedCategory != BackgroundCategory.all &&
          bg.category != _selectedCategory) {
        return false;
      }
      // Search filter
      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        final matchName = bg.name.toLowerCase().contains(q);
        final matchDesc = bg.description.toLowerCase().contains(q);
        return matchName || matchDesc;
      }
      return true;
    }).toList();
  }

  void _onSelectBackground(ProductBackground bg) {
    setState(() {
      _activeItem.recordSnapshot();
      _activeItem.selectedBackground = bg;
      _activeItem.shadowIntensity = bg.shadowIntensity;
      _activeItem.harmonizedPreviewBytes = null;
      _activeItem.enableReflection = bg.id.contains('marble') ||
          bg.id.contains('shoe') ||
          bg.id.contains('commercial');
    });
  }

  Future<void> _eraseCutoutAt(Offset localPos, double canvasSide) async {
    final item = _activeItem;
    if (item.transparentBytes == null || _isErasingFrame) return;
    _isErasingFrame = true;
    try {
      final codec = await ui.instantiateImageCodec(item.transparentBytes!);
      final frame = await codec.getNextFrame();
      final img = frame.image;
      final raw = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (raw == null) return;

      final w = img.width;
      final h = img.height;
      final bytes = raw.buffer.asUint8List();

      // Map canvas tap coordinate into cutout image pixel space
      final targetMax = canvasSide * 0.80 * item.scale;
      final fit = (targetMax / w) < (targetMax / h) ? (targetMax / w) : (targetMax / h);
      final drawW = w * fit;
      final drawH = h * fit;
      final drawX = (canvasSide - drawW) / 2.0 + item.position.dx;
      final drawY = (canvasSide - drawH) / 2.0 + item.position.dy;

      final imgX = ((localPos.dx - drawX) / fit).round();
      final imgY = ((localPos.dy - drawY) / fit).round();
      final radius = (18.0 / fit).round().clamp(4, 60);

      bool changed = false;
      for (int dy = -radius; dy <= radius; dy++) {
        final py = imgY + dy;
        if (py < 0 || py >= h) continue;
        for (int dx = -radius; dx <= radius; dx++) {
          if (dx * dx + dy * dy > radius * radius) continue;
          final px = imgX + dx;
          if (px < 0 || px >= w) continue;
          final idx = (py * w + px) * 4;
          if (bytes[idx + 3] != 0) {
            bytes[idx] = 0;
            bytes[idx + 1] = 0;
            bytes[idx + 2] = 0;
            bytes[idx + 3] = 0;
            changed = true;
          }
        }
      }

      if (changed) {
        final completer = ui.ImageDescriptor.raw(
          await ui.ImmutableBuffer.fromUint8List(bytes),
          width: w,
          height: h,
          pixelFormat: ui.PixelFormat.rgba8888,
        );
        final reCodec = await completer.instantiateCodec();
        final reFrame = await reCodec.getNextFrame();
        final pngData = await reFrame.image.toByteData(format: ui.ImageByteFormat.png);
        if (pngData != null && mounted) {
          setState(() {
            item.transparentBytes = pngData.buffer.asUint8List();
            item.harmonizedPreviewBytes = null;
          });
        }
      }
    } catch (_) {
    } finally {
      _isErasingFrame = false;
    }
  }

  Offset _normalizedOffsetForOutput(Offset pos) {
    final w = _lastCanvasSize.width > 100 ? _lastCanvasSize.width : 350.0;
    final h = _lastCanvasSize.height > 100 ? _lastCanvasSize.height : 350.0;
    return Offset(pos.dx * (350.0 / w), pos.dy * (350.0 / h));
  }

  Future<void> _previewAIHarmonize() async {
    final item = _activeItem;
    if (item.transparentBytes == null ||
        item.selectedBackground.isOriginal ||
        item.selectedBackground.isTransparent) {
      AppNotification.showSuccess(
        context,
        'Select a studio/scene background with cutout ready to preview AI blend.',
      );
      return;
    }
    setState(() => item.isHarmonizing = true);
    final bytes = await _compositionService.harmonizeScene(
      subjectBytes: item.transparentBytes!,
      background: item.selectedBackground,
      shadowIntensity: item.shadowIntensity,
      lightingIntensity: item.lightingIntensity,
      warmth: item.warmth,
      lightingPreset: item.lightingPreset,
      enableReflection: item.enableReflection,
      position: _normalizedOffsetForOutput(item.position),
      scale: item.scale,
      rotation: item.rotation,
      outputSize: 1080,
    );
    if (!mounted) return;
    setState(() {
      item.isHarmonizing = false;
      if (bytes != null) {
        item.harmonizedPreviewBytes = bytes;
      }
    });
    if (bytes == null) {
      AppNotification.showError(
        context,
        'AI server offline — live local relighting preview applied.',
      );
    } else {
      AppNotification.showSuccess(context, 'AI scene lighting & shadows blended!');
    }
  }

  void _applyToAllImages() {
    final chosenBg = _activeItem.selectedBackground;
    final chosenScale = _activeItem.scale;
    final chosenPos = _activeItem.position;

    setState(() {
      for (final item in _items) {
        item.recordSnapshot();
        item.selectedBackground = chosenBg;
        item.scale = chosenScale;
        item.position = chosenPos;
      }
    });

    AppNotification.showSuccess(
      context,
      'Background applied to all ${_items.length} images!',
    );
  }

  void _undo() {
    setState(() {
      if (!_activeItem.undo()) {
        AppNotification.showSuccess(context, 'Nothing to undo');
      }
    });
  }

  void _resetTransform() {
    setState(() {
      _activeItem.recordSnapshot();
      _activeItem.position = Offset.zero;
      _activeItem.scale = 1.0;
      _activeItem.rotation = 0.0;
      _activeItem.shadowIntensity = _activeItem.selectedBackground.shadowIntensity;
      _activeItem.lightingIntensity = 1.0;
      _activeItem.warmth = 0.0;
      _activeItem.lightingPreset = 'soft_studio';
      _activeItem.enableReflection = false;
      _activeItem.harmonizedPreviewBytes = null;
    });
  }

  void _rotateBy(double radians) {
    setState(() {
      _activeItem.recordSnapshot();
      _activeItem.rotation += radians;
    });
  }

  Future<void> _pickGalleryBackground() async {
    final picker = ImagePicker();
    final xFile = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 95,
    );
    if (xFile == null || !mounted) return;

    final croppedPath = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => ImageCropScreen(imagePath: xFile.path),
      ),
    );
    if (croppedPath == null || !mounted) return;

    final customBg = ProductBackground(
      id: 'custom_gallery_${DateTime.now().millisecondsSinceEpoch}',
      name: 'Gallery BG',
      category: BackgroundCategory.all,
      description: 'Custom cropped gallery background',
      colors: const [Colors.white, Colors.white],
      shadowIntensity: 0.45,
      customImagePath: croppedPath,
    );

    setState(() {
      _activeItem.recordSnapshot();
      _activeItem.selectedBackground = customBg;
    });
  }

  Future<void> _addNewImage() async {
    final picker = ImagePicker();
    final xFile = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 95,
    );

    if (xFile != null && mounted) {
      final newItem = StudioItem(
        originalPath: xFile.path,
        selectedBackground: _activeItem.selectedBackground,
      );
      setState(() {
        _items.add(newItem);
        _currentIndex = _items.length - 1;
      });
      _processBackgroundRemoval(newItem);
    }
  }

  void _removeImage(int index) {
    if (_items.length <= 1) {
      AppNotification.showError(context, 'At least one image is required');
      return;
    }
    setState(() {
      _items.removeAt(index);
      if (_currentIndex >= _items.length) {
        _currentIndex = _items.length - 1;
      }
    });
  }

  Future<void> _openFinalPreviewAndSave() async {
    final item = _activeItem;
    if (item.transparentBytes != null &&
        item.harmonizedPreviewBytes == null &&
        !item.selectedBackground.isOriginal &&
        !item.selectedBackground.isTransparent) {
      await _previewAIHarmonize();
    }
    if (!mounted) return;

    final action = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => _FinalPhotoPreviewScreen(
          originalPath: item.originalPath,
          previewBytes: item.harmonizedPreviewBytes,
          transparentBytes: item.transparentBytes,
          background: item.selectedBackground,
          shadowIntensity: item.shadowIntensity,
          lightingIntensity: item.lightingIntensity,
          warmth: item.warmth,
          lightingPreset: item.lightingPreset,
          scale: item.scale,
          position: item.position,
          rotation: item.rotation,
        ),
      ),
    );

    if (!mounted || action == null) return;
    if (action == 'approve') {
      await _commitSaveAndContinue();
    } else if (action == 'lighting') {
      setState(() => _showLightingControls = true);
    } else if (action == 'enhance') {
      await _previewAIHarmonize();
    } else if (action == 'retake') {
      await _retakeOrReplacePhoto();
    }
    // 'background' simply returns to the studio background selector
  }

  Future<void> _retakeOrReplacePhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Retake or Replace Photo',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.umbra,
                ),
              ),
              const SizedBox(height: 8),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0x1AB84E2F),
                  child: Icon(Icons.camera_alt_rounded, color: AppColors.terracotta),
                ),
                title: const Text('Take Photo (Camera)', style: TextStyle(fontWeight: FontWeight.w600)),
                onTap: () => Navigator.pop(ctx, ImageSource.camera),
              ),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0x1A4A2518),
                  child: Icon(Icons.photo_library_rounded, color: AppColors.brown),
                ),
                title: const Text('Choose from Gallery', style: TextStyle(fontWeight: FontWeight.w600)),
                onTap: () => Navigator.pop(ctx, ImageSource.gallery),
              ),
            ],
          ),
        ),
      ),
    );
    if (source == null || !mounted) return;

    final xFile = await ImagePicker().pickImage(source: source, imageQuality: 95);
    if (xFile == null || !mounted) return;

    final currentBg = _activeItem.selectedBackground;
    final replacement = StudioItem(
      originalPath: xFile.path,
      selectedBackground: currentBg,
    );
    setState(() {
      if (_items.isEmpty) {
        _items.add(replacement);
        _currentIndex = 0;
      } else {
        _items[_currentIndex] = replacement;
      }
    });
    await _processBackgroundRemoval(replacement);
  }

  Future<void> _saveAndApply() async {
    await _openFinalPreviewAndSave();
  }

  Future<void> _commitSaveAndContinue() async {
    setState(() => _isSaving = true);

    try {
      final List<String> editedPaths = [];

      for (int i = 0; i < _items.length; i++) {
        final item = _items[i];
        final savedPath = await _compositionService.compositeAndSave(
          originalPath: item.originalPath,
          transparentBytes: item.transparentBytes,
          preHarmonizedBytes: item.harmonizedPreviewBytes,
          background: item.selectedBackground,
          position: _normalizedOffsetForOutput(item.position),
          scale: item.scale,
          rotation: item.rotation,
          shadowIntensity: item.shadowIntensity,
          lightingIntensity: item.lightingIntensity,
          warmth: item.warmth,
          lightingPreset: item.lightingPreset,
          enableReflection: item.enableReflection,
        );
        editedPaths.add(savedPath);
      }

      if (mounted) {
        AppNotification.showSuccess(context, 'Product image studio applied successfully!');
        await Future.delayed(const Duration(milliseconds: 300));
        Navigator.pop(context, {
          'primaryImagePath': editedPaths.first,
          'allImagePaths': editedPaths,
          'useEnhanced': true,
        });
      }
    } catch (e) {
      if (mounted) {
        AppNotification.showError(context, 'Could not save studio composition');
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.frenchPorcelain,
      appBar: _buildAppBar(),
      body: SafeArea(
        top: false,
        bottom: false,
        child: Column(
          children: [
            // 1. Horizontal multi-image thumbnail strip (if multiple images or add button)
            _buildMultiImageStrip(),

            // 2. Interactive Center Preview Canvas (always stays spacious)
            Expanded(
              child: _buildInteractiveCanvas(),
            ),

            // 3. Responsive Scroll-Safe Controls + Background Selector
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.46,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildControlsBar(),
                    _buildBackgroundSelector(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _buildBottomBar(),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: AppColors.umbra,
      foregroundColor: AppColors.frenchPorcelain,
      elevation: 0,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
        onPressed: () => Navigator.pop(context, null),
      ),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'AI Background Studio',
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.frenchPorcelain,
            ),
          ),
          Text(
            'Choose professional lighting & backdrops',
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w400,
              color: AppColors.frenchPorcelain.withValues(alpha: 0.7),
            ),
          ),
        ],
      ),
      actions: [
        // Before / After Toggle
        TextButton.icon(
          onPressed: () => setState(() => _showBeforeAfter = !_showBeforeAfter),
          icon: Icon(
            _showBeforeAfter ? Icons.visibility_off_outlined : Icons.compare_rounded,
            size: 16,
            color: _showBeforeAfter ? AppColors.countryRubble : AppColors.frenchPorcelain,
          ),
          label: Text(
            _showBeforeAfter ? 'Edited' : 'Original',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: _showBeforeAfter ? AppColors.countryRubble : AppColors.frenchPorcelain,
            ),
          ),
        ),
        const SizedBox(width: 4),
      ],
    );
  }

  Widget _buildMultiImageStrip() {
    return Container(
      width: double.infinity,
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: SizedBox(
              height: 52,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _items.length + 1,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (context, index) {
                  // Last item is Add Photo button
                  if (index == _items.length) {
                    return GestureDetector(
                      onTap: _addNewImage,
                      child: Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: AppColors.frenchPorcelain,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: const Icon(Icons.add_photo_alternate_outlined,
                            size: 22, color: AppColors.umbra),
                      ),
                    );
                  }

                  final item = _items[index];
                  final isSelected = index == _currentIndex;

                  return GestureDetector(
                    onTap: () => setState(() => _currentIndex = index),
                    child: Stack(
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isSelected ? AppColors.umbra : AppColors.border,
                              width: isSelected ? 2.2 : 1.0,
                            ),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.file(
                              File(item.originalPath),
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                        if (_items.length > 1)
                          Positioned(
                            top: -2,
                            right: -2,
                            child: GestureDetector(
                              onTap: () => _removeImage(index),
                              child: Container(
                                padding: const EdgeInsets.all(2),
                                decoration: const BoxDecoration(
                                  color: AppColors.umbra,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.close,
                                    size: 10, color: Colors.white),
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
          if (_items.length > 1) ...[
            const SizedBox(width: 8),
            OutlinedButton.icon(
              onPressed: _applyToAllImages,
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                side: const BorderSide(color: AppColors.umbra, width: 1.2),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              icon: const Icon(Icons.copy_all_rounded, size: 14, color: AppColors.umbra),
              label: const Text(
                'Apply to All',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.umbra,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildInteractiveCanvas() {
    final item = _activeItem;

    if (_showBeforeAfter) {
      // Show pure original image for comparison
      return Container(
        width: double.infinity,
        color: AppColors.frenchPorcelain,
        child: Center(
          child: Image.file(
            File(item.originalPath),
            fit: BoxFit.contain,
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final side = constraints.maxWidth < constraints.maxHeight
            ? constraints.maxWidth
            : constraints.maxHeight;
        final canvasSide = side > 100 ? side : 300.0;
        _lastCanvasSize = Size(canvasSide, canvasSide);

        return Center(
          child: SizedBox(
            width: canvasSide,
            height: canvasSide,
            child: ClipRect(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (item.harmonizedPreviewBytes != null)
                    Image.memory(
                      item.harmonizedPreviewBytes!,
                      fit: BoxFit.cover,
                    )
                  else ...[
                  // 1. Fixed Background Layer (never moves during product manipulation)
                  if (item.selectedBackground.isCustomImage)
                    Image.file(
                      File(item.selectedBackground.customImagePath!),
                      width: canvasSide,
                      height: canvasSide,
                      fit: BoxFit.cover,
                    )
                  else
                    CustomPaint(
                      size: Size(canvasSide, canvasSide),
                      painter: ProductBackgroundPainter(
                        background: item.selectedBackground,
                      ),
                    ),

                  // 2. Realistic Ground Contact Shadow
                  if (!item.selectedBackground.isTransparent &&
                      !item.selectedBackground.isOriginal &&
                      item.shadowIntensity > 0)
                    CustomPaint(
                      size: Size(canvasSide, canvasSide),
                      painter: ProductContactShadowPainter(
                        intensity: item.shadowIntensity,
                        scale: item.scale,
                        offset: item.position,
                      ),
                    ),

                  // 3. Interactive Product Subject Layer (Drag/Zoom/Rotate OR Manual Mask Eraser)
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onScaleStart: _isEraserMode
                        ? (details) => _eraseCutoutAt(details.localFocalPoint, canvasSide)
                        : (details) {
                            item.recordSnapshot();
                            _gestureStartScale = item.scale;
                            _gestureStartRotation = item.rotation;
                          },
                    onScaleUpdate: _isEraserMode
                        ? (details) => _eraseCutoutAt(details.localFocalPoint, canvasSide)
                        : (details) {
                            setState(() {
                              item.harmonizedPreviewBytes = null;
                              final maxOffset = canvasSide * 0.45;
                              final nextPos = item.position + details.focalPointDelta;
                              item.position = Offset(
                                nextPos.dx.clamp(-maxOffset, maxOffset),
                                nextPos.dy.clamp(-maxOffset, maxOffset),
                              );
                              if (details.pointerCount >= 2 ||
                                  (details.scale - 1.0).abs() > 0.01) {
                                final dampedScale = 1.0 + (details.scale - 1.0) * 0.75;
                                item.scale = (_gestureStartScale * dampedScale)
                                    .clamp(_minScale, _maxScale);
                              }
                              if (details.pointerCount >= 2 &&
                                  details.rotation.abs() > 0.02) {
                                item.rotation = _gestureStartRotation + details.rotation;
                              }
                            });
                          },
                    child: Center(
                  child: Transform.translate(
                    offset: item.position,
                    child: Transform.rotate(
                      angle: item.rotation,
                      child: Transform.scale(
                        scale: item.scale,
                        child: FractionallySizedBox(
                        widthFactor: 0.80,
                        heightFactor: 0.80,
                        child: item.selectedBackground.isOriginal ||
                                item.transparentBytes == null
                            ? Image.file(
                                File(item.originalPath),
                                fit: BoxFit.contain,
                              )
                            : ColorFiltered(
                                colorFilter: ImageCompositionService.buildLightingColorFilter(
                                  lightingIntensity: item.lightingIntensity,
                                  warmth: item.warmth,
                                  background: item.selectedBackground,
                                  lightingPreset: item.lightingPreset,
                                ),
                                child: Image.memory(
                                  item.transparentBytes!,
                                  fit: BoxFit.contain,
                                ),
                              ),
                      ),
                    ),
                  ),
                ),
              ),
              ),
              ],

              // Loading overlay if AI background removal or harmonization is in flight
              if (item.isProcessing || item.isHarmonizing)
                Container(
                  color: Colors.black.withValues(alpha: 0.4),
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.15),
                            blurRadius: 16,
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.0,
                              valueColor: AlwaysStoppedAnimation(AppColors.umbra),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            item.isHarmonizing
                                ? 'AI Blending Lighting & Shadows...'
                                : 'AI Removing Background...',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.umbra,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        ),
        );
      },
    );
  }

  Widget _buildControlsBar() {
    final item = _activeItem;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      color: Colors.white,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Row 1: Zoom Slider + Angle Indicator (never overflows)
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.zoom_out, size: 20, color: AppColors.umbra),
                tooltip: 'Zoom Out',
                visualDensity: VisualDensity.compact,
                onPressed: () {
                  setState(() {
                    item.recordSnapshot();
                    item.scale = (item.scale - 0.1).clamp(_minScale, _maxScale);
                    item.harmonizedPreviewBytes = null;
                  });
                },
              ),
              Expanded(
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 3,
                    thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                    activeTrackColor: AppColors.umbra,
                    inactiveTrackColor: AppColors.borderLight,
                    thumbColor: AppColors.umbra,
                  ),
                  child: Slider(
                    value: item.scale.clamp(_minScale, _maxScale),
                    min: _minScale,
                    max: _maxScale,
                    onChanged: (val) {
                      setState(() {
                        item.scale = val;
                        item.harmonizedPreviewBytes = null;
                      });
                    },
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.zoom_in, size: 20, color: AppColors.umbra),
                tooltip: 'Zoom In',
                visualDensity: VisualDensity.compact,
                onPressed: () {
                  setState(() {
                    item.recordSnapshot();
                    item.scale = (item.scale + 0.1).clamp(_minScale, _maxScale);
                    item.harmonizedPreviewBytes = null;
                  });
                },
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.frenchPorcelain,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '${(_activeItem.rotation * 180 / 3.141592653589793).round()}°',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: AppColors.umbra,
                  ),
                ),
              ),
            ],
          ),

          // Row 2: Horizontally Scrollable Action Tools (zero overflow on any width)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildToolbarChip(
                  icon: Icons.cleaning_services_outlined,
                  label: 'Mask Eraser',
                  active: _isEraserMode,
                  onTap: () => setState(() => _isEraserMode = !_isEraserMode),
                ),
                const SizedBox(width: 6),
                _buildToolbarChip(
                  icon: Icons.open_with_rounded,
                  label: 'Position',
                  active: _showPositionControls,
                  onTap: () => setState(() => _showPositionControls = !_showPositionControls),
                ),
                const SizedBox(width: 6),
                _buildToolbarChip(
                  icon: Icons.tune_rounded,
                  label: 'Lighting',
                  active: _showLightingControls,
                  onTap: () => setState(() => _showLightingControls = !_showLightingControls),
                ),
                const SizedBox(width: 6),
                _buildToolbarChip(
                  icon: Icons.rotate_left_rounded,
                  label: '-5°',
                  onTap: () => _rotateBy(-0.08726646259971647),
                ),
                const SizedBox(width: 6),
                _buildToolbarChip(
                  icon: Icons.rotate_right_rounded,
                  label: '+5°',
                  onTap: () => _rotateBy(0.08726646259971647),
                ),
                const SizedBox(width: 6),
                _buildToolbarChip(
                  icon: Icons.refresh_rounded,
                  label: 'Reset',
                  onTap: _resetTransform,
                ),
                const SizedBox(width: 6),
                _buildToolbarChip(
                  icon: Icons.undo_rounded,
                  label: 'Undo',
                  onTap: _undo,
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),

          // Secondary fine nudge position controls
          if (_showPositionControls)
            Padding(
              padding: const EdgeInsets.only(bottom: 6.0),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _buildNudgeButton(Icons.arrow_upward_rounded, const Offset(0, -15)),
                    const SizedBox(width: 8),
                    _buildNudgeButton(Icons.arrow_downward_rounded, const Offset(0, 15)),
                    const SizedBox(width: 8),
                    _buildNudgeButton(Icons.arrow_back_rounded, const Offset(-15, 0)),
                    const SizedBox(width: 8),
                    _buildNudgeButton(Icons.arrow_forward_rounded, const Offset(15, 0)),
                    const SizedBox(width: 16),
                    _buildAlignPresetButton('Top', const Offset(0, -60)),
                    const SizedBox(width: 6),
                    _buildAlignPresetButton('Center', Offset.zero),
                    const SizedBox(width: 6),
                    _buildAlignPresetButton('Bottom', const Offset(0, 60)),
                  ],
                ),
              ),
            ),

          // AI Lighting, Shadow, Warmth & Reflection Controls
          if (_showLightingControls)
            Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.frenchPorcelain,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.borderLight),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _buildLightingPresetChip('soft_studio', 'Soft Studio', item),
                        const SizedBox(width: 6),
                        _buildLightingPresetChip('natural_daylight', 'Natural Daylight', item),
                        const SizedBox(width: 6),
                        _buildLightingPresetChip('commercial', 'Commercial', item),
                        const SizedBox(width: 8),
                        FilterChip(
                          label: const Text('Reflection', style: TextStyle(fontSize: 11)),
                          selected: item.enableReflection,
                          onSelected: (v) {
                            setState(() {
                              item.recordSnapshot();
                              item.enableReflection = v;
                              item.harmonizedPreviewBytes = null;
                            });
                          },
                          visualDensity: VisualDensity.compact,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 4),
                  _buildStudioSliderRow(
                    label: 'Shadow',
                    value: item.shadowIntensity,
                    min: 0.0,
                    max: 1.5,
                    onChanged: (v) => setState(() {
                      item.shadowIntensity = v;
                      item.harmonizedPreviewBytes = null;
                    }),
                  ),
                  _buildStudioSliderRow(
                    label: 'Lighting',
                    value: item.lightingIntensity,
                    min: 0.5,
                    max: 1.5,
                    onChanged: (v) => setState(() {
                      item.lightingIntensity = v;
                      item.harmonizedPreviewBytes = null;
                    }),
                  ),
                  _buildStudioSliderRow(
                    label: 'Warm/Cool',
                    value: item.warmth,
                    min: -1.0,
                    max: 1.0,
                    onChanged: (v) => setState(() {
                      item.warmth = v;
                      item.harmonizedPreviewBytes = null;
                    }),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      alignment: WrapAlignment.end,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        TextButton.icon(
                          onPressed: _resetTransform,
                          icon: const Icon(Icons.restart_alt, size: 15),
                          label: const Text('Reset', style: TextStyle(fontSize: 12)),
                        ),
                        ElevatedButton.icon(
                          onPressed: item.isHarmonizing ? null : _previewAIHarmonize,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.umbra,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          icon: const Icon(Icons.auto_awesome, size: 14),
                          label: Text(
                            item.harmonizedPreviewBytes != null ? 'Reapply AI Blend' : 'AI Blend Preview',
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildNudgeButton(IconData icon, Offset delta) {
    return InkWell(
      onTap: () {
        setState(() {
          _activeItem.recordSnapshot();
          _activeItem.position += delta;
        });
      },
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: AppColors.frenchPorcelain,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: AppColors.borderLight),
        ),
        child: Icon(icon, size: 16, color: AppColors.umbra),
      ),
    );
  }

  Widget _buildAlignPresetButton(String label, Offset pos) {
    return InkWell(
      onTap: () {
        setState(() {
          _activeItem.recordSnapshot();
          _activeItem.position = pos;
        });
      },
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: AppColors.frenchPorcelain,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: AppColors.borderLight),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: AppColors.umbra,
          ),
        ),
      ),
    );
  }

  Widget _buildBackgroundSelector() {
    return Container(
      color: AppColors.surface,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.productCategory != null &&
              widget.productCategory!.trim().isNotEmpty) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: AppColors.hudson.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: AppColors.countryRubble.withValues(alpha: 0.5),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.auto_awesome, size: 14, color: AppColors.umbra),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'Recommended setups for ${widget.productCategory}',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppColors.umbra,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          // Category Filter Chips + Gallery Background Button
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 6.0),
                  child: ActionChip(
                    avatar: Icon(
                      Icons.add_photo_alternate_rounded,
                      size: 15,
                      color: _activeItem.selectedBackground.isCustomImage
                          ? Colors.white
                          : AppColors.terracotta,
                    ),
                    label: const Text('Gallery'),
                    onPressed: _pickGalleryBackground,
                    backgroundColor: _activeItem.selectedBackground.isCustomImage
                        ? AppColors.terracotta
                        : AppColors.terracotta.withValues(alpha: 0.1),
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _activeItem.selectedBackground.isCustomImage
                          ? Colors.white
                          : AppColors.terracotta,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(
                        color: AppColors.terracotta.withValues(alpha: 0.4),
                      ),
                    ),
                  ),
                ),
                ...BackgroundCategory.values.map((cat) {
                final isSelected = cat == _selectedCategory;
                return Padding(
                  padding: const EdgeInsets.only(right: 6.0),
                  child: FilterChip(
                    avatar: Icon(
                      cat.icon,
                      size: 14,
                      color: isSelected ? Colors.white : AppColors.umbra,
                    ),
                    label: Text(cat.displayName),
                    selected: isSelected,
                    onSelected: (_) => setState(() => _selectedCategory = cat),
                    selectedColor: AppColors.umbra,
                    backgroundColor: AppColors.frenchPorcelain,
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                      color: isSelected ? Colors.white : AppColors.umbra,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(
                        color: isSelected ? AppColors.umbra : AppColors.borderLight,
                      ),
                    ),
                    showCheckmark: false,
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  ),
                );
              }),
            ],
            ),
          ),

          const SizedBox(height: 8),

          // Scrollable Background Gallery Cards
          SizedBox(
            height: 100,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _filteredBackgrounds.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final bg = _filteredBackgrounds[index];
                final isSelected = bg.id == _activeItem.selectedBackground.id;

                return GestureDetector(
                  onTap: () => _onSelectBackground(bg),
                  child: Column(
                    children: [
                      Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isSelected ? AppColors.umbra : AppColors.borderLight,
                            width: isSelected ? 2.5 : 1.0,
                          ),
                          boxShadow: isSelected
                              ? [
                                  BoxShadow(
                                    color: AppColors.umbra.withValues(alpha: 0.18),
                                    blurRadius: 8,
                                    offset: const Offset(0, 3),
                                  ),
                                ]
                              : null,
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              CustomPaint(
                                painter: ProductBackgroundPainter(
                                  background: bg,
                                  isThumbnail: true,
                                ),
                              ),
                              if (isSelected)
                                Positioned(
                                  top: 4,
                                  right: 4,
                                  child: Container(
                                    padding: const EdgeInsets.all(2),
                                    decoration: const BoxDecoration(
                                      color: AppColors.umbra,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(Icons.check,
                                        size: 10, color: Colors.white),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      SizedBox(
                        width: 74,
                        child: Text(
                          bg.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                            color: isSelected ? AppColors.umbra : AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomBar() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
      child: SafeArea(
        top: false,
        child: SizedBox(
          width: double.infinity,
          height: 48,
          child: ElevatedButton(
            onPressed: _isSaving ? null : _saveAndApply,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.umbra,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: _isSaving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation(Colors.white),
                    ),
                  )
                : const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.check_circle_outline_rounded, size: 18),
                      SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          'Preview Final Photo',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildToolbarChip({
    required IconData icon,
    required String label,
    bool active = false,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: active
              ? AppColors.umbra.withValues(alpha: 0.12)
              : AppColors.frenchPorcelain,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: active ? AppColors.umbra : AppColors.borderLight,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: active ? AppColors.terracotta : AppColors.umbra),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                color: AppColors.umbra,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLightingPresetChip(String id, String label, StudioItem item) {
    final selected = item.lightingPreset == id;
    return ChoiceChip(
      label: Text(label, style: const TextStyle(fontSize: 11)),
      selected: selected,
      onSelected: (_) {
        setState(() {
          item.recordSnapshot();
          item.lightingPreset = id;
          item.harmonizedPreviewBytes = null;
        });
      },
      selectedColor: AppColors.umbra.withValues(alpha: 0.14),
      visualDensity: VisualDensity.compact,
    );
  }

  Widget _buildStudioSliderRow({
    required String label,
    required double value,
    required double min,
    required double max,
    required ValueChanged<double> onChanged,
  }) {
    return Row(
      children: [
        SizedBox(
          width: 68,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppColors.umbra,
            ),
          ),
        ),
        Expanded(
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 2.5,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5.5),
              activeTrackColor: AppColors.umbra,
              inactiveTrackColor: AppColors.borderLight,
              thumbColor: AppColors.umbra,
            ),
            child: Slider(
              value: value.clamp(min, max),
              min: min,
              max: max,
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }
}

class _FinalPhotoPreviewScreen extends StatefulWidget {
  final String originalPath;
  final Uint8List? previewBytes;
  final Uint8List? transparentBytes;
  final ProductBackground background;
  final double shadowIntensity;
  final double lightingIntensity;
  final double warmth;
  final String lightingPreset;
  final double scale;
  final Offset position;
  final double rotation;

  const _FinalPhotoPreviewScreen({
    required this.originalPath,
    required this.previewBytes,
    required this.transparentBytes,
    required this.background,
    required this.shadowIntensity,
    required this.lightingIntensity,
    required this.warmth,
    required this.lightingPreset,
    required this.scale,
    required this.position,
    required this.rotation,
  });

  @override
  State<_FinalPhotoPreviewScreen> createState() =>
      _FinalPhotoPreviewScreenState();
}

class _FinalPhotoPreviewScreenState extends State<_FinalPhotoPreviewScreen> {
  bool _showOriginal = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.frenchPorcelain,
      appBar: AppBar(
        backgroundColor: AppColors.umbra,
        foregroundColor: AppColors.frenchPorcelain,
        elevation: 0,
        title: const Text(
          'Final Photo Preview',
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: InkWell(
                onTap: () => setState(() => _showOriginal = !_showOriginal),
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.45)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _showOriginal ? Icons.auto_awesome : Icons.compare_rounded,
                        color: Colors.white,
                        size: 15,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _showOriginal ? 'Show Final' : 'Compare Original',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // Spacious 1:1 Studio Preview Area
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: AspectRatio(
                        aspectRatio: 1.0,
                        child: Container(
                          key: const ValueKey('final-photo-preview-card'),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: AppColors.borderLight),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.10),
                                blurRadius: 20,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          padding: const EdgeInsets.all(8),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Stack(
                              key: const ValueKey('final-photo-preview-image'),
                              fit: StackFit.expand,
                              children: [
                                if (_showOriginal)
                                  Image.file(
                                    File(widget.originalPath),
                                    fit: BoxFit.contain,
                                  )
                                else if (widget.previewBytes != null)
                                  Image.memory(
                                    widget.previewBytes!,
                                    fit: BoxFit.cover,
                                  )
                                else
                                  Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      if (widget.background.isCustomImage)
                                        Image.file(
                                          File(widget.background.customImagePath!),
                                          fit: BoxFit.cover,
                                        )
                                      else
                                        CustomPaint(
                                          painter: ProductBackgroundPainter(
                                            background: widget.background,
                                          ),
                                        ),
                                      if (!widget.background.isTransparent &&
                                          !widget.background.isOriginal &&
                                          widget.shadowIntensity > 0)
                                        CustomPaint(
                                          painter: ProductContactShadowPainter(
                                            intensity: widget.shadowIntensity,
                                            scale: widget.scale,
                                            offset: widget.position,
                                          ),
                                        ),
                                      Center(
                                        child: Transform.translate(
                                          offset: widget.position,
                                          child: Transform.rotate(
                                            angle: widget.rotation,
                                            child: Transform.scale(
                                              scale: widget.scale,
                                              child: FractionallySizedBox(
                                                widthFactor: 0.80,
                                                heightFactor: 0.80,
                                                child: widget.transparentBytes != null &&
                                                        !widget.background.isOriginal
                                                    ? ColorFiltered(
                                                        colorFilter: ImageCompositionService
                                                            .buildLightingColorFilter(
                                                          lightingIntensity:
                                                              widget.lightingIntensity,
                                                          warmth: widget.warmth,
                                                          background: widget.background,
                                                          lightingPreset:
                                                              widget.lightingPreset,
                                                        ),
                                                        child: Image.memory(
                                                          widget.transparentBytes!,
                                                          fit: BoxFit.contain,
                                                        ),
                                                      )
                                                    : Image.file(
                                                        File(widget.originalPath),
                                                        fit: BoxFit.contain,
                                                      ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                Positioned(
                                  top: 10,
                                  left: 10,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.62),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      _showOriginal ? 'Original Photo' : 'AI Studio Final',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${widget.background.name} • 1080×1080 HD',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Organized Bottom Action Sheet (2x2 Grid + Approve CTA)
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.06),
                  blurRadius: 14,
                  offset: const Offset(0, -4),
                ),
              ],
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _buildPreviewActionBtn(
                            icon: Icons.wallpaper_rounded,
                            label: 'Change Background',
                            onTap: () => Navigator.pop(context, 'background'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _buildPreviewActionBtn(
                            icon: Icons.tune_rounded,
                            label: 'Adjust Lighting',
                            onTap: () => Navigator.pop(context, 'lighting'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _buildPreviewActionBtn(
                            icon: Icons.auto_fix_high_rounded,
                            label: 'Enhance Again',
                            onTap: () => Navigator.pop(context, 'enhance'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _buildPreviewActionBtn(
                            icon: Icons.camera_alt_outlined,
                            label: 'Retake / Replace',
                            onTap: () => Navigator.pop(context, 'retake'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton.icon(
                        onPressed: () => Navigator.pop(context, 'approve'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.umbra,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        icon: const Icon(Icons.check_circle_rounded, size: 20),
                        label: const Text(
                          'Approve & Continue',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPreviewActionBtn({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return OutlinedButton.icon(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.umbra,
        backgroundColor: AppColors.frenchPorcelain,
        side: BorderSide(color: AppColors.borderLight),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      icon: Icon(icon, size: 16),
      label: Text(
        label,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );
  }
}
