import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:hastkala/core/models/marketplace_product.dart';
import 'package:hastkala/core/services/api_config.dart';
import 'package:hastkala/core/widgets/adaptive_product_image.dart';
import 'package:hastkala/core/widgets/product_image_gallery.dart';
import 'package:hastkala/features/b2b/widgets/b2b_product_image.dart';

void main() {
  testWidgets('Mortal Amrit Bottle resolves /uploads path identically for Explore and Details', (tester) async {
    final now = DateTime(2026, 1, 1);
    final product = MarketplaceProduct(
      id: 'prod_1796456211167',
      storeId: 'st_1',
      artisanId: 'ap_1',
      name: 'Mortal Amrit Bottle',
      price: 500,
      imageUrls: const ['/uploads/prod_1796456211167.jpg'],
      createdAt: now,
      updatedAt: now,
    );

    final primary = B2BProductImage.getPrimaryImage(product);
    final gallery = B2BProductImage.resolveProductImages(product);
    expect(primary, ApiConfig.resolveImageUrl('/uploads/prod_1796456211167.jpg'));
    expect(gallery, [primary]);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              B2BProductImage(
                productId: product.id,
                imageUrl: primary,
                height: 100,
              ),
              Expanded(
                child: ProductImageGallery(
                  productId: product.id,
                  imageUrls: gallery,
                ),
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.byKey(ValueKey('prod_img_prod_1796456211167_$primary')), findsOneWidget);
    expect(find.byKey(ValueKey('gallery_img_prod_1796456211167_0_$primary')), findsOneWidget);
  });

  testWidgets('Empty/missing product image renders neutral placeholder (no random Unsplash/basket)', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              AdaptiveProductImage(productId: 'p_empty', imageUrl: ''),
              B2BProductImage(productId: 'p_empty', imageUrl: null),
            ],
          ),
        ),
      ),
    );

    expect(find.byKey(const ValueKey('adaptive_placeholder_p_empty')), findsOneWidget);
    expect(find.byKey(const ValueKey('placeholder_p_empty')), findsOneWidget);
  });

  testWidgets('ProductImageGallery orders preview -> info -> thumbnails and syncs counter', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ProductImageGallery(
              productId: 'prod_gal_1',
              imageUrls: ['/uploads/a.jpg', '/uploads/b.jpg', '/uploads/a.jpg?t=123'],
              infoBelowPreview: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Brass Lamp'),
                  Text('₹999'),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    // Duplicate '/uploads/a.jpg?t=123' is deduplicated to 2 unique images
    expect(find.text('1 / 2'), findsOneWidget);
    expect(find.byKey(const ValueKey('gallery_thumb_prod_gal_1_0')), findsOneWidget);
    expect(find.byKey(const ValueKey('gallery_thumb_prod_gal_1_1')), findsOneWidget);
    expect(find.byKey(const ValueKey('gallery_thumb_prod_gal_1_2')), findsNothing);

    // Order check: preview PageView above product info, product info above thumbnails
    final previewTop = tester.getTopLeft(find.byKey(const ValueKey('gallery_pageview_prod_gal_1'))).dy;
    final nameTop = tester.getTopLeft(find.text('Brass Lamp')).dy;
    final thumbTop = tester.getTopLeft(find.byKey(const ValueKey('gallery_thumb_prod_gal_1_0'))).dy;
    expect(previewTop < nameTop, isTrue);
    expect(nameTop < thumbTop, isTrue);

    // Tap second thumbnail -> counter updates to 2 / 2
    await tester.tap(find.byKey(const ValueKey('gallery_thumb_prod_gal_1_1')));
    await tester.pumpAndSettle();
    expect(find.text('2 / 2'), findsOneWidget);
  });

  testWidgets('Single-image ProductImageGallery hides thumbnail navigation', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ProductImageGallery(
            productId: 'prod_single',
            imageUrls: ['/uploads/only.jpg'],
          ),
        ),
      ),
    );

    expect(find.byKey(const ValueKey('gallery_pageview_prod_single')), findsOneWidget);
    expect(find.byKey(const ValueKey('gallery_thumb_prod_single_0')), findsNothing);
    expect(find.byKey(const ValueKey('gallery_counter_prod_single')), findsNothing);
  });
}
