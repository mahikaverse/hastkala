import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/localization/language_provider.dart';
import '../../../../core/models/models.dart';
import '../../../../core/services/data_service.dart';
import '../../../../core/utils/app_notification.dart';
import '../../../../core/widgets/adaptive_product_image.dart';

class SellerEditProductScreen extends StatefulWidget {
  final String productId;
  final String? newImagePath;
  const SellerEditProductScreen({super.key, required this.productId, this.newImagePath});

  @override
  State<SellerEditProductScreen> createState() => _SellerEditProductScreenState();
}

class _SellerEditProductScreenState extends State<SellerEditProductScreen> {
  final DataService _data = DataService();
  final _formKey = GlobalKey<FormState>();
  final ImagePicker _picker = ImagePicker();

  late TextEditingController _nameCtrl;
  late TextEditingController _descCtrl;
  late TextEditingController _categoryCtrl;
  late TextEditingController _materialCtrl;
  late TextEditingController _craftTypeCtrl;
  late TextEditingController _sizeCtrl;
  late TextEditingController _weightCtrl;
  late TextEditingController _stockCtrl;
  late TextEditingController _priceCtrl;
  late TextEditingController _discountPriceCtrl;
  late TextEditingController _tagsCtrl;
  late TextEditingController _shippingCtrl;

  MarketplaceProduct? _product;
  List<String> _imageUrls = [];
  int _selectedPreviewIndex = 0;
  bool _hasUnsavedChanges = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _product = _data.getProduct(widget.productId);

    final p = _product;
    _imageUrls = List<String>.from(p?.imageUrls ?? []);
    if (widget.newImagePath != null && !_imageUrls.contains(widget.newImagePath)) {
      _imageUrls.insert(0, widget.newImagePath!);
      _hasUnsavedChanges = true;
    }

    _nameCtrl = TextEditingController(text: p?.name ?? '');
    _descCtrl = TextEditingController(text: p?.description ?? '');
    _categoryCtrl = TextEditingController(text: p?.category ?? '');
    _materialCtrl = TextEditingController(text: p?.material ?? '');
    _craftTypeCtrl = TextEditingController(text: p?.craftType ?? '');
    _sizeCtrl = TextEditingController(text: p?.dimensions ?? '');
    _weightCtrl = TextEditingController(text: p?.weight ?? '');
    _stockCtrl = TextEditingController(text: '${p?.stockQuantity ?? 0}');
    _priceCtrl = TextEditingController(text: p != null ? '${p.price.toInt()}' : '');
    _discountPriceCtrl = TextEditingController(text: p?.discountPrice != null ? '${p!.discountPrice!.toInt()}' : '');
    _tagsCtrl = TextEditingController(text: p?.tags.join(', ') ?? '');
    _shippingCtrl = TextEditingController(text: p?.shippingInfo ?? '');

    _nameCtrl.addListener(_markDirty);
    _descCtrl.addListener(_markDirty);
    _categoryCtrl.addListener(_markDirty);
    _materialCtrl.addListener(_markDirty);
    _craftTypeCtrl.addListener(_markDirty);
    _sizeCtrl.addListener(_markDirty);
    _weightCtrl.addListener(_markDirty);
    _stockCtrl.addListener(_markDirty);
    _priceCtrl.addListener(_markDirty);
    _discountPriceCtrl.addListener(_markDirty);
    _tagsCtrl.addListener(_markDirty);
    _shippingCtrl.addListener(_markDirty);
  }

  void _markDirty() {
    if (!_hasUnsavedChanges) setState(() => _hasUnsavedChanges = true);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    _categoryCtrl.dispose();
    _materialCtrl.dispose();
    _craftTypeCtrl.dispose();
    _sizeCtrl.dispose();
    _weightCtrl.dispose();
    _stockCtrl.dispose();
    _priceCtrl.dispose();
    _discountPriceCtrl.dispose();
    _tagsCtrl.dispose();
    _shippingCtrl.dispose();
    super.dispose();
  }

  Future<bool> _onWillPop() async {
    if (!_hasUnsavedChanges) return true;
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppDimensions.radiusMD)),
        title: Text(LanguageProvider.of(context).t('discardChanges')),
        content: Text(LanguageProvider.of(context).t('discardChangesConfirmation')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, 'keep'), child: Text(LanguageProvider.of(context).t('keepEditing'))),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'discard'),
            child: Text(LanguageProvider.of(context).t('discard'), style: const TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
    return result == 'discard';
  }

  Future<void> _addImage() async {
    final lang = LanguageProvider.of(context);
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppDimensions.radiusMD)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36, height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: AppColors.textSecondary.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Text(lang.t('addPhotos'), style: AppTextStyles.titleSmall.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              ListTile(
                leading: const Icon(Icons.camera_alt_rounded, color: AppColors.terracotta),
                title: Text(lang.t('takePhoto')),
                onTap: () => Navigator.pop(ctx, ImageSource.camera),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_rounded, color: AppColors.terracotta),
                title: Text(lang.t('chooseFromGallery')),
                onTap: () => Navigator.pop(ctx, ImageSource.gallery),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
    if (source == null || !mounted) return;
    try {
      if (source == ImageSource.camera) {
        final XFile? picked = await _picker.pickImage(
          source: ImageSource.camera,
          maxWidth: 1200,
          maxHeight: 1200,
          imageQuality: 85,
        );
        if (picked != null) {
          setState(() {
            _imageUrls.add(picked.path);
            _selectedPreviewIndex = _imageUrls.length - 1;
            _hasUnsavedChanges = true;
          });
        }
      } else {
        try {
          final List<XFile> pickedList = await _picker.pickMultiImage(
            maxWidth: 1200,
            maxHeight: 1200,
            imageQuality: 85,
          );
          if (pickedList.isNotEmpty) {
            setState(() {
              for (final f in pickedList) {
                _imageUrls.add(f.path);
              }
              _selectedPreviewIndex = _imageUrls.length - 1;
              _hasUnsavedChanges = true;
            });
          }
        } catch (_) {
          final XFile? picked = await _picker.pickImage(
            source: ImageSource.gallery,
            maxWidth: 1200,
            maxHeight: 1200,
            imageQuality: 85,
          );
          if (picked != null) {
            setState(() {
              _imageUrls.add(picked.path);
              _selectedPreviewIndex = _imageUrls.length - 1;
              _hasUnsavedChanges = true;
            });
          }
        }
      }
    } catch (e) {
      if (mounted) {
        AppNotification.showError(context, 'Could not pick image: $e');
      }
    }
  }

  void _removeImage(int index) {
    if (index < 0 || index >= _imageUrls.length) return;
    setState(() {
      _imageUrls.removeAt(index);
      if (_selectedPreviewIndex >= _imageUrls.length) {
        _selectedPreviewIndex = _imageUrls.isEmpty ? 0 : _imageUrls.length - 1;
      }
      _hasUnsavedChanges = true;
    });
  }

  void _setPrimaryImage(int index) {
    if (index <= 0 || index >= _imageUrls.length) return;
    setState(() {
      final selected = _imageUrls.removeAt(index);
      _imageUrls.insert(0, selected);
      _selectedPreviewIndex = 0;
      _hasUnsavedChanges = true;
    });
    AppNotification.showInfo(context, 'Set as primary photo');
  }

  void _showImageOptions(int index) {
    final lang = LanguageProvider.of(context);
    final isPrimary = index == 0;
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppDimensions.radiusMD)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: AppColors.textSecondary.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              if (!isPrimary)
                ListTile(
                  leading: const Icon(Icons.star_rounded, color: AppColors.terracotta),
                  title: Text(lang.t('setAsPrimary')),
                  onTap: () {
                    Navigator.pop(ctx);
                    _setPrimaryImage(index);
                  },
                ),
              ListTile(
                leading: const Icon(Icons.delete_outline_rounded, color: AppColors.error),
                title: Text(lang.t('removePhoto')),
                onTap: () {
                  Navigator.pop(ctx);
                  _removeImage(index);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_saving) return;

    final price = double.tryParse(_priceCtrl.text.trim());
    if (price == null || price <= 0) {
      AppNotification.showError(context, 'Please enter a valid price');
      return;
    }

    final stock = int.tryParse(_stockCtrl.text.trim());
    if (stock == null || stock < 0) {
      AppNotification.showError(context, 'Stock cannot be negative');
      return;
    }

    setState(() => _saving = true);

    try {
      final p = _product;
      if (p == null) return;

      final discountPrice = double.tryParse(_discountPriceCtrl.text.trim());

      final tagsRaw = _tagsCtrl.text.trim();
      final tags = tagsRaw.isEmpty ? <String>[] : tagsRaw.split(',').map((t) => t.trim()).where((t) => t.isNotEmpty).toList();

      final updated = p.copyWith(
        name: _nameCtrl.text.trim(),
        description: _descCtrl.text.trim(),
        category: _categoryCtrl.text.trim(),
        material: _materialCtrl.text.trim().isNotEmpty ? _materialCtrl.text.trim() : null,
        craftType: _craftTypeCtrl.text.trim().isNotEmpty ? _craftTypeCtrl.text.trim() : null,
        dimensions: _sizeCtrl.text.trim().isNotEmpty ? _sizeCtrl.text.trim() : null,
        weight: _weightCtrl.text.trim().isNotEmpty ? _weightCtrl.text.trim() : null,
        stockQuantity: stock,
        price: price,
        discountPrice: discountPrice,
        tags: tags,
        shippingInfo: _shippingCtrl.text.trim().isNotEmpty ? _shippingCtrl.text.trim() : null,
        imageUrls: _imageUrls.isNotEmpty ? _imageUrls : p.imageUrls,
        updatedAt: DateTime.now(),
      );

      _data.updateProduct(p.id, updated);
      _hasUnsavedChanges = false;

      if (mounted) {
        AppNotification.showSuccess(context, 'Product updated successfully');
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        AppNotification.showError(context, "Couldn't update product. Please try again.");
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final product = _product;
    if (product == null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.brown,
          foregroundColor: AppColors.cream,
          title: Text(LanguageProvider.of(context).t('editProduct'), style: AppTextStyles.titleMedium.copyWith(color: AppColors.cream)),
        ),
        body: Center(child: Text(LanguageProvider.of(context).t('productNotFound'))),
      );
    }

    return PopScope(
      canPop: !_hasUnsavedChanges,
      onPopInvokedWithResult: (didPop, _) async {
        if (!didPop && _hasUnsavedChanges) {
          final discard = await _onWillPop();
          if (discard && mounted) Navigator.pop(context);
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.brown,
          foregroundColor: AppColors.cream,
          title: Text(LanguageProvider.of(context).t('editProduct'), style: AppTextStyles.titleMedium.copyWith(color: AppColors.cream)),
          centerTitle: true,
        ),
        body: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(AppDimensions.lg),
            children: [
              _buildImageEditor(product),
              const SizedBox(height: AppDimensions.lg),
              _buildTextField(_nameCtrl, 'Product Name', required: true),
              const SizedBox(height: AppDimensions.md),
              _buildTextField(_categoryCtrl, 'Category', required: true),
              const SizedBox(height: AppDimensions.md),
              _buildTextField(_materialCtrl, 'Material'),
              const SizedBox(height: AppDimensions.md),
              _buildTextField(_craftTypeCtrl, 'Craft Technique'),
              const SizedBox(height: AppDimensions.md),
              _buildTextField(_sizeCtrl, 'Size / Dimensions'),
              const SizedBox(height: AppDimensions.md),
              _buildTextField(_weightCtrl, 'Weight'),
              const SizedBox(height: AppDimensions.md),
              _buildTextField(_stockCtrl, 'Stock / Quantity', keyboardType: TextInputType.number),
              const SizedBox(height: AppDimensions.md),
              Row(
                children: [
                  Expanded(child: _buildTextField(_priceCtrl, 'Price (₹)', required: true, keyboardType: TextInputType.number)),
                  const SizedBox(width: AppDimensions.md),
                  Expanded(child: _buildTextField(_discountPriceCtrl, 'Discount Price (₹)', keyboardType: TextInputType.number)),
                ],
              ),
              const SizedBox(height: AppDimensions.md),
              _buildTextField(_shippingCtrl, 'Shipping Info'),
              const SizedBox(height: AppDimensions.md),
              _buildTextField(_tagsCtrl, 'Tags (comma separated)'),
              const SizedBox(height: AppDimensions.md),
              _buildTextField(_descCtrl, 'Description', maxLines: 12, minLines: 3),
              const SizedBox(height: AppDimensions.xxl),
            ],
          ),
        ),
        bottomNavigationBar: _buildSaveBar(),
      ),
    );
  }

  Widget _buildImageEditor(MarketplaceProduct product) {
    final lang = LanguageProvider.of(context);
    final hasImages = _imageUrls.isNotEmpty;
    final currentImage = hasImages
        ? (_selectedPreviewIndex < _imageUrls.length ? _imageUrls[_selectedPreviewIndex] : _imageUrls.first)
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Hero Image Preview
        Container(
          width: double.infinity,
          height: 220,
          decoration: BoxDecoration(
            color: AppColors.warmBeige.withValues(alpha: 0.3),
            borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
            border: Border.all(color: AppColors.borderLight),
          ),
          child: Stack(
            children: [
              if (currentImage != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
                  child: currentImage.startsWith('http') || currentImage.startsWith('assets/')
                      ? AdaptiveProductImage(
                          imageUrl: currentImage,
                          width: double.infinity,
                          height: 220,
                          fit: BoxFit.cover,
                        )
                      : Image.file(
                          File(currentImage),
                          width: double.infinity,
                          height: 220,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const Center(
                            child: Icon(Icons.broken_image_rounded, size: 48, color: AppColors.textSecondary),
                          ),
                        ),
                )
              else
                InkWell(
                  onTap: _addImage,
                  borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.add_a_photo_rounded, size: 44, color: AppColors.textSecondary.withValues(alpha: 0.6)),
                        const SizedBox(height: 8),
                        Text(
                          lang.t('addPhotos'),
                          style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ),

              // Primary Badge
              if (hasImages && _selectedPreviewIndex == 0)
                Positioned(
                  top: 10,
                  left: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.terracotta,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(color: Colors.black.withValues(alpha: 0.2), blurRadius: 4, offset: const Offset(0, 2)),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.star_rounded, size: 13, color: Colors.white),
                        const SizedBox(width: 4),
                        Text(
                          lang.t('primaryPhoto'),
                          style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ),

              // Add / Change button
              Positioned(
                bottom: 10,
                right: 10,
                child: InkWell(
                  onTap: _addImage,
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.add_photo_alternate_rounded, size: 16, color: Colors.white),
                        const SizedBox(width: 6),
                        Text(
                          lang.t('addPhotos'),
                          style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 10),

        // Thumbnails row
        if (hasImages) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Photos (${_imageUrls.length})',
                style: AppTextStyles.bodySmall.copyWith(fontWeight: FontWeight.bold, color: AppColors.charcoal),
              ),
              Text(
                'Tap to preview • Long press for options',
                style: AppTextStyles.caption.copyWith(color: AppColors.textSecondary, fontSize: 10),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 76,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _imageUrls.length + 1,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (ctx, index) {
                if (index == _imageUrls.length) {
                  return InkWell(
                    onTap: _addImage,
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.borderLight),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.add_rounded, size: 24, color: AppColors.terracotta),
                          const SizedBox(height: 2),
                          Text('Add', style: AppTextStyles.caption.copyWith(color: AppColors.terracotta, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                  );
                }

                final imgUrl = _imageUrls[index];
                final isSelected = index == _selectedPreviewIndex;
                final isPrimary = index == 0;

                return GestureDetector(
                  onTap: () => setState(() => _selectedPreviewIndex = index),
                  onLongPress: () => _showImageOptions(index),
                  child: Stack(
                    children: [
                      Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: isSelected
                                ? AppColors.terracotta
                                : (isPrimary ? AppColors.oliveGreen : AppColors.borderLight),
                            width: isSelected ? 2.5 : 1,
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(7),
                          child: imgUrl.startsWith('http') || imgUrl.startsWith('assets/')
                              ? AdaptiveProductImage(imageUrl: imgUrl, fit: BoxFit.cover)
                              : Image.file(File(imgUrl), fit: BoxFit.cover),
                        ),
                      ),
                      if (isPrimary)
                        Positioned(
                          bottom: 0,
                          left: 0,
                          right: 0,
                          child: Container(
                            decoration: const BoxDecoration(
                              color: AppColors.oliveGreen,
                              borderRadius: BorderRadius.vertical(bottom: Radius.circular(7)),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: const Text(
                              'PRIMARY',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                      Positioned(
                        top: 2,
                        right: 2,
                        child: InkWell(
                          onTap: () => _removeImage(index),
                          child: Container(
                            padding: const EdgeInsets.all(2),
                            decoration: const BoxDecoration(
                              color: Colors.black54,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.close_rounded, size: 12, color: Colors.white),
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
      ],
    );
  }

  Widget _buildTextField(
    TextEditingController ctrl,
    String label, {
    bool required = false,
    int maxLines = 1,
    int? minLines,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return TextFormField(
      controller: ctrl,
      maxLines: maxLines,
      minLines: minLines,
      keyboardType: keyboardType,
      validator: required ? (v) => (v == null || v.trim().isEmpty) ? 'Required' : null : null,
      decoration: InputDecoration(
        labelText: label,
        labelStyle: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
        filled: true,
        fillColor: AppColors.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
          borderSide: const BorderSide(color: AppColors.borderLight),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
          borderSide: const BorderSide(color: AppColors.borderLight),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
          borderSide: const BorderSide(color: AppColors.terracotta, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
          borderSide: const BorderSide(color: AppColors.error),
        ),
      ),
    );
  }

  Widget _buildSaveBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(AppDimensions.lg, 8, AppDimensions.lg, AppDimensions.lg),
      decoration: BoxDecoration(
        color: AppColors.surface,
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10, offset: const Offset(0, -2))],
      ),
      child: SafeArea(
        child: SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: _saving ? null : _save,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.terracotta,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppDimensions.radiusMD)),
            ),
            child: _saving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                  )
                : Text(LanguageProvider.of(context).t('saveChanges'), style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
        ),
      ),
    );
  }
}
