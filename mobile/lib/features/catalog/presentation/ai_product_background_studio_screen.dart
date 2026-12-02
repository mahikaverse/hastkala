import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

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
  bool isProcessing;

  // History stack for Undo
  final List<_StudioStateSnapshot> history = [];

  StudioItem({
    required this.originalPath,
    this.transparentBytes,
    required this.selectedBackground,
    this.position = Offset.zero,
    this.scale = 1.0,
    double rotation = 0.0,
    this.isProcessing = false,
  }) : _rotation = rotation;

  void recordSnapshot() {
    history.add(_StudioStateSnapshot(
      background: selectedBackground,
      position: position,
      scale: scale,
      rotation: rotation,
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

  _StudioStateSnapshot({
    required this.background,
    required this.position,
    required this.scale,
    required this.rotation,
  });
}

class AIProductBackgroundStudioScreen extends StatefulWidget {
  final String initialImagePath;
  final List<String>? initialAdditionalImages;
  final String? initialTransparentBase64;
  final String? productCategory;

  const AIProductBackgroundStudioScreen({
    super.key,
    required this.initialImagePath,
    this.initialAdditionalImages,
    this.initialTransparentBase64,
    this.productCategory,
  });

  @override
  State<AIProductBackgroundStudioScreen> createState() =>
      _AIProductBackgroundStudioScreenState();
}

class _AIProductBackgroundStudioScreenState
    extends State<AIProductBackgroundStudioScreen> {
  static const double _minScale = 0.4;
  static const double _maxScale = 3.0;

  final ImageCompositionService _compositionService = ImageCompositionService();

  // Multi-image list
  final List<StudioItem> _items = [];
  int _currentIndex = 0;

  // UI state
  BackgroundCategory _selectedCategory = BackgroundCategory.all;
  String _searchQuery = '';
  final TextEditingController _searchCtrl = TextEditingController();
  bool _showBeforeAfter = false;
  bool _isSaving = false;
  bool _showPositionControls = false;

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

    // Pre-select recommended background for this category if available
    final recommendedList = ProductBackground.getRecommended(widget.productCategory);
    final initialBg = recommendedList.isNotEmpty
        ? recommendedList.first
        : ProductBackground.defaultBackground;

    final primaryItem = StudioItem(
      originalPath: widget.initialImagePath,
      transparentBytes: primaryTransparent,
      selectedBackground: initialBg,
    );
    _items.add(primaryItem);

    // If initial transparent wasn't provided, trigger background removal
    if (primaryTransparent == null) {
      _processBackgroundRemoval(primaryItem);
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
    });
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

  Future<void> _saveAndApply() async {
    setState(() => _isSaving = true);

    try {
      final List<String> editedPaths = [];

      for (int i = 0; i < _items.length; i++) {
        final item = _items[i];
        final savedPath = await _compositionService.compositeAndSave(
          originalPath: item.originalPath,
          transparentBytes: item.transparentBytes,
          background: item.selectedBackground,
          position: item.position,
          scale: item.scale,
          rotation: item.rotation,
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
      body: Column(
        children: [
          // 1. Horizontal multi-image thumbnail strip (if multiple images or add button)
          _buildMultiImageStrip(),

          // 2. Interactive Center Preview Canvas
          Expanded(
            child: _buildInteractiveCanvas(),
          ),

          // 3. Compact Toolbar & Adjustment Controls
          _buildControlsBar(),

          // 4. Background Selection Library & Category Tabs
          _buildBackgroundSelector(),
        ],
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
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: AppColors.frenchPorcelain,
            ),
          ),
          Text(
            'Choose professional lighting & backdrops',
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
        final canvasW = constraints.maxWidth;
        final canvasH = constraints.maxHeight;

        return ClipRect(
          child: Stack(
            fit: StackFit.expand,
            children: [
              // 1. Background Layer
              if (item.selectedBackground.isCustomImage)
                Image.file(
                  File(item.selectedBackground.customImagePath!),
                  width: canvasW,
                  height: canvasH,
                  fit: BoxFit.cover,
                )
              else
                CustomPaint(
                  size: Size(canvasW, canvasH),
                  painter: ProductBackgroundPainter(
                    background: item.selectedBackground,
                  ),
                ),

              // 2. Realistic Ground Contact Shadow
              if (!item.selectedBackground.isTransparent &&
                  !item.selectedBackground.isOriginal)
                CustomPaint(
                  size: Size(canvasW, canvasH),
                  painter: ProductContactShadowPainter(
                    intensity: item.selectedBackground.shadowIntensity,
                    scale: item.scale,
                    offset: item.position,
                  ),
                ),

              // 3. Interactive Product Subject Layer (Pan / Zoom Gesture)
              GestureDetector(
                onScaleUpdate: (details) {
                  setState(() {
                    item.position += details.focalPointDelta;
                    if (details.scale != 1.0) {
                      item.scale = (item.scale * details.scale).clamp(_minScale, _maxScale);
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
                        widthFactor: 0.75,
                        heightFactor: 0.75,
                        child: item.selectedBackground.isOriginal ||
                                item.transparentBytes == null
                            ? Image.file(
                                File(item.originalPath),
                                fit: BoxFit.contain,
                              )
                            : Image.memory(
                                item.transparentBytes!,
                                fit: BoxFit.contain,
                              ),
                      ),
                    ),
                  ),
                ),
              ),
              ),

              // Loading overlay if AI background removal is in flight
              if (item.isProcessing)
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
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.0,
                              valueColor: AlwaysStoppedAnimation(AppColors.umbra),
                            ),
                          ),
                          SizedBox(width: 12),
                          Text(
                            'AI Removing Background...',
                            style: TextStyle(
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
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Zoom Out
              IconButton(
                icon: const Icon(Icons.zoom_out, size: 20, color: AppColors.umbra),
                tooltip: 'Zoom Out',
                onPressed: () {
                  setState(() {
                    item.recordSnapshot();
                    item.scale = (item.scale - 0.1).clamp(_minScale, _maxScale);
                  });
                },
              ),

              // Zoom Level Slider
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
                      setState(() => item.scale = val);
                    },
                  ),
                ),
              ),

              // Zoom In
              IconButton(
                icon: const Icon(Icons.zoom_in, size: 20, color: AppColors.umbra),
                tooltip: 'Zoom In',
                onPressed: () {
                  setState(() {
                    item.recordSnapshot();
                    item.scale = (item.scale + 0.1).clamp(_minScale, _maxScale);
                  });
                },
              ),

              const SizedBox(width: 4),

              // Toggle Fine Position Controls
              IconButton(
                icon: Icon(
                  Icons.open_with_rounded,
                  size: 18,
                  color: _showPositionControls ? AppColors.countryRubble : AppColors.umbra,
                ),
                tooltip: 'Adjust Position',
                onPressed: () => setState(() => _showPositionControls = !_showPositionControls),
              ),

              // Fine Rotate -5° & +5° with live angle indicator
              IconButton(
                icon: const Icon(Icons.rotate_left_rounded, size: 20, color: AppColors.umbra),
                tooltip: 'Rotate Left 5°',
                onPressed: () => _rotateBy(-0.08726646259971647),
              ),
              Text(
                '${(_activeItem.rotation * 180 / 3.141592653589793).round()}°',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: AppColors.umbra,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.rotate_right_rounded, size: 20, color: AppColors.umbra),
                tooltip: 'Rotate Right 5°',
                onPressed: () => _rotateBy(0.08726646259971647),
              ),

              // Reset Button
              IconButton(
                icon: const Icon(Icons.refresh_rounded, size: 20, color: AppColors.umbra),
                tooltip: 'Reset',
                onPressed: _resetTransform,
              ),

              // Undo Button
              IconButton(
                icon: const Icon(Icons.undo_rounded, size: 20, color: AppColors.umbra),
                tooltip: 'Undo',
                onPressed: _undo,
              ),
            ],
          ),

          // Secondary fine nudge position controls
          if (_showPositionControls)
            Padding(
              padding: const EdgeInsets.only(bottom: 6.0),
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
                  Text(
                    'Recommended setups for ${widget.productCategory}',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.umbra,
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
                      Text(
                        'Apply Background & Save',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
