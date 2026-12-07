import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/guidance/guidance.dart';
import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/localization/language_provider.dart';
import '../../../core/models/models.dart';
import '../../../core/models/product_model.dart';
import '../../../core/services/data_service.dart';
import '../../../core/widgets/adaptive_product_image.dart';
import '../../../core/widgets/product_image_gallery.dart';
import '../../b2b/screens/b2b_artisan_profile_screen.dart';
import '../../b2b/services/b2b_service.dart';

class ProductDetailsScreen extends StatefulWidget {
  const ProductDetailsScreen({
    super.key,
    required this.product,
    this.marketplaceProduct,
    this.products,
    this.marketplaceProducts,
    this.initialIndex = 0,
  });

  final Product product;
  final MarketplaceProduct? marketplaceProduct;
  final List<Product>? products;
  final List<MarketplaceProduct>? marketplaceProducts;
  final int initialIndex;

  @override
  State<ProductDetailsScreen> createState() => _ProductDetailsScreenState();
}

class _ProductDetailsScreenState extends State<ProductDetailsScreen> {
  late final List<({Product product, MarketplaceProduct? mp})> _entries;
  late PageController _productPageController;
  late int _currentProductIndex;

  @override
  void initState() {
    super.initState();
    _entries = _buildEntries();
    _currentProductIndex = widget.initialIndex.clamp(0, _entries.isEmpty ? 0 : _entries.length - 1);
    _productPageController = PageController(initialPage: _currentProductIndex);
  }

  List<({Product product, MarketplaceProduct? mp})> _buildEntries() {
    if (widget.marketplaceProducts != null && widget.marketplaceProducts!.isNotEmpty) {
      return widget.marketplaceProducts!
          .map((mp) => (product: Product.fromMarketplaceProduct(mp), mp: mp))
          .toList();
    }
    if (widget.products != null && widget.products!.isNotEmpty) {
      return widget.products!
          .map((p) => (product: p, mp: p.id == widget.product.id ? widget.marketplaceProduct : null))
          .toList();
    }
    final published = DataService().publishedProducts;
    if (published.isNotEmpty) {
      final list = published
          .map((mp) => (product: Product.fromMarketplaceProduct(mp), mp: mp as MarketplaceProduct?))
          .toList();
      final idx = list.indexWhere((e) =>
          (widget.marketplaceProduct != null && e.mp?.id == widget.marketplaceProduct!.id) ||
          e.product.id == widget.product.id);
      if (idx != -1) {
        return list;
      }
      return [(product: widget.product, mp: widget.marketplaceProduct), ...list];
    }
    return [(product: widget.product, mp: widget.marketplaceProduct)];
  }

  @override
  void dispose() {
    _productPageController.dispose();
    super.dispose();
  }

  void _goToProduct(int index) {
    if (index < 0 || index >= _entries.length) return;
    _productPageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_entries.length <= 1) {
      final entry = _entries.first;
      return _SingleProductDetailsView(
        product: entry.product,
        marketplaceProduct: entry.mp,
      );
    }

    return PageView.builder(
      controller: _productPageController,
      itemCount: _entries.length,
      onPageChanged: (index) => setState(() => _currentProductIndex = index),
      itemBuilder: (context, index) {
        final entry = _entries[index];
        return _SingleProductDetailsView(
          key: ValueKey('product_detail_page_${entry.mp?.id ?? entry.product.id}_$index'),
          product: entry.product,
          marketplaceProduct: entry.mp,
          currentProductIndex: index,
          totalProducts: _entries.length,
          onPreviousProduct: index > 0 ? () => _goToProduct(index - 1) : null,
          onNextProduct: index < _entries.length - 1 ? () => _goToProduct(index + 1) : null,
        );
      },
    );
  }
}

class _SingleProductDetailsView extends StatefulWidget {
  const _SingleProductDetailsView({
    super.key,
    required this.product,
    this.marketplaceProduct,
    this.currentProductIndex = 0,
    this.totalProducts = 1,
    this.onPreviousProduct,
    this.onNextProduct,
  });

  final Product product;
  final MarketplaceProduct? marketplaceProduct;
  final int currentProductIndex;
  final int totalProducts;
  final VoidCallback? onPreviousProduct;
  final VoidCallback? onNextProduct;

  @override
  State<_SingleProductDetailsView> createState() => _SingleProductDetailsViewState();
}

class _SingleProductDetailsViewState extends State<_SingleProductDetailsView> {
  int _selectedImageIndex = 0;
  bool _isWished = false;
  bool _descriptionExpanded = false;
  int _quantity = 1;
  final PageController _pageController = PageController();

  late final List<String> _galleryImages;

  LanguageProvider get lang => LanguageProvider.of(context);

  @override
  void initState() {
    super.initState();
    final raw = <String>[];
    if (widget.marketplaceProduct != null) {
      raw.addAll(widget.marketplaceProduct!.imageUrls);
    } else {
      for (final mp in DataService().products) {
        if (mp.id.hashCode.abs() == widget.product.id) {
          raw.addAll(mp.imageUrls);
          break;
        }
      }
    }
    if (widget.product.imageUrl.trim().isNotEmpty) {
      raw.add(widget.product.imageUrl);
    }
    final normalized = ProductImageGallery.normalizeImages(raw);
    _galleryImages = normalized.isNotEmpty
        ? normalized
        : (widget.product.imageUrl.trim().isNotEmpty ? [widget.product.imageUrl.trim()] : []);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Product get _product => widget.product;

  int get _discountPercent {
    if (_product.oldPrice == null) return 0;
    return ((1 - _product.price / _product.oldPrice!) * 100).round();
  }

  @override
  Widget build(BuildContext context) {
    return ScreenGuidanceScope(
      contextData: ScreenContextData(
        route: AppRoutes.productDetails,
        screenId: 'product_details',
        title: _product.name,
        purpose: 'View product photos, craft story, price, add to cart, buy now, or request bulk order.',
        formState: {'price': _product.price, 'quantity': _quantity},
      ),
      child: Scaffold(
      backgroundColor: AppColors.background,
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark,
        child: Stack(
          children: [
            CustomScrollView(
              slivers: [
                SliverToBoxAdapter(child: _buildHeroImage()),
                SliverToBoxAdapter(child: _buildEcommerceBuyBox()),
                if (_galleryImages.length > 1)
                  SliverToBoxAdapter(child: _buildImageGallery()),
                SliverToBoxAdapter(child: _buildDeliveryInfo()),
                SliverToBoxAdapter(child: _buildProductHighlights()),
                SliverToBoxAdapter(child: _buildCraftDetails()),
                SliverToBoxAdapter(child: _buildCraftStory()),
                SliverToBoxAdapter(child: _buildArtisanStory()),
                SliverToBoxAdapter(child: _buildReviews()),
                SliverToBoxAdapter(child: _buildSimilarCrafts()),
                SliverToBoxAdapter(child: _buildTrustBadges()),
                const SliverToBoxAdapter(child: SizedBox(height: 100)),
              ],
            ),
            Positioned(top: 0, left: 0, right: 0, child: _buildTopOverlay()),
            Positioned(bottom: 0, left: 0, right: 0, child: _buildBottomBar()),
          ],
        ),
      ),
      ),
    );
  }

  // ─── 1. TOP IMAGE EXPERIENCE ───────────────────────────────────────────────

  Widget _buildHeroImage() {
    final prodKey = widget.marketplaceProduct?.id ?? _product.id.toString();
    return Container(
      height: MediaQuery.of(context).size.height * 0.42,
      color: Colors.white,
      child: Stack(
        children: [
          NotificationListener<OverscrollNotification>(
            onNotification: (notification) {
              if (_galleryImages.length > 1 && notification.metrics.axis == Axis.horizontal) {
                if (notification.overscroll > 14 && widget.onNextProduct != null) {
                  widget.onNextProduct!.call();
                  return true;
                } else if (notification.overscroll < -14 && widget.onPreviousProduct != null) {
                  widget.onPreviousProduct!.call();
                  return true;
                }
              }
              return false;
            },
            child: PageView.builder(
              key: ValueKey('hero_pageview_$prodKey'),
              controller: _pageController,
              physics: _galleryImages.length > 1
                  ? const ClampingScrollPhysics()
                  : const NeverScrollableScrollPhysics(),
              itemCount: _galleryImages.length,
              onPageChanged: (i) => setState(() => _selectedImageIndex = i),
              itemBuilder: (context, index) {
                return GestureDetector(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => FullScreenImageGallery(
                          productId: prodKey,
                          images: _galleryImages,
                          initialIndex: index,
                        ),
                      ),
                    );
                  },
                  child: ClipRRect(
                    borderRadius: const BorderRadius.vertical(bottom: Radius.circular(AppDimensions.radiusXL)),
                    child: AdaptiveProductImage(
                      key: ValueKey('hero_img_${prodKey}_${index}_${_galleryImages[index]}'),
                      productId: prodKey,
                      imageUrl: _galleryImages[index],
                      category: _product.category,
                      width: double.infinity,
                      height: double.infinity,
                      fit: BoxFit.contain,
                    ),
                  ),
                );
              },
            ),
          ),
          if (_discountPercent > 0)
            Positioned(
              bottom: 16,
              left: 16,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.oliveGreen,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '$_discountPercent% OFF',
                  style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          Positioned(
            bottom: 16,
            right: 16,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.zoom_out_map_rounded, size: 13, color: Colors.white),
                  if (_galleryImages.length > 1) ...[
                    const SizedBox(width: 6),
                    Text(
                      '${_selectedImageIndex + 1} / ${_galleryImages.length}',
                      style: AppTextStyles.labelSmall.copyWith(color: AppColors.cream),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopOverlay() {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppDimensions.lg, vertical: AppDimensions.sm),
        child: Row(
          children: [
            _circleButton(
              icon: Icons.arrow_back_ios_new_rounded,
              onTap: () => Navigator.pop(context),
              semanticLabel: 'Go back',
            ),
            const Spacer(),
            if (widget.totalProducts > 1) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.surface.withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 8)],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GestureDetector(
                      onTap: widget.onPreviousProduct,
                      child: Icon(
                        Icons.chevron_left_rounded,
                        size: 20,
                        color: widget.onPreviousProduct != null
                            ? AppColors.charcoal
                            : AppColors.charcoal.withValues(alpha: 0.25),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(
                        '${widget.currentProductIndex + 1} / ${widget.totalProducts}',
                        style: AppTextStyles.labelSmall.copyWith(
                          color: AppColors.charcoal,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    GestureDetector(
                      onTap: widget.onNextProduct,
                      child: Icon(
                        Icons.chevron_right_rounded,
                        size: 20,
                        color: widget.onNextProduct != null
                            ? AppColors.charcoal
                            : AppColors.charcoal.withValues(alpha: 0.25),
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
            ],
            _circleButton(
              icon: _isWished ? Icons.favorite : Icons.favorite_border,
              onTap: _toggleWishlist,
              color: _isWished ? AppColors.terracotta : null,
              semanticLabel: _isWished ? 'Remove from wishlist' : 'Add to wishlist',
            ),
            const SizedBox(width: AppDimensions.sm),
            _circleButton(
              icon: Icons.share_outlined,
              onTap: _showShareSheet,
              semanticLabel: 'Share product',
            ),
          ],
        ),
      ),
    );
  }

  Widget _circleButton({
    required IconData icon,
    required VoidCallback onTap,
    Color? color,
    String? semanticLabel,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Semantics(
        label: semanticLabel,
        button: true,
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: AppColors.surface.withValues(alpha: 0.9),
            shape: BoxShape.circle,
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 8)],
          ),
          child: Icon(icon, size: 18, color: color ?? AppColors.charcoal),
        ),
      ),
    );
  }

  // ─── 2. IMAGE GALLERY ──────────────────────────────────────────────────────

  Widget _buildImageGallery() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppDimensions.xl, AppDimensions.md, AppDimensions.xl, 0),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(_galleryImages.length, (index) {
              final isSelected = _selectedImageIndex == index;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: isSelected ? 18 : 7,
                height: 7,
                decoration: BoxDecoration(
                  color: isSelected ? AppColors.terracotta : AppColors.borderLight,
                  borderRadius: BorderRadius.circular(4),
                ),
              );
            }),
          ),
          const SizedBox(height: AppDimensions.md),
          SizedBox(
            height: 64,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _galleryImages.length,
              separatorBuilder: (_, _) => const SizedBox(width: AppDimensions.sm),
              itemBuilder: (context, index) {
                final isSelected = _selectedImageIndex == index;
                return GestureDetector(
                  onTap: () {
                    setState(() => _selectedImageIndex = index);
                    if (_pageController.hasClients) {
                      _pageController.animateToPage(
                        index,
                        duration: const Duration(milliseconds: 240),
                        curve: Curves.easeOut,
                      );
                    }
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppDimensions.radiusSM),
                      border: Border.all(
                        color: isSelected ? AppColors.terracotta : AppColors.borderLight,
                        width: isSelected ? 2 : 1,
                      ),
                    ),
                    child: Container(
                      color: Colors.white,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(AppDimensions.radiusSM - 1),
                        child: AdaptiveProductImage(
                          key: ValueKey('thumb_img_${widget.marketplaceProduct?.id ?? _product.id}_${index}_${_galleryImages[index]}'),
                          productId: widget.marketplaceProduct?.id ?? _product.id.toString(),
                          imageUrl: _galleryImages[index],
                          category: _product.category,
                          width: 64,
                          height: 64,
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // ─── 3. E-COMMERCE BUY BOX (HEADER + RATING + PRICE + QTY) ───────────────

  Widget _buildEcommerceBuyBox() {
    final inStock = _product.stock > 0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppDimensions.lg, AppDimensions.lg, AppDimensions.lg, 0),
      child: Container(
        padding: const EdgeInsets.all(AppDimensions.lg),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.borderLight),
          boxShadow: [
            BoxShadow(
              color: AppColors.brown.withValues(alpha: 0.05),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.warmBeige,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    _product.category.toUpperCase(),
                    style: AppTextStyles.labelSmall.copyWith(
                      color: AppColors.brown,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: (inStock ? AppColors.oliveGreen : AppColors.error).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    inStock ? 'In Stock (${_product.stock})' : 'Out of Stock',
                    style: TextStyle(
                      color: inStock ? AppColors.oliveGreen : AppColors.error,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.oliveGreen,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _product.rating.toStringAsFixed(1),
                        style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(width: 2),
                      const Icon(Icons.star_rounded, size: 13, color: Colors.white),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              _product.name,
              style: AppTextStyles.headlineMedium.copyWith(
                color: AppColors.charcoal,
                fontWeight: FontWeight.w700,
                height: 1.25,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'By ${_product.artisan} • ${_product.location} • ${_product.reviews} ${lang.t('buyerReviews')}',
              style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  '\u20B9${_product.price}',
                  style: AppTextStyles.displaySmall.copyWith(
                    color: AppColors.terracotta,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (_product.oldPrice != null) ...[
                  const SizedBox(width: 10),
                  Text(
                    '\u20B9${_product.oldPrice}',
                    style: AppTextStyles.bodyLarge.copyWith(
                      decoration: TextDecoration.lineThrough,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '$_discountPercent% ${lang.t('buyerOff')}',
                    style: AppTextStyles.labelMedium.copyWith(
                      color: AppColors.oliveGreen,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 2),
            Text(
              'Inclusive of all taxes • Free shipping above ₹499',
              style: AppTextStyles.caption.copyWith(color: AppColors.oliveGreen),
            ),
            const Divider(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  lang.t('quantity'),
                  style: AppTextStyles.titleSmall.copyWith(fontWeight: FontWeight.w700, color: AppColors.charcoal),
                ),
                Container(
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: AppColors.borderLight),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: _quantity > 1 ? () => setState(() => _quantity--) : null,
                        icon: const Icon(Icons.remove_rounded, size: 18),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Text(
                          '$_quantity',
                          style: AppTextStyles.titleSmall.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: _quantity < (_product.stock > 0 ? _product.stock : 10)
                            ? () => setState(() => _quantity++)
                            : null,
                        icon: const Icon(Icons.add_rounded, size: 18, color: AppColors.terracotta),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
              decoration: BoxDecoration(
                color: AppColors.cream.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _miniAssurance(Icons.local_shipping_outlined, 'Fast Delivery'),
                  _miniAssurance(Icons.assignment_return_outlined, '7-Day Return'),
                  _miniAssurance(Icons.verified_user_outlined, '100% Authentic'),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _openBulkRequirementForProduct,
                icon: const Icon(Icons.post_add_rounded, size: 18),
                label: const Text('Post Bulk Requirement for This Product', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.brown,
                  side: BorderSide(color: AppColors.brown.withValues(alpha: 0.35)),
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _miniAssurance(IconData icon, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: AppColors.brown),
        const SizedBox(width: 4),
        Text(
          label,
          style: AppTextStyles.caption.copyWith(color: AppColors.brown, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }

  // ─── 6. ARTISAN STORY ──────────────────────────────────────────────────────

  Widget _buildArtisanStory() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppDimensions.xl, AppDimensions.xxl, AppDimensions.xl, 0),
      child: Container(
        padding: const EdgeInsets.all(AppDimensions.lg),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppDimensions.radiusLG),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 12, offset: const Offset(0, 4))],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(lang.t('buyerCraftedBy'), style: AppTextStyles.labelSmall.copyWith(color: AppColors.textSecondary, letterSpacing: 1.2)),
            const SizedBox(height: AppDimensions.md),
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.warmBeige,
                    border: Border.all(color: AppColors.mustardGold.withValues(alpha: 0.3), width: 2),
                  ),
                  child: ClipOval(
                    child: Image.network(
                      'https://images.unsplash.com/photo-1544005313-94ddf0286df2?w=150&h=150&fit=crop&crop=face',
                      fit: BoxFit.cover,
                      cacheWidth: 120,
                      cacheHeight: 120,
                      errorBuilder: (context, error, stackTrace) {
                        return Icon(Icons.person, color: AppColors.brown, size: 28);
                      },
                    ),
                  ),
                ),
                const SizedBox(width: AppDimensions.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(_product.artisan, style: AppTextStyles.titleMedium),
                          const SizedBox(width: 4),
                          Icon(Icons.verified, size: 16, color: AppColors.oliveGreen),
                        ],
                      ),
                      Text(_product.location, style: AppTextStyles.bodySmall),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppDimensions.md),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppDimensions.md),
              decoration: BoxDecoration(
                color: AppColors.cream,
                borderRadius: BorderRadius.circular(AppDimensions.radiusSM),
              ),
              child: Text(
                lang.t('buyerArtisanQuote'),
                style: AppTextStyles.bodyMedium.copyWith(
                  fontStyle: FontStyle.italic,
                  color: AppColors.brown,
                  height: 1.5,
                ),
              ),
            ),
            const SizedBox(height: AppDimensions.md),
            GestureDetector(
              onTap: () {
                // Artisan profile navigation placeholder
              },
              child: Row(
                children: [
                  Text(lang.t('buyerMeetArtisan'), style: AppTextStyles.labelMedium.copyWith(color: AppColors.terracotta)),
                  const SizedBox(width: 4),
                  Icon(Icons.chevron_right, size: 18, color: AppColors.terracotta),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── 7. CRAFT STORY ────────────────────────────────────────────────────────

  Widget _buildCraftStory() {
    final shortDesc = _product.description;
    final fullDesc = '$shortDesc\n\nEach piece is unique, reflecting the individual artistry and cultural heritage of the craftsman. '
        'The techniques used have been perfected over centuries, passed from master to apprentice within artisan communities.';

    return Padding(
      padding: const EdgeInsets.fromLTRB(AppDimensions.xl, AppDimensions.xxl, AppDimensions.xl, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(lang.t('buyerAboutCraft'), style: AppTextStyles.titleMedium),
          const SizedBox(height: AppDimensions.sm),
          Text(
            _descriptionExpanded ? fullDesc : shortDesc,
            style: AppTextStyles.bodyMedium.copyWith(height: 1.6, color: AppColors.textSecondary),
          ),
          const SizedBox(height: AppDimensions.sm),
          GestureDetector(
            onTap: () => setState(() => _descriptionExpanded = !_descriptionExpanded),
            child: Text(
              _descriptionExpanded ? lang.t('buyerReadLess') : lang.t('buyerReadMore'),
              style: AppTextStyles.labelMedium.copyWith(color: AppColors.terracotta),
            ),
          ),
        ],
      ),
    );
  }

  // ─── 8. CRAFT DETAILS ──────────────────────────────────────────────────────

  Widget _buildCraftDetails() {
    final details = [
      _DetailRow(lang.t('buyerMaterial'), lang.t('buyerHandwovenCotton')),
      _DetailRow(lang.t('buyerTechnique'), 'Traditional ${_product.tags.isNotEmpty ? _product.tags.first : 'Handcraft'}'),
      _DetailRow(lang.t('buyerCraftRegion'), _product.location),
      _DetailRow(lang.t('buyerMadeBy'), lang.t('buyerSkilledArtisans')),
      _DetailRow(lang.t('buyerCare'), lang.t('buyerGentleHandWash')),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppDimensions.xl, AppDimensions.xxl, AppDimensions.xl, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(lang.t('buyerCraftDetails'), style: AppTextStyles.titleMedium),
          const SizedBox(height: AppDimensions.md),
          Container(
            padding: const EdgeInsets.all(AppDimensions.lg),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppDimensions.radiusLG),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 8, offset: const Offset(0, 2))],
            ),
            child: Column(
              children: details.map((d) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: AppDimensions.md),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 110,
                        child: Text(d.label, style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary)),
                      ),
                      Expanded(
                        child: Text(d.value, style: AppTextStyles.bodyMedium),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  // ─── 9. PRODUCT HIGHLIGHTS ─────────────────────────────────────────────────

  Widget _buildProductHighlights() {
    final highlights = [
      _Highlight(lang.t('buyerHandmade'), Icons.handyman_outlined),
      _Highlight(lang.t('buyerArtisanMade'), Icons.person_outline),
      _Highlight(lang.t('buyerEcoConscious'), Icons.eco_outlined),
      _Highlight(lang.t('buyerUniquePiece'), Icons.star_outline),
      _Highlight(lang.t('buyerMadeInIndia'), Icons.flag_outlined),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppDimensions.xl, AppDimensions.xxl, AppDimensions.xl, 0),
      child: Wrap(
        spacing: AppDimensions.sm,
        runSpacing: AppDimensions.sm,
        children: highlights.map((h) {
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: AppDimensions.md, vertical: AppDimensions.sm),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
              border: Border.all(color: AppColors.borderLight),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(h.icon, size: 14, color: AppColors.oliveGreen),
                const SizedBox(width: 4),
                Text(h.label, style: AppTextStyles.labelSmall.copyWith(color: AppColors.charcoal)),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  // ─── 10. DELIVERY INFORMATION ──────────────────────────────────────────────

  Widget _buildDeliveryInfo() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppDimensions.xl, AppDimensions.xxl, AppDimensions.xl, 0),
      child: Container(
        padding: const EdgeInsets.all(AppDimensions.lg),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppDimensions.radiusLG),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 8, offset: const Offset(0, 2))],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.local_shipping_outlined, size: 20, color: AppColors.brown),
                const SizedBox(width: AppDimensions.sm),
                Text(lang.t('buyerDeliveryTo'), style: AppTextStyles.titleSmall),
                const Spacer(),
                GestureDetector(
                  onTap: () {},
                  child: Text(lang.t('buyerChange'), style: AppTextStyles.labelMedium.copyWith(color: AppColors.terracotta)),
                ),
              ],
            ),
            const SizedBox(height: AppDimensions.md),
            Row(
              children: [
                Icon(Icons.schedule, size: 16, color: AppColors.textSecondary),
                const SizedBox(width: AppDimensions.sm),
                Text(lang.t('buyerEstDelivery'), style: AppTextStyles.bodyMedium),
              ],
            ),
            const SizedBox(height: AppDimensions.md),
            const Divider(color: AppColors.borderLight),
            const SizedBox(height: AppDimensions.sm),
            Row(
              children: [
                Icon(Icons.check_circle_outline, size: 16, color: AppColors.oliveGreen),
                const SizedBox(width: AppDimensions.sm),
                Text(lang.t('buyerSecurePackaging'), style: AppTextStyles.bodySmall),
                const SizedBox(width: AppDimensions.xl),
                Icon(Icons.check_circle_outline, size: 16, color: AppColors.oliveGreen),
                const SizedBox(width: AppDimensions.sm),
                Text(lang.t('buyerEasySupport'), style: AppTextStyles.bodySmall),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ─── 11. QUANTITY ──────────────────────────────────────────────────────────

  Widget _buildQuantitySelector() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppDimensions.xl, AppDimensions.xxl, AppDimensions.xl, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(lang.t('buyerQuantity'), style: AppTextStyles.titleMedium),
          const SizedBox(height: AppDimensions.md),
          Container(
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
              border: Border.all(color: AppColors.borderLight),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _quantityButton(
                  icon: Icons.remove,
                  onTap: _quantity > 1 ? () => setState(() => _quantity--) : null,
                ),
                Container(
                  width: 48,
                  alignment: Alignment.center,
                  child: Text('$_quantity', style: AppTextStyles.titleMedium),
                ),
                _quantityButton(
                  icon: Icons.add,
                  onTap: _quantity < 10 ? () => setState(() => _quantity++) : null,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _quantityButton({required IconData icon, VoidCallback? onTap}) {
    final isEnabled = onTap != null;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: isEnabled ? AppColors.cream : AppColors.surface,
          shape: BoxShape.circle,
        ),
        child: Icon(
          icon,
          size: 18,
          color: isEnabled ? AppColors.charcoal : AppColors.textSecondary.withValues(alpha: 0.3),
        ),
      ),
    );
  }

  // ─── 12. REVIEWS ───────────────────────────────────────────────────────────

  Widget _buildReviews() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppDimensions.xl, AppDimensions.xxl, AppDimensions.xl, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(lang.t('buyerCustomerReviews'), style: AppTextStyles.titleMedium),
          const SizedBox(height: AppDimensions.md),
          Row(
            children: [
              Text('4.8', style: AppTextStyles.displaySmall.copyWith(color: AppColors.mustardGold)),
              const SizedBox(width: AppDimensions.sm),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: List.generate(5, (i) => Icon(
                      i < 4 ? Icons.star_rounded : Icons.star_half_rounded,
                      size: 18,
                      color: AppColors.mustardGold,
                    )),
                  ),
                  Text('${_product.reviews} ${lang.t('buyerReviews')}', style: AppTextStyles.bodySmall),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppDimensions.lg),
          _reviewCard(
            'Beautiful craftsmanship and the detailing is even better in person.',
            'Ananya',
            5,
          ),
          const SizedBox(height: AppDimensions.sm),
          _reviewCard(
            'Feels genuinely handmade and premium. Loved the packaging too.',
            'Priya',
            5,
          ),
          const SizedBox(height: AppDimensions.sm),
          _reviewCard(
            'Great quality for the price. Will buy more as gifts.',
            'Rahul',
            4,
          ),
          const SizedBox(height: AppDimensions.md),
          GestureDetector(
            onTap: () {},
            child: Row(
              children: [
                Text(lang.t('buyerSeeAllReviews'), style: AppTextStyles.labelMedium.copyWith(color: AppColors.terracotta)),
                const SizedBox(width: 4),
                Icon(Icons.chevron_right, size: 18, color: AppColors.terracotta),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _reviewCard(String text, String name, int stars) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppDimensions.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 6, offset: const Offset(0, 1))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: List.generate(5, (i) => Icon(
              Icons.star_rounded,
              size: 14,
              color: i < stars ? AppColors.mustardGold : AppColors.border,
            )),
          ),
          const SizedBox(height: AppDimensions.sm),
          Text(text, style: AppTextStyles.bodyMedium.copyWith(height: 1.5)),
          const SizedBox(height: AppDimensions.sm),
          Text('\u2014 $name', style: AppTextStyles.labelMedium.copyWith(color: AppColors.textSecondary)),
        ],
      ),
    );
  }

  // ─── 13. SIMILAR CRAFTS ────────────────────────────────────────────────────

  Widget _buildSimilarCrafts() {
    final similar = MockProducts.all.where((p) => p.id != _product.id).take(3).toList();
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, AppDimensions.xxl, 0, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppDimensions.xl),
            child: Text(lang.t('buyerYouMayAlsoLike'), style: AppTextStyles.titleMedium),
          ),
          const SizedBox(height: AppDimensions.md),
          SizedBox(
            height: 200,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: AppDimensions.xl),
              scrollDirection: Axis.horizontal,
              itemCount: similar.length,
              separatorBuilder: (_, _) => const SizedBox(width: AppDimensions.md),
              itemBuilder: (context, index) {
                final p = similar[index];
                return GestureDetector(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ProductDetailsScreen(product: p),
                      ),
                    );
                  },
                  child: Container(
                    width: 150,
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
                      boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 8, offset: const Offset(0, 2))],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipRRect(
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(AppDimensions.radiusMD)),
                          child: Image.network(
                            p.imageUrl,
                            width: 150,
                            height: 110,
                            fit: BoxFit.cover,
                            cacheWidth: 300,
                            cacheHeight: 220,
                            errorBuilder: (context, error, stackTrace) {
                              return Container(
                                width: 150,
                                height: 110,
                                color: AppColors.warmBeige,
                                child: Icon(Icons.image_outlined, color: AppColors.textSecondary),
                              );
                            },
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(AppDimensions.sm),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(p.name, style: AppTextStyles.labelMedium.copyWith(fontSize: 12), maxLines: 1, overflow: TextOverflow.ellipsis),
                              const SizedBox(height: 2),
                              Text('\u20B9${p.price}', style: AppTextStyles.titleSmall.copyWith(color: AppColors.terracotta, fontSize: 14)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // ─── 14. BOTTOM PURCHASE BAR ───────────────────────────────────────────────

  Widget _buildBottomBar() {
    return Container(
      padding: EdgeInsets.fromLTRB(
        AppDimensions.xl,
        AppDimensions.md,
        AppDimensions.xl,
        MediaQuery.of(context).padding.bottom + AppDimensions.md,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 16, offset: const Offset(0, -4))],
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: _toggleWishlist,
            child: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.borderLight),
                borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
              ),
              child: Icon(
                _isWished ? Icons.favorite : Icons.favorite_border,
                color: _isWished ? AppColors.terracotta : AppColors.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: AppDimensions.md),
          Expanded(
            child: GestureDetector(
              onTap: _addToCart,
              child: Container(
                height: 48,
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.brown),
                  borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
                ),
                child: Center(
                  child: Text(lang.t('buyerAddToCart'), style: AppTextStyles.buttonMedium.copyWith(color: AppColors.brown)),
                ),
              ),
            ),
          ),
          const SizedBox(width: AppDimensions.md),
          Expanded(
            child: GestureDetector(
              onTap: _buyNow,
              child: Container(
                height: 48,
                decoration: BoxDecoration(
                  color: AppColors.terracotta,
                  borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
                ),
                child: Center(
                  child: Text(lang.t('buyerBuyNow'), style: AppTextStyles.buttonMedium.copyWith(color: AppColors.cream)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ─── 19. TRUST BADGES ──────────────────────────────────────────────────────

  Widget _buildTrustBadges() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppDimensions.xl, AppDimensions.xxl, AppDimensions.xl, 0),
      child: Container(
        padding: const EdgeInsets.all(AppDimensions.lg),
        decoration: BoxDecoration(
          color: AppColors.warmBeige.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(AppDimensions.radiusLG),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _trustBadge(Icons.verified_outlined, lang.t('buyerVerifiedArtisan')),
            _trustBadge(Icons.lock_outline, lang.t('buyerSecurePayment')),
            _trustBadge(Icons.handyman_outlined, lang.t('buyerHandcraftedProduct')),
            _trustBadge(Icons.favorite_outline, lang.t('buyerSupportCommunities')),
          ],
        ),
      ),
    );
  }

  Widget _trustBadge(IconData icon, String label) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 20, color: AppColors.brown),
        const SizedBox(height: 4),
        Text(label, style: AppTextStyles.labelSmall.copyWith(fontSize: 9, height: 1.3), textAlign: TextAlign.center),
      ],
    );
  }

  // ─── ACTIONS ───────────────────────────────────────────────────────────────

  void _toggleWishlist() {
    setState(() => _isWished = !_isWished);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(_isWished ? lang.t('buyerSavedToWishlist') : lang.t('buyerRemovedFromWishlist')),
        duration: const Duration(seconds: 1),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppDimensions.radiusSM)),
        backgroundColor: AppColors.charcoal,
      ),
    );
  }

  void _showShareSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppDimensions.radiusLG)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppDimensions.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(width: 40, height: 4, decoration: BoxDecoration(color: AppColors.divider, borderRadius: BorderRadius.circular(2))),
                ),
                const SizedBox(height: AppDimensions.lg),
                Text(lang.t('buyerShareCraft'), style: AppTextStyles.titleMedium),
                const SizedBox(height: AppDimensions.lg),
                _shareOption(Icons.chat_outlined, lang.t('buyerWhatsApp'), () => Navigator.pop(ctx)),
                _shareOption(Icons.camera_alt_outlined, lang.t('buyerInstagram'), () => Navigator.pop(ctx)),
                _shareOption(Icons.link, lang.t('buyerCopyLink'), () {
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(lang.t('buyerLinkCopied')),
                      behavior: SnackBarBehavior.floating,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppDimensions.radiusSM)),
                      backgroundColor: AppColors.charcoal,
                    ),
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _shareOption(IconData icon, String label, VoidCallback onTap) {
    return ListTile(
      leading: Icon(icon, color: AppColors.charcoal),
      title: Text(label, style: AppTextStyles.bodyMedium),
      onTap: onTap,
      contentPadding: EdgeInsets.zero,
    );
  }

  void _addToCart() {
    DataService().addToCart(
      CartItem(
        productId: 'p_${_product.id}',
        storeId: 'st_1',
        artisanId: 'ap_1',
        artisanName: _product.artisan,
        storeName: _product.artisan,
        productName: _product.name,
        productImage: _product.imageUrl,
        price: _product.price.toDouble(),
        quantity: _quantity,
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
              child: Text(lang.t('buyerViewCart'), style: AppTextStyles.labelMedium.copyWith(color: AppColors.mustardGold)),
            ),
          ],
        ),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppDimensions.radiusSM)),
        backgroundColor: AppColors.charcoal,
      ),
    );
  }

  Future<void> _openBulkRequirementForProduct() async {
    final data = DataService();
    MarketplaceProduct? matched = widget.marketplaceProduct;
    if (matched == null) {
      for (final p in data.publishedProducts) {
        if (p.id.hashCode.abs() == _product.id || p.name == _product.name) {
          matched = p;
          break;
        }
      }
    }
    matched ??= MarketplaceProduct(
      id: 'p_${_product.id}',
      storeId: 'st_1',
      artisanId: 'ap_1',
      name: _product.name,
      description: _product.description,
      price: _product.price.toDouble(),
      category: _product.category,
      imageUrls: [_product.imageUrl],
      stockQuantity: _product.stock,
      tags: _product.tags,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    if (!matched.bulkOrderAvailable) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Not Available for Bulk Orders'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    ArtisanProfile? resolvedArtisan;
    try {
      final artisans = await B2BService().getArtisans();
      for (final a in artisans) {
        if (a.id == matched.artisanId ||
            a.name.toLowerCase() == _product.artisan.toLowerCase()) {
          resolvedArtisan = a;
          break;
        }
      }
    } catch (_) {}

    resolvedArtisan ??= ArtisanProfile(
      id: matched.artisanId,
      userId: matched.artisanId,
      name: _product.artisan,
      craftSpecialization: matched.craftType ?? matched.category,
      location: _product.location,
      state: '',
      isVerified: true,
      createdAt: DateTime.now(),
      averageRating: _product.rating,
      totalReviews: _product.reviews,
    );

    if (!mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => B2BArtisanProfileScreen(
          artisan: resolvedArtisan!,
          initialProductForRequirement: matched,
        ),
      ),
    );
  }

  void _buyNow() {
    DataService().addToCart(
      CartItem(
        productId: 'p_${_product.id}',
        storeId: 'st_1',
        artisanId: 'ap_1',
        artisanName: _product.artisan,
        storeName: _product.artisan,
        productName: _product.name,
        productImage: _product.imageUrl,
        price: _product.price.toDouble(),
        quantity: _quantity,
      ),
    );
    Navigator.pushNamed(context, AppRoutes.checkout);
  }
}

class _DetailRow {
  final String label;
  final String value;
  const _DetailRow(this.label, this.value);
}

class _Highlight {
  final String label;
  final IconData icon;
  const _Highlight(this.label, this.icon);
}
