import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_dimensions.dart';
import '../../app/theme/app_text_styles.dart';
import '../localization/language_provider.dart';
import '../models/marketplace_product.dart';
import 'adaptive_product_image.dart';

class ProductDetailSheet extends StatefulWidget {
  final MarketplaceProduct product;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  const ProductDetailSheet({
    super.key,
    required this.product,
    this.onEdit,
    this.onDelete,
  });

  static Future<void> show(
    BuildContext context, {
    required MarketplaceProduct product,
    VoidCallback? onEdit,
    VoidCallback? onDelete,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ProductDetailSheet(
        product: product,
        onEdit: onEdit,
        onDelete: onDelete,
      ),
    );
  }

  @override
  State<ProductDetailSheet> createState() => _ProductDetailSheetState();
}

class _ProductDetailSheetState extends State<ProductDetailSheet> {
  int _currentImageIndex = 0;

  @override
  Widget build(BuildContext context) {
    final lang = LanguageProvider.of(context);
    final p = widget.product;
    final images = p.imageUrls.isNotEmpty ? p.imageUrls : [''];

    return DraggableScrollableSheet(
      initialChildSize: 0.88,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (ctx, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              children: [
                // Drag handle & close row
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: p.isPublished
                              ? AppColors.oliveGreen.withValues(alpha: 0.12)
                              : Colors.orange.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Text(
                          p.isPublished ? '● Published' : '● Draft Listing',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: p.isPublished ? AppColors.oliveGreen : Colors.orange.shade800,
                          ),
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        icon: const Icon(Icons.close_rounded, size: 22, color: AppColors.charcoal),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                ),

                const Divider(height: 1, color: AppColors.borderLight),

                Expanded(
                  child: ListView(
                    controller: scrollController,
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                    children: [
                      // Multiple Images Carousel
                      _buildImageCarousel(images),

                      const SizedBox(height: 16),

                      // Title & Price Row
                      Text(
                        p.name,
                        style: AppTextStyles.headlineSmall.copyWith(
                          fontWeight: FontWeight.bold,
                          color: AppColors.charcoal,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Text(
                            '₹${p.effectivePrice.toInt()}',
                            style: AppTextStyles.headlineMedium.copyWith(
                              fontWeight: FontWeight.bold,
                              color: AppColors.brown,
                            ),
                          ),
                          if (p.hasDiscount) ...[
                            const SizedBox(width: 8),
                            Text(
                              '₹${p.price.toInt()}',
                              style: AppTextStyles.bodyMedium.copyWith(
                                decoration: TextDecoration.lineThrough,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.error.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                '${p.discountPercent.toStringAsFixed(0)}% OFF',
                                style: const TextStyle(
                                  color: AppColors.error,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),

                      const SizedBox(height: 16),

                      // Structured Specification Grid
                      _buildInfoGrid(p, lang),

                      const SizedBox(height: 16),

                      // Description
                      if (p.description.trim().isNotEmpty) ...[
                        Text(
                          lang.t('description'),
                          style: AppTextStyles.titleSmall.copyWith(
                            fontWeight: FontWeight.bold,
                            color: AppColors.charcoal,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.warmBeige.withValues(alpha: 0.25),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppColors.borderLight),
                          ),
                          child: Text(
                            p.description.trim(),
                            style: AppTextStyles.bodyMedium.copyWith(
                              height: 1.45,
                              color: AppColors.charcoal,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],

                      // Tags
                      if (p.tags.isNotEmpty) ...[
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: p.tags.map((tag) {
                            return Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: AppColors.terracotta.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Text(
                                '#$tag',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.terracotta,
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 16),
                      ],

                      // Bottom Actions (Edit & Delete)
                      Row(
                        children: [
                          if (widget.onDelete != null) ...[
                            Expanded(
                              flex: 1,
                              child: OutlinedButton.icon(
                                onPressed: () {
                                  Navigator.pop(context);
                                  widget.onDelete?.call();
                                },
                                icon: const Icon(Icons.delete_outline_rounded, color: AppColors.error, size: 18),
                                label: Text(lang.t('delete'), style: const TextStyle(color: AppColors.error)),
                                style: OutlinedButton.styleFrom(
                                  side: const BorderSide(color: AppColors.error),
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                          ],
                          Expanded(
                            flex: 2,
                            child: ElevatedButton.icon(
                              onPressed: () {
                                Navigator.pop(context);
                                widget.onEdit?.call();
                              },
                              icon: const Icon(Icons.edit_rounded, size: 18),
                              label: Text(lang.t('editProduct')),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.terracotta,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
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
      },
    );
  }

  Widget _buildImageCarousel(List<String> images) {
    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(
            height: 220,
            width: double.infinity,
            child: PageView.builder(
              itemCount: images.length,
              onPageChanged: (idx) => setState(() => _currentImageIndex = idx),
              itemBuilder: (_, index) {
                return AdaptiveProductImage(
                  imageUrl: images[index],
                  fit: BoxFit.cover,
                );
              },
            ),
          ),
        ),
        if (images.length > 1) ...[
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(images.length, (idx) {
              final isCurrent = idx == _currentImageIndex;
              return Container(
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: isCurrent ? 18 : 6,
                height: 6,
                decoration: BoxDecoration(
                  color: isCurrent ? AppColors.terracotta : AppColors.borderLight,
                  borderRadius: BorderRadius.circular(3),
                ),
              );
            }),
          ),
        ],
      ],
    );
  }

  Widget _buildInfoGrid(MarketplaceProduct p, LanguageProvider lang) {
    final fields = <Map<String, String>>[
      {'label': lang.t('category'), 'value': p.category.isNotEmpty ? p.category : p.subcategory},
      if (p.craftType != null && p.craftType!.isNotEmpty)
        {'label': lang.t('craftTechnique'), 'value': p.craftType!},
      if (p.material != null && p.material!.isNotEmpty)
        {'label': lang.t('material'), 'value': p.material!},
      if (p.dimensions != null && p.dimensions!.isNotEmpty)
        {'label': lang.t('sizeDimensions'), 'value': p.dimensions!},
      if (p.weight != null && p.weight!.isNotEmpty)
        {'label': lang.t('weight'), 'value': p.weight!},
      {'label': lang.t('availableStock'), 'value': '${p.stockQuantity} units'},
      if (p.shippingInfo != null && p.shippingInfo!.isNotEmpty)
        {'label': 'Shipping / Lead Time', 'value': p.shippingInfo!},
    ];

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.warmBeige.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Column(
        children: fields.map((f) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 140,
                  child: Text(
                    f['label']!,
                    style: AppTextStyles.bodySmall.copyWith(
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    f['value']!,
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: AppColors.charcoal,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}
