import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../app/router.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/guidance/guidance.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/models/models.dart';
import '../../../../core/services/data_service.dart';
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
  late TextEditingController _colorCtrl;
  late TextEditingController _brandCtrl;
  late TextEditingController _supplierCtrl;
  late TextEditingController _sizeCtrl;
  late TextEditingController _weightCtrl;
  late TextEditingController _stockCtrl;
  late TextEditingController _minOrderQtyCtrl;
  late TextEditingController _restockingTimeCtrl;
  late TextEditingController _productionCapacityCtrl;
  late TextEditingController _makingTimeCtrl;
  late TextEditingController _makingProcessCtrl;
  late TextEditingController _craftStoryCtrl;
  late TextEditingController _culturalSigCtrl;
  late TextEditingController _locationCtrl;
  late TextEditingController _artisanNameCtrl;
  late TextEditingController _artisanCraftCtrl;
  late TextEditingController _artisanLocationCtrl;
  late TextEditingController _artisanIntroCtrl;
  late TextEditingController _priceCtrl;
  late TextEditingController _discountPriceCtrl;
  late TextEditingController _tagsCtrl;
  late TextEditingController _shippingCtrl;
  final Map<String, TextEditingController> _specCtrls = {};

  String _productType = 'Handmade';
  bool _isPublished = true;
  bool _customizationAvailable = false;
  bool _bulkOrderAvailable = false;
  bool _reorderAvailable = false;

  MarketplaceProduct? _product;
  String? _pendingImagePath;
  bool _hasUnsavedChanges = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _product = _data.getProduct(widget.productId);
    _pendingImagePath = widget.newImagePath;

    final p = _product;
    final meta = p?.metadata ?? const <String, dynamic>{};
    _productType = (meta['productType'] ?? (p?.subcategory.isNotEmpty == true ? p!.subcategory : 'Handmade')).toString();
    if (_productType != 'Ready-made') _productType = 'Handmade';
    _isPublished = p?.isPublished ?? true;
    _customizationAvailable = meta['customizationAvailable'] == true;
    _bulkOrderAvailable = meta['bulkOrderAvailable'] == true;
    _reorderAvailable = meta['reorderAvailable'] == true;

    _nameCtrl = TextEditingController(text: p?.name ?? '');
    _descCtrl = TextEditingController(text: p?.description ?? '');
    _categoryCtrl = TextEditingController(text: p?.category ?? '');
    _materialCtrl = TextEditingController(text: p?.material ?? '');
    _craftTypeCtrl = TextEditingController(text: p?.craftType ?? '');
    _colorCtrl = TextEditingController(text: (meta['color'] ?? '').toString());
    _brandCtrl = TextEditingController(text: (meta['brand'] ?? '').toString());
    _supplierCtrl = TextEditingController(text: (meta['supplierDetails'] ?? '').toString());
    _sizeCtrl = TextEditingController(text: p?.dimensions ?? '');
    _weightCtrl = TextEditingController(text: p?.weight ?? '');
    _stockCtrl = TextEditingController(text: '${p?.stockQuantity ?? 0}');
    _minOrderQtyCtrl = TextEditingController(text: meta['minOrderQuantity'] != null ? '${meta['minOrderQuantity']}' : '');
    _restockingTimeCtrl = TextEditingController(text: (meta['restockingTime'] ?? '').toString());
    _productionCapacityCtrl = TextEditingController(text: (meta['productionCapacity'] ?? '').toString());
    _makingTimeCtrl = TextEditingController(text: (meta['makingTime'] ?? '').toString());
    _makingProcessCtrl = TextEditingController(text: (meta['makingProcess'] ?? '').toString());
    _craftStoryCtrl = TextEditingController(text: (meta['craftStory'] ?? '').toString());
    _culturalSigCtrl = TextEditingController(text: (meta['culturalSignificance'] ?? '').toString());
    _locationCtrl = TextEditingController(text: (meta['location'] ?? '').toString());
    _artisanNameCtrl = TextEditingController(text: (meta['artisanName'] ?? '').toString());
    _artisanCraftCtrl = TextEditingController(text: (meta['artisanCraft'] ?? '').toString());
    _artisanLocationCtrl = TextEditingController(text: (meta['artisanLocation'] ?? '').toString());
    _artisanIntroCtrl = TextEditingController(text: (meta['artisanIntro'] ?? '').toString());
    _priceCtrl = TextEditingController(text: p != null ? '${p.price.toInt()}' : '');
    _discountPriceCtrl = TextEditingController(text: p?.discountPrice != null ? '${p!.discountPrice!.toInt()}' : '');
    _tagsCtrl = TextEditingController(text: p?.tags.join(', ') ?? '');
    _shippingCtrl = TextEditingController(text: p?.shippingInfo ?? '');

    if (meta['categorySpecs'] is Map) {
      final rawSpecs = Map<String, dynamic>.from(meta['categorySpecs'] as Map);
      for (final entry in rawSpecs.entries) {
        final ctrl = TextEditingController(text: entry.value?.toString() ?? '');
        ctrl.addListener(_markDirty);
        _specCtrls[entry.key] = ctrl;
      }
    }

    for (final c in [
      _nameCtrl,
      _descCtrl,
      _categoryCtrl,
      _materialCtrl,
      _craftTypeCtrl,
      _colorCtrl,
      _brandCtrl,
      _supplierCtrl,
      _sizeCtrl,
      _weightCtrl,
      _stockCtrl,
      _minOrderQtyCtrl,
      _restockingTimeCtrl,
      _productionCapacityCtrl,
      _makingTimeCtrl,
      _makingProcessCtrl,
      _craftStoryCtrl,
      _culturalSigCtrl,
      _locationCtrl,
      _artisanNameCtrl,
      _artisanCraftCtrl,
      _artisanLocationCtrl,
      _artisanIntroCtrl,
      _priceCtrl,
      _discountPriceCtrl,
      _tagsCtrl,
      _shippingCtrl,
    ]) {
      c.addListener(_markDirty);
    }
  }

  void _markDirty() {
    if (!_hasUnsavedChanges) setState(() => _hasUnsavedChanges = true);
  }

  @override
  void dispose() {
    for (final c in [
      _nameCtrl,
      _descCtrl,
      _categoryCtrl,
      _materialCtrl,
      _craftTypeCtrl,
      _colorCtrl,
      _brandCtrl,
      _supplierCtrl,
      _sizeCtrl,
      _weightCtrl,
      _stockCtrl,
      _minOrderQtyCtrl,
      _restockingTimeCtrl,
      _productionCapacityCtrl,
      _makingTimeCtrl,
      _makingProcessCtrl,
      _craftStoryCtrl,
      _culturalSigCtrl,
      _locationCtrl,
      _artisanNameCtrl,
      _artisanCraftCtrl,
      _artisanLocationCtrl,
      _artisanIntroCtrl,
      _priceCtrl,
      _discountPriceCtrl,
      _tagsCtrl,
      _shippingCtrl,
    ]) {
      c.dispose();
    }
    for (final c in _specCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<bool> _onWillPop() async {
    if (!_hasUnsavedChanges) return true;
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppDimensions.radiusMD)),
        title: const Text('Discard changes?'),
        content: const Text('You have unsaved changes that will be lost.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, 'keep'), child: const Text('Keep Editing')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'discard'),
            child: const Text('Discard', style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
    return result == 'discard';
  }

  void _changeImage() async {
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
              Text('Change Product Image', style: AppTextStyles.titleSmall.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              ListTile(
                leading: const Icon(Icons.camera_alt_rounded, color: AppColors.terracotta),
                title: const Text('Take Photo'),
                onTap: () => Navigator.pop(ctx, ImageSource.camera),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_rounded, color: AppColors.terracotta),
                title: const Text('Choose from Gallery'),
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
      final XFile? picked = await _picker.pickImage(
        source: source,
        maxWidth: 1200,
        maxHeight: 1200,
        imageQuality: 85,
      );
      if (picked != null) {
        setState(() {
          _pendingImagePath = picked.path;
          _hasUnsavedChanges = true;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not pick image: $e'), backgroundColor: AppColors.error),
        );
      }
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_saving) return;

    final price = double.tryParse(_priceCtrl.text.trim());
    if (price == null || price <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a valid price'), backgroundColor: AppColors.error),
      );
      return;
    }

    final stock = int.tryParse(_stockCtrl.text.trim());
    if (stock == null || stock < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Stock cannot be negative'), backgroundColor: AppColors.error),
      );
      return;
    }

    setState(() => _saving = true);

    try {
      final p = _product;
      if (p == null) return;

      List<String> newImageUrls = List.from(p.imageUrls);
      if (_pendingImagePath != null) {
        newImageUrls = [
          _pendingImagePath!,
          if (p.imageUrls.length > 1) ...p.imageUrls.skip(1),
        ];
      }

      final discountPrice = double.tryParse(_discountPriceCtrl.text.trim());

      final tagsRaw = _tagsCtrl.text.trim();
      final tags = tagsRaw.isEmpty ? <String>[] : tagsRaw.split(',').map((t) => t.trim()).where((t) => t.isNotEmpty).toList();

      final existingMeta = Map<String, dynamic>.from(p.metadata ?? const <String, dynamic>{});
      final updatedMeta = <String, dynamic>{
        ...existingMeta,
        'productType': _productType,
        'color': _colorCtrl.text.trim().isNotEmpty ? _colorCtrl.text.trim() : null,
        'brand': _brandCtrl.text.trim().isNotEmpty ? _brandCtrl.text.trim() : null,
        'supplierDetails': _supplierCtrl.text.trim().isNotEmpty ? _supplierCtrl.text.trim() : null,
        'minOrderQuantity': int.tryParse(_minOrderQtyCtrl.text.trim()),
        'restockingTime': _restockingTimeCtrl.text.trim().isNotEmpty ? _restockingTimeCtrl.text.trim() : null,
        'productionCapacity': _productionCapacityCtrl.text.trim().isNotEmpty ? _productionCapacityCtrl.text.trim() : null,
        'makingTime': _makingTimeCtrl.text.trim().isNotEmpty ? _makingTimeCtrl.text.trim() : null,
        'makingProcess': _makingProcessCtrl.text.trim().isNotEmpty ? _makingProcessCtrl.text.trim() : null,
        'customizationAvailable': _customizationAvailable,
        'bulkOrderAvailable': _bulkOrderAvailable,
        'reorderAvailable': _reorderAvailable,
        'craftStory': _craftStoryCtrl.text.trim().isNotEmpty ? _craftStoryCtrl.text.trim() : null,
        'culturalSignificance': _culturalSigCtrl.text.trim().isNotEmpty ? _culturalSigCtrl.text.trim() : null,
        'location': _locationCtrl.text.trim().isNotEmpty ? _locationCtrl.text.trim() : null,
        'artisanName': _artisanNameCtrl.text.trim().isNotEmpty ? _artisanNameCtrl.text.trim() : null,
        'artisanCraft': _artisanCraftCtrl.text.trim().isNotEmpty ? _artisanCraftCtrl.text.trim() : null,
        'artisanLocation': _artisanLocationCtrl.text.trim().isNotEmpty ? _artisanLocationCtrl.text.trim() : null,
        'artisanIntro': _artisanIntroCtrl.text.trim().isNotEmpty ? _artisanIntroCtrl.text.trim() : null,
        if (_specCtrls.isNotEmpty)
          'categorySpecs': {
            for (final e in _specCtrls.entries) e.key: e.value.text.trim(),
          },
      }..removeWhere((_, v) => v == null);

      final updated = p.copyWith(
        name: _nameCtrl.text.trim(),
        description: _descCtrl.text.trim(),
        category: _categoryCtrl.text.trim(),
        subcategory: _productType,
        material: _materialCtrl.text.trim().isNotEmpty ? _materialCtrl.text.trim() : null,
        craftType: _craftTypeCtrl.text.trim().isNotEmpty ? _craftTypeCtrl.text.trim() : null,
        dimensions: _sizeCtrl.text.trim().isNotEmpty ? _sizeCtrl.text.trim() : null,
        weight: _weightCtrl.text.trim().isNotEmpty ? _weightCtrl.text.trim() : null,
        stockQuantity: stock,
        isPublished: _isPublished,
        price: price,
        discountPrice: discountPrice,
        tags: tags,
        metadata: updatedMeta,
        shippingInfo: _shippingCtrl.text.trim().isNotEmpty ? _shippingCtrl.text.trim() : null,
        imageUrls: newImageUrls,
        updatedAt: DateTime.now(),
      );

      _data.updateProduct(p.id, updated);
      _hasUnsavedChanges = false;

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Product updated successfully'), backgroundColor: AppColors.oliveGreen),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Couldn't update product. Please try again."), backgroundColor: AppColors.error),
        );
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
          title: Text('Edit Product', style: AppTextStyles.titleMedium.copyWith(color: AppColors.cream)),
        ),
        body: const Center(child: Text('Product not found.')),
      );
    }

    return ScreenGuidanceScope(
      contextData: ScreenContextData(
        route: AppRoutes.editProduct,
        screenId: 'seller_edit_product',
        title: 'Edit Product',
        purpose: 'Update product title, category, material, price, stock, and craft story.',
        formState: {'productType': _productType, 'isPublished': _isPublished},
      ),
      child: PopScope(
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
          title: Text('Edit Product', style: AppTextStyles.titleMedium.copyWith(color: AppColors.cream)),
          centerTitle: true,
        ),
        body: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(AppDimensions.lg),
            children: [
              _buildImageEditor(product),
              const SizedBox(height: AppDimensions.lg),
              _buildSectionHeader('Product Details', Icons.inventory_2_outlined),
              const SizedBox(height: AppDimensions.sm),
              _buildProductTypeSelector(),
              const SizedBox(height: AppDimensions.md),
              _buildTextField(_nameCtrl, 'Product Name', required: true),
              const SizedBox(height: AppDimensions.md),
              _buildTextField(_categoryCtrl, 'Category', required: true),
              const SizedBox(height: AppDimensions.md),
              if (_productType == 'Ready-made') ...[
                _buildTextField(_brandCtrl, 'Brand Name'),
                const SizedBox(height: AppDimensions.md),
                _buildTextField(_supplierCtrl, 'Supplier Details'),
                const SizedBox(height: AppDimensions.md),
              ] else ...[
                _buildTextField(_craftTypeCtrl, 'Craft Technique'),
                const SizedBox(height: AppDimensions.md),
              ],
              _buildTextField(_materialCtrl, 'Material'),
              const SizedBox(height: AppDimensions.md),
              _buildTextField(_colorCtrl, 'Colors'),
              const SizedBox(height: AppDimensions.md),
              Row(
                children: [
                  Expanded(child: _buildTextField(_sizeCtrl, 'Size / Dimensions')),
                  const SizedBox(width: AppDimensions.md),
                  Expanded(child: _buildTextField(_weightCtrl, 'Weight')),
                ],
              ),
              for (final entry in _specCtrls.entries) ...[
                const SizedBox(height: AppDimensions.md),
                _buildTextField(
                  entry.value,
                  entry.key
                      .replaceAll('_', ' ')
                      .split(' ')
                      .where((w) => w.isNotEmpty)
                      .map((w) => w[0].toUpperCase() + w.substring(1))
                      .join(' '),
                ),
              ],
              const SizedBox(height: AppDimensions.xl),

              _buildSectionHeader('Quantity & Orders', Icons.warehouse_outlined),
              const SizedBox(height: AppDimensions.sm),
              _buildTextField(_stockCtrl, 'Ready Stock Qty', keyboardType: TextInputType.number),
              const SizedBox(height: AppDimensions.md),
              if (_productType == 'Ready-made') ...[
                _buildTextField(_minOrderQtyCtrl, 'Min Order Qty', keyboardType: TextInputType.number),
                const SizedBox(height: AppDimensions.md),
                _buildTextField(_restockingTimeCtrl, 'Restocking Time'),
                const SizedBox(height: AppDimensions.sm),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  activeTrackColor: AppColors.terracotta,
                  title: const Text('Reorder Available', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                  value: _reorderAvailable,
                  onChanged: (v) => setState(() {
                    _reorderAvailable = v;
                    _hasUnsavedChanges = true;
                  }),
                ),
              ] else ...[
                _buildTextField(_productionCapacityCtrl, 'Production Capacity'),
                const SizedBox(height: AppDimensions.md),
                _buildTextField(_makingTimeCtrl, 'Making Time'),
                const SizedBox(height: AppDimensions.md),
                _buildTextField(_makingProcessCtrl, 'Making Process', maxLines: 3, minLines: 2),
              ],
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                activeTrackColor: AppColors.terracotta,
                title: const Text('Custom Orders Available', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                value: _customizationAvailable,
                onChanged: (v) => setState(() {
                  _customizationAvailable = v;
                  _hasUnsavedChanges = true;
                }),
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                activeTrackColor: AppColors.terracotta,
                title: const Text('Bulk Orders Available', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                value: _bulkOrderAvailable,
                onChanged: (v) => setState(() {
                  _bulkOrderAvailable = v;
                  _hasUnsavedChanges = true;
                }),
              ),
              const SizedBox(height: AppDimensions.xl),

              _buildSectionHeader(
                _productType == 'Ready-made' ? 'Product & Brand Description' : 'Story, Heritage & Artisan',
                Icons.auto_stories_outlined,
              ),
              const SizedBox(height: AppDimensions.sm),
              _buildTextField(_descCtrl, 'Description', maxLines: 8, minLines: 3),
              const SizedBox(height: AppDimensions.md),
              if (_productType != 'Ready-made') ...[
                _buildTextField(_craftStoryCtrl, 'Craft Origin & Heritage', maxLines: 6, minLines: 2),
                const SizedBox(height: AppDimensions.md),
                _buildTextField(_culturalSigCtrl, 'Cultural Significance', maxLines: 4, minLines: 2),
                const SizedBox(height: AppDimensions.md),
              ],
              _buildTextField(_locationCtrl, 'Location'),
              const SizedBox(height: AppDimensions.md),
              _buildTextField(_artisanNameCtrl, 'Artisan Name'),
              const SizedBox(height: AppDimensions.md),
              if (_productType != 'Ready-made') ...[
                _buildTextField(_artisanCraftCtrl, 'Artisan Craft'),
                const SizedBox(height: AppDimensions.md),
              ],
              _buildTextField(_artisanLocationCtrl, 'Artisan Location'),
              const SizedBox(height: AppDimensions.md),
              _buildTextField(_artisanIntroCtrl, 'Artisan Intro', maxLines: 4, minLines: 2),
              const SizedBox(height: AppDimensions.xl),

              _buildSectionHeader('Price, Shipping & Status', Icons.currency_rupee_rounded),
              const SizedBox(height: AppDimensions.sm),
              Row(
                children: [
                  Expanded(child: _buildTextField(_priceCtrl, 'Final Price (₹)', required: true, keyboardType: TextInputType.number)),
                  const SizedBox(width: AppDimensions.md),
                  Expanded(child: _buildTextField(_discountPriceCtrl, 'Discount Price (₹)', keyboardType: TextInputType.number)),
                ],
              ),
              const SizedBox(height: AppDimensions.md),
              _buildTextField(_shippingCtrl, 'Shipping Info'),
              const SizedBox(height: AppDimensions.md),
              _buildTextField(_tagsCtrl, 'Tags (comma separated)'),
              const SizedBox(height: AppDimensions.sm),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                activeTrackColor: AppColors.oliveGreen,
                title: const Text('Published (Live on Store)', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                subtitle: Text(_isPublished ? 'Visible to buyers' : 'Saved as Draft', style: AppTextStyles.caption),
                value: _isPublished,
                onChanged: (v) => setState(() {
                  _isPublished = v;
                  _hasUnsavedChanges = true;
                }),
              ),
              const SizedBox(height: AppDimensions.xxl),
            ],
          ),
        ),
        bottomNavigationBar: _buildSaveBar(),
      ),
    ),
    );
  }

  Widget _buildSectionHeader(String title, IconData icon) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: AppColors.terracotta.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 16, color: AppColors.terracotta),
        ),
        const SizedBox(width: 8),
        Text(
          title,
          style: AppTextStyles.titleSmall.copyWith(
            fontWeight: FontWeight.bold,
            color: AppColors.brown,
          ),
        ),
      ],
    );
  }

  Widget _buildProductTypeSelector() {
    return Row(
      children: ['Handmade', 'Ready-made'].map((type) {
        final selected = _productType == type;
        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: type == 'Handmade' ? 8 : 0),
            child: ChoiceChip(
              label: SizedBox(
                width: double.infinity,
                child: Text(type, textAlign: TextAlign.center),
              ),
              selected: selected,
              selectedColor: AppColors.terracotta.withValues(alpha: 0.15),
              labelStyle: TextStyle(
                color: selected ? AppColors.terracotta : AppColors.charcoal,
                fontWeight: selected ? FontWeight.bold : FontWeight.w500,
              ),
              side: BorderSide(color: selected ? AppColors.terracotta : AppColors.borderLight),
              onSelected: (_) => setState(() {
                _productType = type;
                _hasUnsavedChanges = true;
              }),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildImageEditor(MarketplaceProduct product) {
    final hasNewImage = _pendingImagePath != null;
    final hasExistingImage = product.imageUrls.isNotEmpty && !product.imageUrls.first.startsWith('assets/');

    return GestureDetector(
      onTap: _changeImage,
      child: Container(
        width: double.infinity,
        height: 200,
        decoration: BoxDecoration(
          color: AppColors.warmBeige.withValues(alpha: 0.3),
          borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
          border: Border.all(color: AppColors.borderLight),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (hasNewImage)
              ClipRRect(
                borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
                child: Image.file(File(_pendingImagePath!), width: double.infinity, height: 200, fit: BoxFit.cover),
              )
            else if (hasExistingImage)
              ClipRRect(
                borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
                child: AdaptiveProductImage(imageUrl: product.imageUrls.first, fit: BoxFit.cover),
              )
            else
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.add_a_photo_rounded, size: 40, color: AppColors.textSecondary.withValues(alpha: 0.5)),
                  const SizedBox(height: 8),
                  Text('Add Product Image', style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary)),
                ],
              ),
            Positioned(
              bottom: 8,
              right: 8,
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.5),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.camera_alt_rounded, size: 16, color: Colors.white),
              ),
            ),
          ],
        ),
      ),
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
                : const Text('Save Changes', style: TextStyle(fontWeight: FontWeight.w600)),
          ),
        ),
      ),
    );
  }
}
