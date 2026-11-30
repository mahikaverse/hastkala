import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rackai/core/localization/app_translations.dart';
import 'package:rackai/core/localization/language_provider.dart';
import 'package:rackai/core/services/catalogue_export_service.dart';
import 'package:rackai/core/services/fast_catalog_extractor.dart';
import 'package:rackai/features/products/models/product_draft.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('RACK V1 Verification Tests', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('1. ProductDraft has productType field and keeps stock separate from capacity', () {
      final draft = ProductDraft(
        productType: 'Handmade',
        productName: 'Terracotta Pot',
        quantity: 25,
        productionCapacity: '100 pieces per month',
      );

      expect(draft.productType, equals('Handmade'));
      expect(draft.quantity, equals(25));
      expect(draft.productionCapacity, equals('100 pieces per month'));

      // Switch to Ready-made
      draft.productType = 'Ready-made';
      expect(draft.productType, equals('Ready-made'));

      // Switch to Imported/Trading
      draft.productType = 'Imported/Trading';
      expect(draft.productType, equals('Imported/Trading'));

      // Stock remains strictly separate from production capacity
      expect(draft.quantity, isNot(equals(draft.productionCapacity)));
    });

    test('2. Dual Independent Language System persistence and translation', () async {
      SharedPreferences.setMockInitialValues({
        'app_display_language': 'en',
        'ai_voice_language': 'gu',
      });

      final provider = LanguageProvider();
      await Future.delayed(const Duration(milliseconds: 50));

      expect(provider.appLangCode, equals('en'));
      expect(provider.aiVoiceLangCode, equals('gu'));

      // Changing App Display language does NOT change AI voice language
      await provider.setAppLanguage('mr');
      expect(provider.appLangCode, equals('mr'));
      expect(provider.aiVoiceLangCode, equals('gu'));

      // Changing AI Voice language does NOT change App Display language
      await provider.setAiVoiceLanguage('hi');
      expect(provider.appLangCode, equals('mr'));
      expect(provider.aiVoiceLangCode, equals('hi'));

      // Test tVoice returns text according to aiVoiceLangCode
      final tVoiceText = provider.tVoice('welcome');
      expect(tVoiceText, isNotEmpty);
    });

    test('3. Core 4 languages supported: en, hi, mr, gu', () {
      final provider = LanguageProvider();
      final coreCodes = provider.coreLanguages.map((l) => l.code).toList();

      expect(coreCodes, containsAll(['en', 'hi', 'mr', 'gu']));
      expect(coreCodes.length, equals(4));
    });

    test('4. Product type dynamic guiding questions exist in all 4 core languages', () {
      final langs = ['en', 'hi', 'mr', 'gu'];
      final requiredKeys = [
        'selectProductType',
        'productTypeHandmade',
        'productTypeReadyMade',
        'productTypeImported',
        'step1HandmadeQ1',
        'step1HandmadeQ2',
        'step1HandmadeQ3',
        'step1HandmadeQ4',
        'step1ReadyMadeQ1',
        'step1ReadyMadeQ2',
        'step1ReadyMadeQ3',
        'step1ReadyMadeQ4',
        'step1ImportedQ1',
        'step1ImportedQ2',
        'step1ImportedQ3',
        'step1ImportedQ4',
        'step1TtsGuidanceReadyMade',
        'step1TtsGuidanceImported',
      ];

      for (final lang in langs) {
        for (final key in requiredKeys) {
          final translated = AppTranslations.t(lang, key);
          expect(
            translated,
            isNot(equals(key)),
            reason: 'Missing key "$key" in language "$lang"',
          );
          expect(translated.trim(), isNotEmpty);
        }
      }
    });

    test('5. FastCatalogExtractor extracts stock and capacity separately', () {
      const transcript =
          'Mere paas 15 piece ready stock hai aur har mahine 50 piece bana sakte hain. Ek piece mein 2 din lagte hain. Mitti ka bana hai aur lal rang hai.';

      final extracted = FastCatalogExtractor.extract(transcript);

      expect(extracted['quantity'], equals(15));
      expect(extracted['production_capacity'], contains('50'));
      expect(extracted['material'], equals('Clay'));
      expect(extracted['color'], equals('Red'));
      expect(extracted['making_time'], equals('2 days'));
    });

    test('6. CatalogueExportService generates valid CSV', () async {
      final sampleProducts = [
        {
          'id': 'p1',
          'title': 'Handcrafted Brass Lamp',
          'category': 'Metalwork',
          'material': 'Brass',
          'price': 1200,
          'stock': 10,
          'status': 'published',
        },
        {
          'id': 'p2',
          'title': 'Blue Pottery Vase',
          'category': 'Pottery',
          'material': 'Clay',
          'price': 850,
          'stock': 5,
          'status': 'draft',
        },
      ];

      final csvFile = await CatalogueExportService.generateCSV(
        sampleProducts,
        directory: Directory.systemTemp,
      );
      expect(csvFile.existsSync(), isTrue);

      final csvContent = await csvFile.readAsString();
      expect(csvContent, contains('Handcrafted Brass Lamp'));
      expect(csvContent, contains('Blue Pottery Vase'));
      expect(csvContent, contains('Metalwork'));
      expect(csvContent, contains('1200'));

      // Check UTF-8 BOM
      final bytes = await csvFile.readAsBytes();
      expect(bytes.length, greaterThan(3));
      expect(bytes[0], equals(0xEF));
      expect(bytes[1], equals(0xBB));
      expect(bytes[2], equals(0xBF));
    });

    test('7. CatalogueExportService generates valid Excel (.xlsx)', () async {
      final sampleProducts = [
        {
          'id': 'p1',
          'title': 'Chikankari Kurti',
          'category': 'Textiles',
          'material': 'Cotton',
          'price': 2500,
          'stock': 20,
          'status': 'published',
        },
      ];

      final excelFile = await CatalogueExportService.generateExcel(
        sampleProducts,
        directory: Directory.systemTemp,
      );
      expect(excelFile.existsSync(), isTrue);
      expect(excelFile.path.endsWith('.xlsx'), isTrue);
      expect(await excelFile.length(), greaterThan(100));
    });

    test('8. CatalogueExportService generates valid PDF (.pdf)', () async {
      final sampleProducts = [
        {
          'id': 'p1',
          'title': 'Wooden Spice Box',
          'category': 'Woodcraft',
          'material': 'Sheesham Wood',
          'price': 650,
          'stock': 8,
          'status': 'published',
        },
      ];

      final pdfFile = await CatalogueExportService.generatePDF(
        sampleProducts,
        directory: Directory.systemTemp,
      );
      expect(pdfFile.existsSync(), isTrue);
      expect(pdfFile.path.endsWith('.pdf'), isTrue);

      final bytes = await pdfFile.readAsBytes();
      // PDF files always begin with "%PDF-"
      final header = ascii.decode(bytes.sublist(0, 5));
      expect(header, equals('%PDF-'));
    });
  });
}
