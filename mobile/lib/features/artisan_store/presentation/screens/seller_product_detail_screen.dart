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
import '../../../../core/widgets/full_screen_image_viewer.dart';
import '../../../../core/widgets/product_image_gallery.dart';
import '../../../b2b/widgets/b2b_product_image.dart';

class SellerProductDetailScreen extends StatefulWidget {
  final String productId;
  const SellerProductDetailScreen({super.key, required this.productId});

  @override
  State<SellerProductDetailScreen> createState() => _SellerProductDetailScreenState();
}

class _SellerProductDetailScreenState extends State<SellerProductDetailScreen> {
  final DataService _data = DataService();
  final ImagePicker _picker = ImagePicker();
  final PageController _imagePageController = PageController();
  int _currentImageIndex = 0;

  MarketplaceProduct? get _product => _data.getProduct(widget.productId);

  @override
  void dispose() {
    _imagePageController.dispose();
    super.dispose();
  }

  void _refresh() => setState(() {});

  Future<void> _changeImage() async {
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
                width: 36,
                height: 4,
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
      if (picked == null || !mounted) return;

      final confirmed = await Navigator.pushNamed(
        context,
        '/edit-product',
        arguments: {'productId': widget.productId, 'newImagePath': picked.path},
      );
      if (confirmed == true) _refresh();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not pick image: $e'), backgroundColor: AppColors.error),
        );
      }
    }
  }

  Future<void> _navigateToEdit() async {
    final result = await Navigator.pushNamed(
      context,
      '/edit-product',
      arguments: {'productId': widget.productId},
    );
    if (result == true) _refresh();
  }

  Future<void> _deleteProduct() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppDimensions.radiusMD)),
        title: const Text('Delete Product'),
        content: const Text('This action cannot be undone. Are you sure?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete', style: TextStyle(color: AppColors.error, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      _data.deleteProduct(widget.productId);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Product deleted'), backgroundColor: AppColors.error),
      );
      Navigator.pop(context);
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
          title: Text('Product Details', style: AppTextStyles.titleMedium.copyWith(color: AppColors.cream)),
        ),
        body: const Center(child: Text('Product not found.')),
      );
    }

    return ScreenGuidanceScope(
      contextData: ScreenContextData(
        route: AppRoutes.sellerProductDetail,
        screenId: 'seller_product_detail',
        title: product.name,
        purpose: 'Review product details, change photo, edit fields, or share marketing messages.',
      ),
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.brown,
          foregroundColor: AppColors.cream,
          title: Text('Product Details', style: AppTextStyles.titleMedium.copyWith(color: AppColors.cream)),
          centerTitle: true,
          actions: [
            IconButton(
              icon: const Icon(Icons.edit_rounded, size: 20),
              onPressed: _navigateToEdit,
              tooltip: 'Edit Product',
            ),
          ],
        ),
        body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ProductImageGallery(
              productId: product.id,
              imageUrls: B2BProductImage.resolveProductImages(product),
              margin: const EdgeInsets.fromLTRB(AppDimensions.lg, AppDimensions.md, AppDimensions.lg, 0),
              infoBelowPreview: Padding(
                padding: const EdgeInsets.fromLTRB(AppDimensions.lg, AppDimensions.md, AppDimensions.lg, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildStatusBadge(product),
                    const SizedBox(height: AppDimensions.sm),
                    Text(product.name, style: AppTextStyles.headlineSmall.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    Text('₹${product.effectivePrice.toInt()}', style: AppTextStyles.headlineSmall.copyWith(
                      color: AppColors.brown, fontWeight: FontWeight.bold,
                    )),
                    if (product.hasDiscount) ...[
                      const SizedBox(height: 2),
                      Text('Was ₹${product.price.toInt()} (${product.discountPercent.toStringAsFixed(0)}% off)',
                        style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary)),
                    ],
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppDimensions.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
<<<<<<< HEAD
                  _buildStatusBadge(product),
                  const SizedBox(height: AppDimensions.sm),
                  Text(product.name, style: AppTextStyles.headlineSmall.copyWith(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text('₹${product.effectivePrice.toInt()}', style: AppTextStyles.headlineSmall.copyWith(
                    color: AppColors.brown, fontWeight: FontWeight.bold,
                  )),
                  if (product.hasDiscount) ...[
                    const SizedBox(height: 2),
                    Text('Was ₹${product.price.toInt()} (${product.discountPercent.toStringAsFixed(0)}% off)',
                      style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary)),
                  ],
                  const SizedBox(height: AppDimensions.md),
                  if (product.imageUrls.length > 1) ...[
                    SizedBox(
                      height: 60,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: product.imageUrls.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (_, idx) {
                          final isSelected = idx == _currentImageIndex;
                          return GestureDetector(
                            onTap: () {
                              setState(() => _currentImageIndex = idx);
                              if (_imagePageController.hasClients) {
                                _imagePageController.animateToPage(
                                  idx,
                                  duration: const Duration(milliseconds: 250),
                                  curve: Curves.easeOut,
                                );
                              }
                            },
                            child: Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(11),
                                border: Border.all(
                                  color: isSelected ? AppColors.terracotta : Colors.transparent,
                                  width: 2,
                                ),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(9),
                                child: SizedBox(
                                  width: 58,
                                  height: 58,
                                  child: AdaptiveProductImage(imageUrl: product.imageUrls[idx], fit: BoxFit.cover),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: AppDimensions.md),
                  ],
=======
>>>>>>> 51a8345 (feat: upgrade product gallery, live image/dimension/free-gift editors, B2B matching & language sync)
                  _buildAllDetailSections(product),
                  if (product.tags.isNotEmpty) ...[
                    const SizedBox(height: AppDimensions.lg),
                    _buildSectionTitle('Tags'),
                    const SizedBox(height: AppDimensions.sm),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: product.tags.map((t) => Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: AppColors.terracotta.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(t, style: AppTextStyles.bodySmall.copyWith(color: AppColors.terracotta, fontWeight: FontWeight.w600)),
                      )).toList(),
                    ),
                  ],
                  const SizedBox(height: AppDimensions.xxl),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _buildBottomActions(),
      ),
    );
  }

  Widget _buildImageSection(MarketplaceProduct product) {
    final images = product.imageUrls.where((u) => u.isNotEmpty && !u.startsWith('assets/')).toList();
    final hasImage = images.isNotEmpty;
    final safeIdx = hasImage ? _currentImageIndex.clamp(0, images.length - 1) : 0;

    return Stack(
      children: [
        Container(
          width: double.infinity,
          height: 280,
          color: AppColors.warmBeige.withValues(alpha: 0.3),
          child: hasImage
              ? PageView.builder(
                  controller: _imagePageController,
                  itemCount: images.length,
                  onPageChanged: (idx) => setState(() => _currentImageIndex = idx),
                  itemBuilder: (_, idx) => GestureDetector(
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => FullScreenImageViewer(
                            imageUrl: images[idx],
                            onImageCropped: (croppedPath) async {
                              final updated = await Navigator.pushNamed(
                                context,
                                '/edit-product',
                                arguments: {
                                  'productId': widget.productId,
                                  'newImagePath': croppedPath,
                                },
                              );
                              if (updated == true && mounted) setState(() {});
                            },
                          ),
                        ),
                      );
                    },
                    child: AdaptiveProductImage(imageUrl: images[idx], fit: BoxFit.cover),
                  ),
                )
              : const Center(child: Icon(Icons.image_outlined, size: 64, color: AppColors.textSecondary)),
        ),
        if (hasImage && images.length > 1)
          Positioned(
            bottom: 12,
            left: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                '${safeIdx + 1} / ${images.length}',
                style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        if (hasImage)
          Positioned(
            bottom: 12,
            right: 12,
            child: GestureDetector(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => FullScreenImageViewer(
                      imageUrl: images[safeIdx],
                      onImageCropped: (croppedPath) async {
                        final updated = await Navigator.pushNamed(
                          context,
                          '/edit-product',
                          arguments: {
                            'productId': widget.productId,
                            'newImagePath': croppedPath,
                          },
                        );
                        if (updated == true && mounted) setState(() {});
                      },
                    ),
                  ),
                );
              },
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.5),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.zoom_out_map_rounded, size: 18, color: Colors.white),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildStatusBadge(MarketplaceProduct product) {
    final isPublished = product.isPublished;
    final inStock = product.stockQuantity > 0;
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: (isPublished ? AppColors.oliveGreen : Colors.orange).withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            isPublished ? 'Published' : 'Draft',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: isPublished ? AppColors.oliveGreen : Colors.orange.shade700),
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: (inStock ? AppColors.oliveGreen : AppColors.error).withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            inStock ? 'In Stock (${product.stockQuantity})' : 'Out of Stock',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: inStock ? AppColors.oliveGreen : AppColors.error),
          ),
        ),
      ],
    );
  }

  String _valOrDash(dynamic val) {
    final s = val?.toString().trim() ?? '';
    return s.isEmpty ? '—' : s;
  }

  String _boolOrDash(dynamic val) {
    if (val is! bool) return '—';
    return val ? 'Yes' : 'No';
  }

  String _formatSpecLabel(String key) {
    return key
        .replaceAll('_', ' ')
        .split(' ')
        .where((w) => w.isNotEmpty)
        .map((w) => w[0].toUpperCase() + w.substring(1))
        .join(' ');
  }

  Widget _buildAllDetailSections(MarketplaceProduct product) {
    final Map<String, dynamic> meta = product.metadata ?? const <String, dynamic>{};
    final productType = (meta['productType'] ?? (product.subcategory.isNotEmpty ? product.subcategory : 'Handmade')).toString();
    final isReadyMade = productType.toLowerCase().contains('ready') || productType.toLowerCase().contains('resell');
    final categorySpecs = meta['categorySpecs'] is Map
        ? Map<String, dynamic>.from(meta['categorySpecs'] as Map)
        : const <String, dynamic>{};

    return Column(
      children: [
        _buildDetailCard(
          title: 'Product Details',
          icon: Icons.inventory_2_outlined,
          rows: [
            MapEntry('Product Name', _valOrDash(product.name)),
            MapEntry('Product Type', _valOrDash(productType)),
            MapEntry('Category', _valOrDash(product.category)),
            if (isReadyMade) ...[
              MapEntry('Brand Name', _valOrDash(meta['brand'])),
              MapEntry('Supplier Details', _valOrDash(meta['supplierDetails'])),
            ] else
              MapEntry('Craft Technique', _valOrDash(product.craftType)),
            MapEntry('Material', _valOrDash(product.material)),
            MapEntry('Colors', _valOrDash(meta['color'])),
            MapEntry('Size / Dimensions', _valOrDash(product.dimensions)),
            MapEntry('Weight', _valOrDash(product.weight)),
            ...categorySpecs.entries.map(
              (e) => MapEntry(_formatSpecLabel(e.key), _valOrDash(e.value)),
            ),
          ],
        ),
        const SizedBox(height: AppDimensions.md),
        _buildDetailCard(
          title: 'Quantity & Orders',
          icon: Icons.warehouse_outlined,
          rows: [
            MapEntry('Ready Stock Qty', '${product.stockQuantity}'),
            if (isReadyMade) ...[
              MapEntry('Min Order Qty', _valOrDash(meta['minOrderQuantity'])),
              MapEntry('Restocking Time', _valOrDash(meta['restockingTime'])),
              MapEntry('Reorder Available', _boolOrDash(meta['reorderAvailable'])),
            ] else ...[
              MapEntry('Production Capacity', _valOrDash(meta['productionCapacity'])),
              MapEntry('Making Time', _valOrDash(meta['makingTime'])),
              MapEntry('Making Process', _valOrDash(meta['makingProcess'])),
            ],
            MapEntry('Custom Orders', _boolOrDash(meta['customizationAvailable'])),
            MapEntry('Bulk Orders', _boolOrDash(meta['bulkOrderAvailable'])),
          ],
        ),
        const SizedBox(height: AppDimensions.md),
        _buildDetailCard(
          title: isReadyMade ? 'Product & Brand Description' : 'Story, Heritage & Artisan',
          icon: Icons.auto_stories_outlined,
          rows: [
            MapEntry('Description', _valOrDash(product.description)),
            if (!isReadyMade) ...[
              MapEntry('Craft Origin & Heritage', _valOrDash(meta['craftStory'])),
              MapEntry('Cultural Significance', _valOrDash(meta['culturalSignificance'])),
            ],
            MapEntry('Location', _valOrDash(meta['location'])),
            MapEntry('Artisan Name', _valOrDash(meta['artisanName'])),
            if (!isReadyMade)
              MapEntry('Craft', _valOrDash(meta['artisanCraft'])),
            MapEntry('Artisan Location', _valOrDash(meta['artisanLocation'])),
            MapEntry('Artisan Intro', _valOrDash(meta['artisanIntro'])),
          ],
        ),
        const SizedBox(height: AppDimensions.md),
        _buildDetailCard(
          title: 'Price & Shipping',
          icon: Icons.currency_rupee_rounded,
          rows: [
            MapEntry('Final Price', '₹${product.effectivePrice.toInt()}'),
            if (product.shippingInfo != null && product.shippingInfo!.trim().isNotEmpty)
              MapEntry('Shipping', product.shippingInfo!.trim()),
          ],
        ),
      ],
    );
  }

  Widget _buildDetailCard({
    required String title,
    required IconData icon,
    required List<MapEntry<String, String>> rows,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppDimensions.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderLight),
        boxShadow: [
          BoxShadow(
            color: AppColors.brown.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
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
          ),
          const Divider(height: 16),
          for (int i = 0; i < rows.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 125,
                  child: Text(
                    rows[i].key,
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    rows[i].value,
                    style: AppTextStyles.bodySmall.copyWith(
                      color: rows[i].value == '—' ? AppColors.textSecondary : AppColors.charcoal,
                      fontWeight: rows[i].value == '—' ? FontWeight.normal : FontWeight.w500,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(title, style: AppTextStyles.titleSmall.copyWith(fontWeight: FontWeight.bold, color: AppColors.charcoal));
  }

  Widget _buildBottomActions() {
    return Container(
      padding: const EdgeInsets.fromLTRB(AppDimensions.lg, 8, AppDimensions.lg, AppDimensions.lg),
      decoration: BoxDecoration(
        color: AppColors.surface,
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10, offset: const Offset(0, -2))],
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.pushNamed(context, '/share-everywhere', arguments: widget.productId);
                },
                icon: const Text('📣', style: TextStyle(fontSize: 18)),
                label: const Text('Share Everywhere', style: TextStyle(fontWeight: FontWeight.w600)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.mustardGold,
                  foregroundColor: AppColors.charcoal,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppDimensions.radiusMD)),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _deleteProduct,
                    icon: const Icon(Icons.delete_outline_rounded, size: 18, color: AppColors.error),
                    label: const Text('Delete', style: TextStyle(color: AppColors.error)),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: AppColors.error),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppDimensions.radiusMD)),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    onPressed: _navigateToEdit,
                    icon: const Icon(Icons.edit_rounded, size: 18),
                    label: const Text('Edit Product'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.terracotta,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppDimensions.radiusMD)),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
