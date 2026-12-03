import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:hastkala/core/localization/language_provider.dart';
import 'package:hastkala/features/products/models/product_draft.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('LanguageProvider - Same as App Language & Independent AI Voice', () {
    test('defaults to Same as App Language (true)', () async {
      SharedPreferences.setMockInitialValues({});
      final provider = LanguageProvider();
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(provider.aiVoiceSameAsApp, isTrue);
      expect(provider.appLangCode, 'en');
      expect(provider.aiVoiceLangCode, 'en');
    });

    test('AI voice follows App Display Language when Same as App Language is enabled', () async {
      SharedPreferences.setMockInitialValues({});
      final provider = LanguageProvider();
      await Future<void>.delayed(const Duration(milliseconds: 50));

      await provider.setAppLanguage('gu');
      expect(provider.appLangCode, 'gu');
      expect(provider.aiVoiceSameAsApp, isTrue);
      expect(provider.aiVoiceLangCode, 'gu');
      expect(provider.getTtsGuidance('step1TtsGuidance'), contains('પ્રોડક્ટ'));
    });

    test('App = Gujarati and AI Voice = Hindi keeps UI Gujarati and TTS Hindi', () async {
      SharedPreferences.setMockInitialValues({});
      final provider = LanguageProvider();
      await Future<void>.delayed(const Duration(milliseconds: 50));

      await provider.setAppLanguage('gu');
      await provider.setAiVoiceLanguage('hi');

      expect(provider.aiVoiceSameAsApp, isFalse);
      expect(provider.appLangCode, 'gu');
      expect(provider.aiVoiceLangCode, 'hi');

      // UI uses Gujarati
      expect(provider.t('sameAsAppLanguage'), 'એપ ભાષા મુજબ');
      // TTS guidance strictly uses Hindi
      expect(provider.getTtsGuidance('step1TtsGuidance'), contains('प्रोडक्ट'));
      expect(provider.getTtsGuidance('readyToPublishTtsGuidance'), contains('प्रोडक्ट'));

      // Verify persistence
      final reloaded = LanguageProvider();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(reloaded.aiVoiceSameAsApp, isFalse);
      expect(reloaded.appLangCode, 'gu');
      expect(reloaded.aiVoiceLangCode, 'hi');
    });
  });

  group('ProductDraft - Handmade & Ready-made Workflow', () {
    test('setProductType switches cleanly between Handmade and Ready-made', () {
      final draft = ProductDraft(
        productType: 'Handmade',
        category: 'Jewellery',
        craft: 'Kundan',
        craftStory: 'Family craft',
        makingTime: '3 days',
        makingProcess: 'Hand-set stones',
        productionCapacity: '10 per week',
      );
      expect(draft.isHandmade, isTrue);
      expect(draft.isReadyMade, isFalse);

      draft.setProductType('Ready-made');
      expect(draft.isHandmade, isFalse);
      expect(draft.isReadyMade, isTrue);
      expect(draft.craft, isNull);
      expect(draft.craftStory, isNull);
      expect(draft.makingTime, isNull);
      expect(draft.makingProcess, isNull);
      expect(draft.productionCapacity, isNull);

      draft.brand = 'Zaveri';
      draft.supplierDetails = 'Jaipur Wholesale';
      draft.minOrderQuantity = 5;
      draft.reorderAvailable = true;

      draft.setProductType('Handmade');
      expect(draft.isHandmade, isTrue);
      expect(draft.brand, isNull);
      expect(draft.supplierDetails, isNull);
      expect(draft.minOrderQuantity, isNull);
      expect(draft.reorderAvailable, isNull);
    });

    test('categorySpecs stores category-specific attributes', () {
      final draft = ProductDraft(category: 'Footwear', productType: 'Ready-made');
      draft.categorySpecs['shoe_type'] = 'Mojari';
      draft.categorySpecs['sole_type'] = 'Leather';
      expect(draft.categorySpecs['shoe_type'], 'Mojari');
      expect(draft.categorySpecs['sole_type'], 'Leather');
    });
  });
}
