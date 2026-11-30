import 'package:flutter/material.dart';
import '../../../../app/router.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/localization/language_provider.dart';
import '../../../../core/models/models.dart';
import '../../../../core/services/data_service.dart';
import '../../../../core/utils/app_notification.dart';
import '../../../../core/widgets/adaptive_product_image.dart';
import '../../../../core/widgets/catalogue_export_modal.dart';
import '../../../../core/widgets/product_detail_sheet.dart';

class MyProductsScreen extends StatefulWidget {
  const MyProductsScreen({super.key});

  @override
  State<MyProductsScreen> createState() => _MyProductsScreenState();
}

class _MyProductsScreenState extends State<MyProductsScreen> {
  final DataService _data = DataService();
  String _selectedFilter = 'All';

  ArtisanStore? get _store =>
      _data.stores.isNotEmpty ? _data.stores.first : null;

  List<MarketplaceProduct> get _myProducts {
    if (_store == null) return [];
    final all = _data.getProductsByStore(_store!.id);
    if (_selectedFilter == 'All') return all;
    if (_selectedFilter == 'Published') return all.where((p) => p.isPublished).toList();
    if (_selectedFilter == 'Draft') return all.where((p) => !p.isPublished).toList();
    return all;
  }

  @override
  Widget build(BuildContext context) {
    final products = _myProducts;
    final lang = LanguageProvider.of(context);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.brown,
        foregroundColor: AppColors.cream,
        title: Text(lang.t('myCatalogues'), style: AppTextStyles.titleMedium.copyWith(color: AppColors.cream)),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.file_download_outlined, size: 22),
            tooltip: lang.t('exportCatalogue'),
            onPressed: () {
              CatalogueExportModal.show(
                context,
                products: _myProducts,
                storeName: _store?.name ?? 'RACK_Seller',
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.add_rounded, size: 24),
            tooltip: lang.t('addProduct'),
            onPressed: () => Navigator.pushNamed(context, AppRoutes.artisanAddProduct),
          ),
        ],
      ),
      body: Column(
        children: [
          _buildFilterChips(lang),
          Expanded(
            child: products.isEmpty
                ? _buildEmptyState(lang)
                : _buildProductList(products, lang),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChips(LanguageProvider lang) {
    final filters = [
      {'key': 'All', 'label': lang.t('all')},
      {'key': 'Published', 'label': lang.t('published')},
      {'key': 'Draft', 'label': lang.t('draft')},
    ];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppDimensions.lg, vertical: AppDimensions.md),
      color: AppColors.surface,
      child: Row(
        children: filters.map((f) {
          final isSelected = _selectedFilter == f['key'];
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(f['label']!, style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: isSelected ? Colors.white : AppColors.charcoal,
              )),
              selected: isSelected,
              selectedColor: AppColors.terracotta,
              backgroundColor: AppColors.warmBeige.withValues(alpha: 0.5),
              side: BorderSide.none,
              onSelected: (_) => setState(() => _selectedFilter = f['key']!),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildEmptyState(LanguageProvider lang) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppDimensions.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.inventory_2_outlined, size: 64, color: AppColors.textSecondary.withValues(alpha: 0.5)),
            const SizedBox(height: AppDimensions.lg),
            Text(lang.t('noProductsYet'), style: AppTextStyles.titleMedium.copyWith(color: AppColors.charcoal)),
            const SizedBox(height: AppDimensions.sm),
            Text(
              lang.t('addFirstProductDesc'),
              style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppDimensions.xl),
            ElevatedButton.icon(
              onPressed: () => Navigator.pushNamed(context, '/voice-add-product'),
              icon: const Icon(Icons.add_rounded, size: 20),
              label: Text(lang.t('addProduct')),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.terracotta,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppDimensions.radiusFull)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProductList(List<MarketplaceProduct> products, LanguageProvider lang) {
    return ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: AppDimensions.lg, vertical: AppDimensions.md),
      itemCount: products.length,
      separatorBuilder: (_, __) => const SizedBox(height: 6),
      itemBuilder: (context, index) => _buildAmazonStyleProductCard(products[index], lang),
    );
  }

  Widget _buildAmazonStyleProductCard(MarketplaceProduct product, LanguageProvider lang) {
    final hasStock = product.stockQuantity > 0;
    final primaryImg = product.imageUrls.isNotEmpty ? product.imageUrls.first : '';

    return InkWell(
      onTap: () => _openViewDetails(product),
      borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
          border: Border.all(color: AppColors.borderLight),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        padding: const EdgeInsets.all(6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Left: Amazon-style Product Image Thumbnail
            Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppDimensions.radiusSM),
                  child: Container(
                    width: 72,
                    height: 72,
                    color: AppColors.warmBeige.withValues(alpha: 0.3),
                    child: AdaptiveProductImage(
                      imageUrl: primaryImg,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                if (!product.isPublished)
                  Positioned(
                    top: 4,
                    left: 4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.orange.shade800,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        lang.t('draft'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 9.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                if (product.imageUrls.length > 1)
                  Positioned(
                    bottom: 4,
                    right: 4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.photo_library, size: 10, color: Colors.white),
                          const SizedBox(width: 3),
                          Text(
                            '${product.imageUrls.length}',
                            style: const TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),

            const SizedBox(width: 6),

            // Right: Product Details & Actions
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Row 1: Title and Three-Dot Menu
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          product.name,
                          style: AppTextStyles.titleSmall.copyWith(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                            height: 1.15,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      _buildThreeDotMenu(product, lang),
                    ],
                  ),

                  const SizedBox(height: 2),

                  // Row 2: Category and Craft/Type
                  Text(
                    '${product.category}${product.craftType != null && product.craftType!.isNotEmpty ? ' • ${product.craftType}' : ''}',
                    style: AppTextStyles.bodySmall.copyWith(
                      color: AppColors.textSecondary,
                      fontSize: 10.5,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),

                  const SizedBox(height: 3),

                  // Row 3: Price
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        '₹${product.effectivePrice.toInt()}',
                        style: AppTextStyles.titleMedium.copyWith(
                          color: AppColors.brown,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      if (product.hasDiscount) ...[
                        const SizedBox(width: 6),
                        Text(
                          '₹${product.price.toInt()}',
                          style: AppTextStyles.bodySmall.copyWith(
                            decoration: TextDecoration.lineThrough,
                            color: AppColors.textSecondary,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ],
                  ),

                  const SizedBox(height: 3),

                  // Row 4: Stock Status & Publication Status
                  Row(
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: hasStock ? AppColors.oliveGreen : AppColors.error,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        hasStock ? 'In Stock (${product.stockQuantity})' : 'Out of Stock',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: hasStock ? AppColors.oliveGreen : AppColors.error,
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: product.isPublished
                              ? AppColors.oliveGreen.withValues(alpha: 0.1)
                              : Colors.orange.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: product.isPublished
                                ? AppColors.oliveGreen.withValues(alpha: 0.3)
                                : Colors.orange.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Text(
                          product.isPublished ? lang.t('published') : lang.t('draft'),
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: product.isPublished ? AppColors.oliveGreen : Colors.orange.shade800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildThreeDotMenu(MarketplaceProduct product, LanguageProvider lang) {
    return PopupMenuButton<String>(
      padding: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      onSelected: (action) async {
        if (action == 'view_details') {
          _openViewDetails(product);
        } else if (action == 'edit' || action == 'update') {
          _openEditProduct(product);
        } else if (action == 'delete') {
          _confirmDeleteProduct(product, lang);
        }
      },
      itemBuilder: (_) => [
        PopupMenuItem(
          value: 'view_details',
          child: Row(
            children: [
              const Icon(Icons.visibility_outlined, size: 18, color: AppColors.charcoal),
              const SizedBox(width: 10),
              Text(lang.t('viewDetails'), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'edit',
          child: Row(
            children: [
              const Icon(Icons.edit_outlined, size: 18, color: AppColors.charcoal),
              const SizedBox(width: 10),
              Text(lang.t('editProduct'), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'update',
          child: Row(
            children: [
              const Icon(Icons.sync_rounded, size: 18, color: AppColors.terracotta),
              const SizedBox(width: 10),
              const Text('Update Product', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: AppColors.terracotta)),
            ],
          ),
        ),
        const PopupMenuDivider(height: 1),
        PopupMenuItem(
          value: 'delete',
          child: Row(
            children: [
              const Icon(Icons.delete_outline_rounded, size: 18, color: AppColors.error),
              const SizedBox(width: 10),
              Text(lang.t('deleteProduct'), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.error)),
            ],
          ),
        ),
      ],
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: AppColors.warmBeige.withValues(alpha: 0.5),
          shape: BoxShape.circle,
        ),
        child: const Icon(Icons.more_vert_rounded, size: 18, color: AppColors.charcoal),
      ),
    );
  }

  void _openViewDetails(MarketplaceProduct product) {
    ProductDetailSheet.show(
      context,
      product: product,
      onEdit: () => _openEditProduct(product),
      onDelete: () => _confirmDeleteProduct(product, LanguageProvider.of(context)),
    );
  }

  Future<void> _openEditProduct(MarketplaceProduct product) async {
    final result = await Navigator.pushNamed(
      context,
      '/edit-product',
      arguments: {'productId': product.id},
    );
    if (result == true) {
      setState(() {});
    }
  }

  Future<void> _confirmDeleteProduct(MarketplaceProduct product, LanguageProvider lang) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(lang.t('deleteProduct'), style: AppTextStyles.titleMedium.copyWith(fontWeight: FontWeight.bold)),
        content: Text(lang.t('deleteProductConfirmation'), style: AppTextStyles.bodyMedium),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(lang.t('cancel'), style: const TextStyle(color: AppColors.textSecondary)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: Text(lang.t('delete')),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      _data.deleteProduct(product.id);
      setState(() {});
      AppNotification.showSuccess(
        context,
        'Product "${product.name}" deleted successfully',
      );
    }
  }
}
