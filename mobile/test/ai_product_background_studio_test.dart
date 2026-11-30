import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rackai/core/models/product_background.dart';
import 'package:rackai/core/services/image_composition_service.dart';
import 'package:rackai/core/widgets/product_background_painter.dart';
import 'package:rackai/features/catalog/presentation/ai_product_background_studio_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AI Product Background Studio Tests', () {
    test('1. Background Library has all 12 new premium photography templates', () {
      final library = ProductBackground.library;
      final premium12 = ProductBackground.premium12;

      expect(premium12.length, 12);
      expect(library.length, greaterThanOrEqualTo(26));

      // 1. Luxury Nude Curtain Studio
      expect(premium12.any((b) => b.id == 'luxury_nude_curtain_studio'), true);
      final curtain = premium12.firstWhere((b) => b.id == 'luxury_nude_curtain_studio');
      expect(curtain.name, 'Luxury Nude Curtain Studio');
      expect(curtain.category, BackgroundCategory.studio);
      expect(curtain.shadowIntensity, 0.6);

      // 2. Minimal Beige Display Table
      expect(premium12.any((b) => b.id == 'minimal_beige_display_table'), true);
      final table = premium12.firstWhere((b) => b.id == 'minimal_beige_display_table');
      expect(table.name, 'Minimal Beige Display Table');
      expect(table.category, BackgroundCategory.lifestyle);

      // 3. Luxury Shoe Showcase
      expect(premium12.any((b) => b.id == 'luxury_shoe_showcase'), true);
      final shoe = premium12.firstWhere((b) => b.id == 'luxury_shoe_showcase');
      expect(shoe.name, 'Luxury Shoe Showcase');
      expect(shoe.category, BackgroundCategory.commercial);

      // 4. Premium Marble Studio
      expect(premium12.any((b) => b.id == 'premium_marble_studio'), true);
      final marble = premium12.firstWhere((b) => b.id == 'premium_marble_studio');
      expect(marble.name, 'Premium Marble Studio');
      expect(marble.category, BackgroundCategory.nature);

      // 5. Modern Arch Display
      expect(premium12.any((b) => b.id == 'modern_arch_display'), true);
      final arch = premium12.firstWhere((b) => b.id == 'modern_arch_display');
      expect(arch.name, 'Modern Arch Display');
      expect(arch.category, BackgroundCategory.lifestyle);

      // 6. Luxury Pedestal Showcase
      expect(premium12.any((b) => b.id == 'luxury_pedestal_showcase'), true);
      final pedestal = premium12.firstWhere((b) => b.id == 'luxury_pedestal_showcase');
      expect(pedestal.name, 'Luxury Pedestal Showcase');
      expect(pedestal.category, BackgroundCategory.commercial);

      // 7. Soft Fabric Draped Studio
      expect(premium12.any((b) => b.id == 'soft_fabric_draped_studio'), true);
      final fabric = premium12.firstWhere((b) => b.id == 'soft_fabric_draped_studio');
      expect(fabric.name, 'Soft Fabric Draped Studio');
      expect(fabric.category, BackgroundCategory.studio);

      // 8. Wooden Lifestyle Display
      expect(premium12.any((b) => b.id == 'wooden_lifestyle_display'), true);
      final wood = premium12.firstWhere((b) => b.id == 'wooden_lifestyle_display');
      expect(wood.name, 'Wooden Lifestyle Display');
      expect(wood.category, BackgroundCategory.nature);

      // 9. Modern Concrete Studio
      expect(premium12.any((b) => b.id == 'modern_concrete_studio'), true);
      final concrete = premium12.firstWhere((b) => b.id == 'modern_concrete_studio');
      expect(concrete.name, 'Modern Concrete Studio');
      expect(concrete.category, BackgroundCategory.studio);

      // 10. Luxury Black Display Studio
      expect(premium12.any((b) => b.id == 'luxury_black_display_studio'), true);
      final black = premium12.firstWhere((b) => b.id == 'luxury_black_display_studio');
      expect(black.name, 'Luxury Black Display Studio');
      expect(black.category, BackgroundCategory.commercial);

      // 11. Premium Glass Display
      expect(premium12.any((b) => b.id == 'premium_glass_display'), true);
      final glass = premium12.firstWhere((b) => b.id == 'premium_glass_display');
      expect(glass.name, 'Premium Glass Display');
      expect(glass.category, BackgroundCategory.commercial);

      // 12. Minimal Lifestyle Shelf
      expect(premium12.any((b) => b.id == 'minimal_lifestyle_shelf'), true);
      final shelf = premium12.firstWhere((b) => b.id == 'minimal_lifestyle_shelf');
      expect(shelf.name, 'Minimal Lifestyle Shelf');
      expect(shelf.category, BackgroundCategory.lifestyle);

      // Plain & Transparent options preserved
      expect(library.any((b) => b.id == 'plain_original' && b.isOriginal), true);
      expect(library.any((b) => b.id == 'transparent_cutout' && b.isTransparent), true);
    });

    test('2. Product-aware background recommendations map correctly to categories', () {
      // Shoes -> Shoe Showcase, Concrete Studio, etc.
      final shoeRecs = ProductBackground.getRecommended('Footwear & Shoes');
      expect(shoeRecs.any((b) => b.id == 'luxury_shoe_showcase'), true);

      // Bags -> Nude Curtain Studio, Pedestal Showcase, etc.
      final bagRecs = ProductBackground.getRecommended('Leather Handbags');
      expect(bagRecs.any((b) => b.id == 'luxury_nude_curtain_studio' || b.id == 'luxury_pedestal_showcase'), true);

      // Clothing -> Draped Fabric Studio, etc.
      final clothingRecs = ProductBackground.getRecommended('Ethnic Clothing & Saree');
      expect(clothingRecs.any((b) => b.id == 'soft_fabric_draped_studio'), true);

      // Cosmetics -> Glass Display, Marble Studio, etc.
      final cosmeticRecs = ProductBackground.getRecommended('Organic Cosmetics & Skincare');
      expect(cosmeticRecs.any((b) => b.id == 'premium_glass_display' || b.id == 'premium_marble_studio'), true);

      // Electronics -> Concrete Studio, Black Display, etc.
      final techRecs = ProductBackground.getRecommended('Electronics & Smart Watches');
      expect(techRecs.any((b) => b.id == 'modern_concrete_studio' || b.id == 'luxury_black_display_studio'), true);

      // Home Decor -> Wooden Lifestyle, Minimal Shelf, etc.
      final homeRecs = ProductBackground.getRecommended('Home Decor & Wooden Handicrafts');
      expect(homeRecs.any((b) => b.id == 'wooden_lifestyle_display' || b.id == 'minimal_lifestyle_shelf'), true);

      // Jewellery -> Luxury Black, etc.
      final jewelRecs = ProductBackground.getRecommended('Diamond Jewellery');
      expect(jewelRecs.any((b) => b.id == 'luxury_black_display_studio'), true);
    });

    test('3. ProductBackgroundPainter renders all 12 templates and contact shadows cleanly', () {
      final pictureRecorder = ui.PictureRecorder();
      final canvas = Canvas(pictureRecorder, const Rect.fromLTWH(0, 0, 1080, 1080));
      const size = Size(1080, 1080);
      const thumbSize = Size(72, 72);

      for (final bg in ProductBackground.library) {
        // Full resolution render
        final painter = ProductBackgroundPainter(background: bg, isThumbnail: false);
        painter.paint(canvas, size);

        // Thumbnail render
        final thumbPainter = ProductBackgroundPainter(background: bg, isThumbnail: true);
        thumbPainter.paint(canvas, thumbSize);

        expect(painter.shouldRepaint(ProductBackgroundPainter(background: bg)), false);
      }

      // Contact shadow render
      final shadow = ProductContactShadowPainter(intensity: 0.75, scale: 1.1, offset: const Offset(10, 5));
      shadow.paint(canvas, size);
      expect(shadow.shouldRepaint(ProductContactShadowPainter(intensity: 0.75, scale: 1.1, offset: const Offset(10, 5))), false);
      expect(shadow.shouldRepaint(ProductContactShadowPainter(intensity: 0.90, scale: 1.1, offset: const Offset(10, 5))), true);

      final picture = pictureRecorder.endRecording();
      expect(picture, isNotNull);
    });

    test('4. ImageCompositionService preserves original image path for Plain/Original', () async {
      final service = ImageCompositionService();
      final original = ProductBackground.library.firstWhere((b) => b.id == 'plain_original');
      const testPath = 'dummy_path_photo.jpg';

      final result = await service.compositeAndSave(
        originalPath: testPath,
        background: original,
        position: Offset.zero,
        scale: 1.0,
      );

      expect(result, testPath);
    });

    testWidgets('5. AIProductBackgroundStudioScreen renders UI, category chips, recommended banner, and controls', (WidgetTester tester) async {
      // Create a temporary test image file
      final tempDir = Directory.systemTemp.createTempSync('studio_test_');
      final dummyFile = File('${tempDir.path}/test_product.jpg');
      dummyFile.writeAsBytesSync([0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10, 0x4A, 0x46, 0x49, 0x46, 0x00, 0x01, 0x01, 0x00, 0x00, 0x01, 0x00, 0x01, 0x00, 0x00, 0xFF, 0xDB]);

      final dummyFile2 = File('${tempDir.path}/test_product_2.jpg');
      dummyFile2.writeAsBytesSync([0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10, 0x4A, 0x46, 0x49, 0x46, 0x00, 0x01, 0x01, 0x00, 0x00, 0x01, 0x00, 0x01, 0x00, 0x00, 0xFF, 0xDB]);

      await tester.pumpWidget(
        MaterialApp(
          home: AIProductBackgroundStudioScreen(
            initialImagePath: dummyFile.path,
            initialAdditionalImages: [dummyFile2.path],
            productCategory: 'Footwear & Shoes',
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 100));

      // Verify title & app bar
      expect(find.text('AI Background Studio'), findsOneWidget);
      expect(find.text('Choose professional lighting & backdrops'), findsOneWidget);

      // Verify Category Recommendation Banner appears for 'Footwear & Shoes'
      expect(find.text('Recommended setups for Footwear & Shoes'), findsOneWidget);

      // Verify multi-image thumbnail strip is visible and has Apply to All
      expect(find.text('Apply to All'), findsOneWidget);

      // Verify Category Filter Chips exist (All, Recommended, Studio, Lifestyle, Commercial, Nature-Inspired, Plain)
      expect(find.text('All'), findsOneWidget);
      expect(find.text('Recommended'), findsOneWidget);
      expect(find.text('Studio'), findsOneWidget);
      expect(find.text('Lifestyle'), findsOneWidget);
      expect(find.text('Commercial'), findsOneWidget);
      expect(find.text('Nature-Inspired'), findsOneWidget);
      expect(find.text('Plain'), findsOneWidget);

      // Tap 'Recommended' category chip
      await tester.tap(find.text('Recommended'));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Luxury Shoe Showcase'), findsOneWidget);

      // Tap 'Studio' category chip
      await tester.tap(find.text('Studio'));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Luxury Nude Curtain Studio'), findsOneWidget);

      // Tap 'Luxury Nude Curtain Studio' background
      await tester.tap(find.text('Luxury Nude Curtain Studio'));
      await tester.pump(const Duration(milliseconds: 100));

      // Tap Zoom In and Zoom Out
      await tester.tap(find.byIcon(Icons.zoom_in));
      await tester.pump(const Duration(milliseconds: 100));

      await tester.tap(find.byIcon(Icons.zoom_out));
      await tester.pump(const Duration(milliseconds: 100));

      // Tap Undo
      await tester.tap(find.byIcon(Icons.undo_rounded));
      await tester.pump(const Duration(milliseconds: 100));

      // Tap Reset
      await tester.tap(find.byIcon(Icons.refresh_rounded));
      await tester.pump(const Duration(milliseconds: 100));

      // Toggle Before / After view
      await tester.tap(find.text('Original'));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Edited'), findsOneWidget);

      await tester.tap(find.text('Edited'));
      await tester.pump(const Duration(milliseconds: 100));

      // Verify Apply to All button
      await tester.tap(find.text('Apply to All'));
      await tester.pump(const Duration(milliseconds: 100));

      // Verify Apply & Save button exists
      expect(find.text('Apply Background & Save'), findsOneWidget);

      // Clean up temp dir
      try {
        tempDir.deleteSync(recursive: true);
      } catch (_) {}
    });

    testWidgets('6. Pinch zoom gesture with high scale (> 2.0) does not crash the Slider', (WidgetTester tester) async {
      final tempDir = Directory.systemTemp.createTempSync('studio_test_zoom_');
      final dummyFile = File('${tempDir.path}/test_zoom.jpg');
      dummyFile.writeAsBytesSync([0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10, 0x4A, 0x46, 0x49, 0x46, 0x00, 0x01, 0x01, 0x00, 0x00, 0x01, 0x00, 0x01, 0x00, 0x00, 0xFF, 0xDB]);

      await tester.pumpWidget(
        MaterialApp(
          home: AIProductBackgroundStudioScreen(
            initialImagePath: dummyFile.path,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      // Simulate zoom in buttons past 2.0 to trigger scale > 2.0
      for (int i = 0; i < 15; i++) {
        await tester.tap(find.byIcon(Icons.zoom_in));
        await tester.pump(const Duration(milliseconds: 10));
      }

      // Verify Slider renders without throwing assertion error for value > 2.0
      expect(find.byType(Slider), findsOneWidget);

      try {
        tempDir.deleteSync(recursive: true);
      } catch (_) {}
    });
  });
}
