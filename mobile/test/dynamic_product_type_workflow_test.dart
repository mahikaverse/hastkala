import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rackai/core/localization/language_provider.dart';
import 'package:rackai/core/services/data_service.dart';
import 'package:rackai/core/widgets/catalogue_step_header.dart';
import 'package:rackai/features/products/models/product_draft.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Dynamic Product-Type Catalogue Workflow Tests', () {
    test('ProductDraft maintains productType and dynamic getters', () {
      final handmade = ProductDraft(productType: 'Handmade / Self-made');
      expect(handmade.isHandmade, isTrue);
      expect(handmade.isReadyMade, isFalse);
      expect(handmade.isImported, isFalse);

      final readyMade = ProductDraft(productType: 'Ready-made / Reselling');
      expect(readyMade.isHandmade, isFalse);
      expect(readyMade.isReadyMade, isTrue);
      expect(readyMade.isImported, isFalse);

      final imported = ProductDraft(productType: 'Imported / Trading');
      expect(imported.isHandmade, isFalse);
      expect(imported.isReadyMade, isFalse);
      expect(imported.isImported, isTrue);
    });

    test('ProductDraft preserves common fields and cleans type-specific fields on type switch', () {
      final draft = ProductDraft(
        productName: 'Silk Fabric Item',
        category: 'Textiles',
        price: 1200,
        quantity: 15,
        productType: 'Handmade / Self-made',
        craft: 'Hand Block Printing',
        material: 'Raw Silk',
        makingTime: '3 days',
        productionCapacity: '50 units/month',
      );

      expect(draft.isHandmade, isTrue);
      expect(draft.craft, 'Hand Block Printing');
      expect(draft.productionCapacity, '50 units/month');

      // Switch to Ready-made
      draft.setProductType('Ready-made / Reselling');
      expect(draft.isReadyMade, isTrue);
      // Common fields preserved:
      expect(draft.productName, 'Silk Fabric Item');
      expect(draft.category, 'Textiles');
      expect(draft.price, 1200);
      expect(draft.quantity, 15);
      // Handmade specific fields cleared:
      expect(draft.craft, isNull);
      expect(draft.makingTime, isNull);
      expect(draft.productionCapacity, isNull);

      // Populate Ready-made specific fields
      draft.brand = 'Urban Silk';
      draft.supplierDetails = 'Surat Wholesale Hub';
      draft.minOrderQuantity = 5;
      draft.restockingTime = '2 weeks';
      draft.reorderAvailable = true;

      // Switch to Imported
      draft.setProductType('Imported / Trading');
      expect(draft.isImported, isTrue);
      expect(draft.productName, 'Silk Fabric Item');
      expect(draft.brand, isNull);
      expect(draft.supplierDetails, isNull);

      // Populate Imported specific fields
      draft.countryOfOrigin = 'Vietnam';
      draft.sourcingLocation = 'Ho Chi Minh City';
      draft.productGrade = 'Grade A+';
      draft.warehouseLocation = 'Mumbai Port CFS';
      draft.leadTime = '25-30 days';
      draft.bulkAvailable = true;

      expect(draft.countryOfOrigin, 'Vietnam');
      expect(draft.warehouseLocation, 'Mumbai Port CFS');
      expect(draft.leadTime, '25-30 days');
    });

    test('Story is completely optional and is never auto-invented when omitted', () {
      final draft = ProductDraft(
        productName: 'Cotton T-Shirt',
        productType: 'Ready-made / Reselling',
        brand: 'Daily Basics',
        quantity: 100,
        price: 499,
      );

      // craftStory should remain null or empty
      expect(draft.craftStory, isNull);
      expect(draft.craftStory?.isNotEmpty ?? false, isFalse);

      final copy = draft.copyWith(quantity: 120);
      expect(copy.craftStory, isNull);
    });

    test('Synchronized AI Voice Language Selector updates LanguageProvider globally', () async {
      final provider = LanguageProvider();
      await Future<void>.delayed(const Duration(milliseconds: 10));

      await provider.setAppLanguage('en');
      expect(provider.appLangCode, 'en');

      // Change voice language from catalogue workflow
      await provider.setAiVoiceLanguage('hi');
      expect(provider.aiVoiceLangCode, 'hi');
      expect(provider.currentAiVoiceLanguage.nativeName, 'हिन्दी');
      // App display language remains English
      expect(provider.appLangCode, 'en');

      // Change to Marathi
      await provider.setAiVoiceLanguage('mr');
      expect(provider.aiVoiceLangCode, 'mr');
      expect(provider.currentAiVoiceLanguage.nativeName, 'मराठी');

      // Change to Gujarati
      await provider.setAiVoiceLanguage('gu');
      expect(provider.aiVoiceLangCode, 'gu');
      expect(provider.currentAiVoiceLanguage.nativeName, 'ગુજરાતી');

      // Saved preference should be 'gu'
      final savedVoiceLang = await LanguageProvider.getSavedAiVoiceLanguage();
      expect(savedVoiceLang, 'gu');
    });

    test('DataService publishes different product types with appropriate tags and metadata', () async {
      final data = DataService();
      await data.init();

      // 1. Handmade product
      final handmadeDraft = ProductDraft(
        productName: 'Channapatna Wooden Toy',
        category: 'Toys',
        productType: 'Handmade / Self-made',
        craft: 'Lacquerware',
        material: 'Ivory Wood',
        price: 450,
        quantity: 30,
        craftStory: 'Traditional Channapatna artisan hand-turned toy.',
      );
      final publishedHandmade = await data.publishProductDraft(handmadeDraft);
      expect(publishedHandmade.name, 'Channapatna Wooden Toy');
      expect(publishedHandmade.stockQuantity, 30);
      expect(publishedHandmade.tags, contains('Handmade / Self-made'));

      // 2. Ready-made product (no craft story)
      final readyMadeDraft = ProductDraft(
        productName: 'Oversized Cotton Hoodie',
        category: 'Apparel',
        productType: 'Ready-made / Reselling',
        brand: 'StreetWear Co',
        supplierDetails: 'Tirupur Garments',
        price: 999,
        quantity: 150,
        minOrderQuantity: 10,
      );
      final publishedReadyMade = await data.publishProductDraft(readyMadeDraft);
      expect(publishedReadyMade.name, 'Oversized Cotton Hoodie');
      expect(publishedReadyMade.stockQuantity, 150);
      expect(publishedReadyMade.tags, contains('Ready-made / Reselling'));

      // 3. Imported product (no craft story)
      final importedDraft = ProductDraft(
        productName: 'Ceramic Pour-Over Coffee Dripper',
        category: 'Kitchenware',
        productType: 'Imported / Trading',
        countryOfOrigin: 'Japan',
        warehouseLocation: 'Bhiwandi Hub',
        price: 1850,
        quantity: 50,
        minOrderQuantity: 5,
        leadTime: '15 days',
      );
      final publishedImported = await data.publishProductDraft(importedDraft);
      expect(publishedImported.name, 'Ceramic Pour-Over Coffee Dripper');
      expect(publishedImported.stockQuantity, 50);
      expect(publishedImported.tags, contains('Imported / Trading'));
    });

    testWidgets('CatalogueStepHeader renders all 5 steps and AI voice language button', (WidgetTester tester) async {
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
          child: const MaterialApp(
            home: Scaffold(
              body: CatalogueStepHeader(
                currentStep: 2,
              ),
            ),
          ),
        ),
      );

      // Verify step indicators: Details, Quantity, Story, Price, Preview
      expect(find.byType(CatalogueStepHeader), findsOneWidget);
      expect(find.text('Details'), findsOneWidget);
      expect(find.text('Quantity'), findsOneWidget);
      expect(find.text('Story'), findsOneWidget);
      expect(find.text('Price'), findsOneWidget);
      expect(find.text('Preview'), findsOneWidget);

      // Verify AI Voice Language selector pill exists
      expect(find.byIcon(Icons.record_voice_over_rounded), findsOneWidget);
    });
  });
}
