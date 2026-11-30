import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rackai/core/localization/language_provider.dart';
import 'package:rackai/core/localization/app_translations.dart';
import 'package:rackai/core/services/tts_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('RACK V1 Centralized TTS & AI Voice Language Tests', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('1. Core language to TTS locale mapping matches specification', () {
      expect(TtsService.defaultLocales['en'], 'en-IN');
      expect(TtsService.defaultLocales['hi'], 'hi-IN');
      expect(TtsService.defaultLocales['mr'], 'mr-IN');
      expect(TtsService.defaultLocales['gu'], 'gu-IN');
      expect(TtsService.defaultLocales['pa'], 'pa-IN');
      expect(TtsService.defaultLocales['ta'], 'ta-IN');
      expect(TtsService.defaultLocales['te'], 'te-IN');

      final langs = LanguageProvider.supportedLanguages;
      expect(langs.firstWhere((l) => l.code == 'en').ttsLocale, 'en-IN');
      expect(langs.firstWhere((l) => l.code == 'hi').ttsLocale, 'hi-IN');
      expect(langs.firstWhere((l) => l.code == 'mr').ttsLocale, 'mr-IN');
      expect(langs.firstWhere((l) => l.code == 'gu').ttsLocale, 'gu-IN');
    });

    test('2. Fallback chains for Marathi and Gujarati do not silently fall back to English', () {
      final mrFallbacks = TtsService.fallbackLocales['mr'];
      expect(mrFallbacks, isNotNull);
      expect(mrFallbacks, contains('hi-IN'));
      // Marathi fallback prioritizes Indic language (Hindi)
      expect(mrFallbacks!.contains('hi-IN'), true);
      expect(mrFallbacks.contains('en-US'), false);

      final guFallbacks = TtsService.fallbackLocales['gu'];
      expect(guFallbacks, isNotNull);
      expect(guFallbacks, contains('hi-IN'));
      // Gujarati fallback prioritizes Indic language (Hindi)
      expect(guFallbacks!.contains('hi-IN'), true);
      expect(guFallbacks.contains('en-US'), false);
    });

    test('3. getTtsGuidance returns text based on AI Assistant Voice Language, NOT App Display Language', () async {
      final provider = LanguageProvider();
      await Future<void>.delayed(const Duration(milliseconds: 10));

      // Set App Display Language = English, AI Voice Language = Hindi
      await provider.setAppLanguage('en');
      await provider.setAiVoiceLanguage('hi');

      expect(provider.appLangCode, 'en');
      expect(provider.aiVoiceLangCode, 'hi');

      // The UI text should be English
      expect(provider.t('save'), 'Save');

      // The spoken TTS guidance must be Hindi
      final hindiGuidance = provider.getTtsGuidance('cameraTtsGuidance');
      expect(hindiGuidance, contains('तस्वीर'));

      // Now switch AI Voice Language to Marathi while keeping App Display Language English
      await provider.setAiVoiceLanguage('mr');
      expect(provider.appLangCode, 'en');
      expect(provider.aiVoiceLangCode, 'mr');

      final marathiGuidance = provider.getTtsGuidance('cameraTtsGuidance');
      expect(marathiGuidance, contains('कलाकृतीची'));
      expect(marathiGuidance, isNot(equals(hindiGuidance)));

      // Now switch AI Voice Language to Gujarati while keeping App Display Language English
      await provider.setAiVoiceLanguage('gu');
      expect(provider.appLangCode, 'en');
      expect(provider.aiVoiceLangCode, 'gu');

      final gujaratiGuidance = provider.getTtsGuidance('cameraTtsGuidance');
      expect(gujaratiGuidance, contains('ફોટો'));
      expect(gujaratiGuidance, isNot(equals(marathiGuidance)));
      expect(gujaratiGuidance, isNot(equals(hindiGuidance)));
    });

    test('4. All guidance keys are present in all 4 core languages', () {
      final keys = [
        'cameraTtsGuidance',
        'enhancerTtsGuidance',
        'step1TtsGuidance',
        'step1TtsGuidanceReadyMade',
        'step1TtsGuidanceImported',
        'step2TtsGuidance',
        'step3TtsGuidance',
        'setPriceTtsGuidance',
        'priceAssistantTtsGuidance',
        'readyToPublishTtsGuidance',
      ];

      for (final lang in ['en', 'hi', 'mr', 'gu']) {
        for (final key in keys) {
          final text = AppTranslations.t(lang, key);
          expect(text.isNotEmpty, true, reason: 'Key $key must not be empty in $lang');
          expect(text, isNot(equals(key)), reason: 'Key $key must be translated in $lang');
        }
      }
    });

    test('5. Product type guidance returns distinct instructions in the voice language', () async {
      final provider = LanguageProvider();
      await Future<void>.delayed(const Duration(milliseconds: 10));

      await provider.setAiVoiceLanguage('hi');

      final handmade = provider.getTtsGuidance('step1TtsGuidance');
      final readyMade = provider.getTtsGuidance('step1TtsGuidanceReadyMade');
      final imported = provider.getTtsGuidance('step1TtsGuidanceImported');

      expect(handmade.isNotEmpty, true);
      expect(readyMade.isNotEmpty, true);
      expect(imported.isNotEmpty, true);

      // Verify they are distinct product guidance strings
      expect(handmade != readyMade, true);
      expect(handmade != imported, true);
      expect(readyMade != imported, true);
    });

    test('6. Dynamic language switching updates TtsService instance', () async {
      final provider = LanguageProvider();
      await Future<void>.delayed(const Duration(milliseconds: 10));

      await provider.setAiVoiceLanguage('gu');
      expect(TtsService().currentLanguage, 'gu');

      await provider.setAiVoiceLanguage('mr');
      expect(TtsService().currentLanguage, 'mr');

      await provider.setAiVoiceLanguage('en');
      expect(TtsService().currentLanguage, 'en');
    });

    test('7. App Display Language change never changes AI Voice Language or TtsService', () async {
      final provider = LanguageProvider();
      await Future<void>.delayed(const Duration(milliseconds: 10));

      await provider.setAiVoiceLanguage('mr');
      expect(provider.aiVoiceLangCode, 'mr');
      expect(TtsService().currentLanguage, 'mr');

      // Change display language to Gujarati
      await provider.setAppLanguage('gu');
      expect(provider.appLangCode, 'gu');
      // AI voice language remains Marathi
      expect(provider.aiVoiceLangCode, 'mr');
      expect(TtsService().currentLanguage, 'mr');

      // Change display language to English
      await provider.setAppLanguage('en');
      expect(provider.appLangCode, 'en');
      expect(provider.aiVoiceLangCode, 'mr');
      expect(TtsService().currentLanguage, 'mr');
    });
  });
}
