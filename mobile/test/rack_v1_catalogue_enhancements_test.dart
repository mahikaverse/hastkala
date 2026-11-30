import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rackai/core/localization/language_provider.dart';
import 'package:rackai/core/models/marketplace_product.dart';
import 'package:rackai/core/services/catalogue_export_service.dart';
import 'package:rackai/core/services/data_service.dart';
import 'package:rackai/core/utils/app_notification.dart';
import 'package:rackai/core/widgets/catalogue_export_modal.dart';
import 'package:rackai/core/widgets/product_detail_sheet.dart';
import 'package:rackai/features/products/models/product_draft.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
  });

  group('1. Success Notifications & Sound Tests', () {
    testWidgets('AppNotification.showSuccess displays green styled notification', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () {
                  AppNotification.showSuccess(ctx, 'Product updated successfully');
                },
                child: const Text('Trigger Success'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Trigger Success'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Product updated successfully'), findsOneWidget);
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    });

    testWidgets('AppNotification.showError displays red styled notification without sound', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () {
                  AppNotification.showError(ctx, 'Stock cannot be negative');
                },
                child: const Text('Trigger Error'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Trigger Error'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Stock cannot be negative'), findsOneWidget);
      expect(find.byIcon(Icons.error_outline_rounded), findsOneWidget);
    });
  });

  group('2. Advanced Catalogue Export & Product Selection Tests', () {
    final List<MarketplaceProduct> testProducts = [
      MarketplaceProduct(
        id: 'p1',
        storeId: 'store_1',
        artisanId: 'art_1',
        name: 'Blue Pottery Vase',
        category: 'Pottery',
        craftType: 'Handmade Pottery',
        price: 850.0,
        stockQuantity: 15,
        isPublished: true,
        imageUrls: const ['https://example.com/p1.jpg', 'https://example.com/p1_2.jpg'],
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      ),
      MarketplaceProduct(
        id: 'p2',
        storeId: 'store_1',
        artisanId: 'art_1',
        name: 'Handloom Cotton Scarf',
        category: 'Textiles',
        craftType: 'Handmade Weaving',
        price: 450.0,
        stockQuantity: 25,
        isPublished: false,
        imageUrls: const ['https://example.com/p2.jpg'],
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      ),
      MarketplaceProduct(
        id: 'p3',
        storeId: 'store_1',
        artisanId: 'art_1',
        name: 'Brass Diya Stand',
        category: 'Metal Craft',
        craftType: 'Brass Casting',
        price: 1200.0,
        stockQuantity: 8,
        isPublished: true,
        imageUrls: const ['https://example.com/p3.jpg'],
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      ),
    ];

    test('Export service respects selected subset of products', () async {
      final selectedMapList = [
        {
          'id': testProducts[0].id,
          'title': testProducts[0].name,
          'category': testProducts[0].category,
          'price': testProducts[0].price,
          'stock': testProducts[0].stockQuantity,
          'status': testProducts[0].isPublished ? 'published' : 'draft',
        },
      ];

      final csvFile = await CatalogueExportService.generateCSV(
        selectedMapList,
        directory: Directory.systemTemp,
      );
      expect(csvFile.existsSync(), isTrue);
      final csvContent = await csvFile.readAsString();
      expect(csvContent, contains('Blue Pottery Vase'));
      expect(csvContent, isNot(contains('Handloom Cotton Scarf')));

      final excelFile = await CatalogueExportService.generateExcel(
        selectedMapList,
        directory: Directory.systemTemp,
      );
      expect(excelFile.existsSync(), isTrue);
      expect(excelFile.lengthSync(), greaterThan(100));

      final pdfFile = await CatalogueExportService.generatePDF(
        selectedMapList,
        directory: Directory.systemTemp,
      );
      expect(pdfFile.existsSync(), isTrue);
      expect(pdfFile.lengthSync(), greaterThan(100));
    });

    testWidgets('CatalogueExportModal renders product list with checkboxes and filters', (tester) async {
      tester.view.physicalSize = const Size(1200, 2000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final langProvider = LanguageProvider();
      await tester.pumpWidget(
        LanguageScope(
          provider: langProvider,
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (ctx) => ElevatedButton(
                  onPressed: () {
                    CatalogueExportModal.show(ctx, storeName: 'RACK Artisan Store', products: testProducts);
                  },
                  child: const Text('Open Export Modal'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Export Modal'));
      await tester.pumpAndSettle();

      // All 3 products rendered
      expect(find.text('Blue Pottery Vase'), findsOneWidget);
      expect(find.text('Handloom Cotton Scarf'), findsOneWidget);
      expect(find.text('Brass Diya Stand'), findsOneWidget);

      // Format selector present (Excel, CSV, PDF)
      expect(find.text('Excel'), findsOneWidget);
      expect(find.text('CSV'), findsOneWidget);
      expect(find.text('PDF'), findsOneWidget);

      // Selection summary
      expect(find.textContaining('3 of 3 products selected'), findsOneWidget);

      // Deselect all
      await tester.tap(find.text('Deselect All'));
      await tester.pumpAndSettle();
      expect(find.textContaining('0 of 3 products selected'), findsOneWidget);

      // Select all
      await tester.tap(find.text('Select All'));
      await tester.pumpAndSettle();
      expect(find.textContaining('3 of 3 products selected'), findsOneWidget);
    });
  });

  group('3. Product Details Sheet & Three-Dot Menu Information', () {
    final productWithFullInfo = MarketplaceProduct(
      id: 'full_p1',
      storeId: 'store_1',
      artisanId: 'art_1',
      name: 'Madhubani Handpainted Wall Clock',
      description: 'Traditional Mithila art handcrafted on wooden base with silent sweep movement.',
      category: 'Home Decor',
      craftType: 'Madhubani Painting',
      material: 'Teak Wood & Acrylic',
      dimensions: '12 x 12 inches',
      weight: '650 g',
      price: 1599.0,
      discountPrice: 1299.0,
      stockQuantity: 12,
      isPublished: true,
      tags: const ['Wall Decor', 'Handmade', 'Mithila Art', 'Gift Item'],
      shippingInfo: 'Dispatched in 2-3 business days',
      imageUrls: const [
        'assets/images/craft_pottery.jpg',
        'assets/images/craft_weaving.jpg',
      ],
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    testWidgets('ProductDetailSheet displays all saved product specifications and tags', (tester) async {
      tester.view.physicalSize = const Size(1200, 2000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final langProvider = LanguageProvider();
      await tester.pumpWidget(
        LanguageScope(
          provider: langProvider,
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (ctx) => ElevatedButton(
                  onPressed: () {
                    ProductDetailSheet.show(ctx, product: productWithFullInfo);
                  },
                  child: const Text('Show Details'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Show Details'));
      await tester.pumpAndSettle();

      // Product name and price
      expect(find.text('Madhubani Handpainted Wall Clock'), findsOneWidget);
      expect(find.text('₹1299'), findsOneWidget);

      // Description
      expect(find.text('Traditional Mithila art handcrafted on wooden base with silent sweep movement.'), findsOneWidget);

      // Tags
      expect(find.text('#Wall Decor'), findsOneWidget);
      expect(find.text('#Mithila Art'), findsOneWidget);
    });
  });

  group('4. Multiple Product Images & Backward Compatibility Tests', () {
    test('MarketplaceProduct supports multiple images and preserves single image compatibility', () {
      // Single image (legacy / default)
      final singleImageProduct = MarketplaceProduct(
        id: 'legacy_1',
        storeId: 's1',
        artisanId: 'a1',
        name: 'Terracotta Diya',
        category: 'Pottery',
        price: 120.0,
        stockQuantity: 50,
        imageUrls: const ['https://example.com/diya.jpg'],
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      expect(singleImageProduct.imageUrls.length, equals(1));
      expect(singleImageProduct.imageUrls.first, equals('https://example.com/diya.jpg'));

      // Multiple images
      final multiImageProduct = singleImageProduct.copyWith(
        imageUrls: const [
          'https://example.com/diya.jpg',
          'https://example.com/diya_close.jpg',
          'https://example.com/diya_lit.jpg',
        ],
      );

      expect(multiImageProduct.imageUrls.length, equals(3));
      expect(multiImageProduct.imageUrls.first, equals('https://example.com/diya.jpg'));
    });

    test('ProductDraft supports additionalImages and provides allImages list', () {
      final draft = ProductDraft(
        productName: 'Handmade Clay Pot',
        imagePath: '/storage/primary.jpg',
        additionalImages: const ['/storage/angle1.jpg', '/storage/angle2.jpg'],
      );

      expect(draft.allImages.length, equals(3));
      expect(draft.allImages.first, equals('/storage/primary.jpg'));
      expect(draft.allImages[1], equals('/storage/angle1.jpg'));
      expect(draft.allImages[2], equals('/storage/angle2.jpg'));
    });

    test('DataService publishes ProductDraft with all images into MarketplaceProduct', () async {
      final dataService = DataService();
      final draft = ProductDraft(
        productName: 'Kutch Embroidered Cushion Cover',
        price: 799,
        category: 'Textiles',
        imagePath: 'assets/images/craft_pottery.jpg',
        additionalImages: const ['assets/images/craft_weaving.jpg'],
        quantity: 10,
        productType: 'Handmade',
      );

      final publishedProduct = await dataService.publishProductDraft(draft);

      expect(publishedProduct.name, equals('Kutch Embroidered Cushion Cover'));
      expect(publishedProduct.imageUrls.length, equals(2));
      expect(publishedProduct.imageUrls[0], equals('assets/images/craft_pottery.jpg'));
      expect(publishedProduct.imageUrls[1], equals('assets/images/craft_weaving.jpg'));
    });
  });
}
