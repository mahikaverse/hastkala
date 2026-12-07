import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../app/router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/widgets/product_image_gallery.dart';
import '../widgets/b2b_product_image.dart';
import '../../../core/localization/language_provider.dart';
import '../../../core/models/models.dart';
import '../../../core/services/data_service.dart';
import '../../../core/models/marketplace_product.dart';
import '../services/b2b_service.dart';
import 'b2b_requirement_form_screen.dart';
import 'b2b_artisan_profile_screen.dart';
import 'compare_screen.dart';

class B2BProductDetailScreen extends StatefulWidget {
  final MarketplaceProduct product;

  const B2BProductDetailScreen({super.key, required this.product});

  @override
  State<B2BProductDetailScreen> createState() => _B2BProductDetailScreenState();
}

class _B2BProductDetailScreenState extends State<B2BProductDetailScreen> {
  final B2BService _service = B2BService();
  bool _isSaved = false;

  @override
  void initState() {
    super.initState();
    _checkSaved();
  }

  Future<void> _checkSaved() async {
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId != null && widget.product.artisanId.isNotEmpty) {
      final saved = await _service.isArtisanSaved(userId, widget.product.artisanId);
      setState(() => _isSaved = saved);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = LanguageProvider.of(context);
    final product = widget.product;
    return Scaffold(
      backgroundColor: const Color(0xFFFDF8F0),
      appBar: AppBar(
        backgroundColor: const Color(0xFFFDF8F0),
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios, color: AppColors.brown),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          product.name,
          style: TextStyle(
            color: AppColors.brown,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
        actions: [
          IconButton(
            icon: Icon(
              _isSaved ? Icons.favorite : Icons.favorite_border,
              color: _isSaved ? AppColors.terracotta : AppColors.brown.withValues(alpha: 0.5),
            ),
            onPressed: _toggleSave,
          ),
          IconButton(
            icon: Icon(Icons.share, color: AppColors.brown.withValues(alpha: 0.6)),
            onPressed: () {},
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Image gallery + product name & price above thumbnails
            ProductImageGallery(
              productId: product.id,
              imageUrls: B2BProductImage.resolveProductImages(product),
              infoBelowPreview: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      product.name,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: AppColors.brown,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            '₹${product.price.toStringAsFixed(0)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.bold,
                              color: AppColors.terracotta,
                            ),
                          ),
                        ),
                        Text(
                          ' ${lang.t('b2bPerPiece')}',
                          style: TextStyle(
                            fontSize: 14,
                            color: AppColors.brown.withValues(alpha: 0.5),
                          ),
                        ),
                        const Spacer(),
                        if (product.stockQuantity > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.oliveGreen.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '${lang.t('b2bMoq')}${product.stockQuantity}',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: AppColors.oliveGreen,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        if ((product.craftType ?? '').isNotEmpty)
                          _buildTag(product.craftType ?? '', AppColors.oliveGreen),
                        if ((product.material ?? '').isNotEmpty)
                          _buildTag(product.material ?? '', AppColors.mustardGold),
                        if (product.category.isNotEmpty)
                          _buildTag(product.category, AppColors.terracotta),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            // Product description & remaining info
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Description
                  Text(
                    lang.t('b2bDescription'),
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppColors.brown,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    product.description,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.5,
                      color: AppColors.brown.withValues(alpha: 0.7),
                    ),
                  ),

                  // Delivery info
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.cream.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.local_shipping_outlined, color: AppColors.oliveGreen, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            product.bulkOrderAvailable
                                ? 'Bulk Eligible • MOQ ${product.minBulkQuantity} • Stock ${product.stockQuantity}${product.expectedFulfilmentTime.isNotEmpty ? ' • ${product.expectedFulfilmentTime}' : ''}'
                                : 'Not Available for Bulk Orders',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: product.bulkOrderAvailable ? FontWeight.normal : FontWeight.w700,
                              color: product.bulkOrderAvailable ? AppColors.brown.withValues(alpha: 0.8) : AppColors.error,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 100),
                ],
              ),
            ),
          ],
        ),
      ),

      // Bottom action bar
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        child: SafeArea(
          child: Row(
            children: [
              // Compare
              GestureDetector(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => CompareScreen(
                        initialProduct: product,
                      ),
                    ),
                  );
                },
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.mustardGold.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.compare_arrows,
                    color: AppColors.mustardGold,
                    size: 22,
                  ),
                ),
              ),
              const SizedBox(width: 8),

              // Add 1 pc to Retail Cart
              GestureDetector(
                onTap: () {
                  DataService().addToCart(
                    CartItem(
                      productId: product.id,
                      storeId: product.storeId.isNotEmpty ? product.storeId : 'st_1',
                      artisanId: product.artisanId.isNotEmpty ? product.artisanId : 'ap_1',
                      artisanName: 'Hastkala Artisan',
                      storeName: 'Hastkala Store',
                      productName: product.name,
                      productImage: product.imageUrls.isNotEmpty ? product.imageUrls.first : '',
                      price: product.effectivePrice,
                      quantity: 1,
                    ),
                  );
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Row(
                        children: [
                          Text(lang.t('buyerAddedToCart')),
                          const Spacer(),
                          GestureDetector(
                            onTap: () {
                              ScaffoldMessenger.of(context).hideCurrentSnackBar();
                              Navigator.pushNamed(context, AppRoutes.cart);
                            },
                            child: Text(lang.t('buyerViewCart'), style: TextStyle(color: AppColors.mustardGold, fontWeight: FontWeight.bold)),
                          ),
                        ],
                      ),
                      behavior: SnackBarBehavior.floating,
                      backgroundColor: AppColors.charcoal,
                    ),
                  );
                },
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.oliveGreen.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.add_shopping_cart_rounded,
                    color: AppColors.oliveGreen,
                    size: 22,
                  ),
                ),
              ),
              const SizedBox(width: 10),

              // Request bulk quote / Post Bulk Requirement
              Expanded(
                flex: 3,
                child: ElevatedButton(
                  onPressed: !product.bulkOrderAvailable
                      ? () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Not Available for Bulk Orders'),
                              backgroundColor: AppColors.error,
                            ),
                          );
                        }
                      : () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => B2BRequirementFormScreen(product: product),
                            ),
                          );
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: product.bulkOrderAvailable ? AppColors.terracotta : Colors.grey.shade400,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    product.bulkOrderAvailable ? 'Post Bulk Req' : 'No Bulk',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),

              // Contact
              Expanded(
                flex: 2,
                child: ElevatedButton(
                  onPressed: () {
                    if (product.artisanId.isNotEmpty) {
                      _loadArtisanAndNavigate(product.artisanId);
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.oliveGreen,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    lang.t('b2bContact'),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTag(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w500,
          color: color,
        ),
      ),
    );
  }

  Future<void> _toggleSave() async {
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) return;
    if (_isSaved) {
      await _service.unsaveArtisan(userId, widget.product.artisanId);
    } else {
      await _service.saveArtisan(userId, widget.product.artisanId);
    }
    setState(() => _isSaved = !_isSaved);
  }

  Future<void> _loadArtisanAndNavigate(String artisanId) async {
    final artisan = await _service.getArtisan(artisanId);
    if (artisan != null && mounted) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => B2BArtisanProfileScreen(artisan: artisan),
        ),
      );
    }
  }
}
