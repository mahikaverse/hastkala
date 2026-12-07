import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/models/marketplace_product.dart';
import '../../../core/services/api_config.dart';

/// Shared product image resolution and rendering for Buyer/B2B screens.
class B2BProductImage extends StatelessWidget {
  final String productId;
  final String? imageUrl;
  final double? width;
  final double? height;
  final BoxFit fit;
  final bool showShimmer;
  final double placeholderIconSize;

  const B2BProductImage({
    super.key,
    required this.productId,
    required this.imageUrl,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.showShimmer = false,
    this.placeholderIconSize = 32,
  });

  static List<String> resolveProductImages(MarketplaceProduct product) {
    final seen = <String>{};
    final result = <String>[];
    for (final raw in product.imageUrls) {
      final trimmed = raw.trim();
      if (trimmed.isEmpty) continue;
      final resolved = ApiConfig.resolveImageUrl(trimmed).trim();
      if (resolved.isEmpty) continue;
      if (seen.add(resolved)) {
        result.add(resolved);
      }
    }
    return result;
  }

  static String? getPrimaryImage(MarketplaceProduct product) {
    final images = resolveProductImages(product);
    return images.isNotEmpty ? images.first : null;
  }

  Widget _neutralPlaceholder() {
    return Container(
      key: ValueKey('placeholder_$productId'),
      width: width,
      height: height,
      color: AppColors.frenchPorcelain,
      child: Center(
        child: Icon(
          Icons.image_outlined,
          size: placeholderIconSize,
          color: AppColors.brown.withValues(alpha: 0.3),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final raw = imageUrl?.trim() ?? '';
    if (raw.isEmpty) {
      return _neutralPlaceholder();
    }

    final resolved = ApiConfig.resolveImageUrl(raw).trim();
    if (resolved.isEmpty) {
      return _neutralPlaceholder();
    }

    final imageKey = ValueKey('prod_img_${productId}_$resolved');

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
          key: imageKey,
          fit: fit,
          width: width,
          height: height,
          errorBuilder: (_, __, ___) => _neutralPlaceholder(),
        );
      } catch (_) {
        return _neutralPlaceholder();
      }
    }

    if (resolved.startsWith('http://') || resolved.startsWith('https://')) {
      return Image.network(
        resolved,
        key: imageKey,
        fit: fit,
        width: width,
        height: height,
        loadingBuilder: showShimmer
            ? (context, child, loadingProgress) {
                if (loadingProgress == null) return child;
                return Container(
                  color: AppColors.frenchPorcelain,
                  child: Center(
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.terracotta.withValues(alpha: 0.4),
                      ),
                    ),
                  ),
                );
              }
            : null,
        errorBuilder: (_, __, ___) => _neutralPlaceholder(),
      );
    }

    if (resolved.startsWith('assets/')) {
      return Image.asset(
        resolved,
        key: imageKey,
        fit: fit,
        width: width,
        height: height,
        errorBuilder: (_, __, ___) => _neutralPlaceholder(),
      );
    }

    try {
      final file = File(resolved);
      if (file.existsSync()) {
        return Image.file(
          file,
          key: imageKey,
          fit: fit,
          width: width,
          height: height,
          errorBuilder: (_, __, ___) => _neutralPlaceholder(),
        );
      }
    } catch (_) {}

    return _neutralPlaceholder();
  }
}
