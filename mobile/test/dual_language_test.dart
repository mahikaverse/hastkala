import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rackai/core/localization/language_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Dual Independent Language System Tests', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('Initializes with default English display and Hindi/English voice', () async {
      final provider = LanguageProvider();
      await Future<void>.delayed(const Duration(milliseconds: 10));

      expect(provider.appLangCode, 'en');
      expect(provider.langCode, 'en');
      expect(provider.currentLanguage.code, 'en');
      expect(LanguageProvider.coreLanguageCodes, ['en', 'hi', 'mr', 'gu']);
    });

    test('App Display Language and AI Voice Language are 100% independent', () async {
      final provider = LanguageProvider();
      await Future<void>.delayed(const Duration(milliseconds: 10));

      // Example scenario from requirements:
      // App Language: English, AI Voice Language: Gujarati
      await provider.setAppLanguage('en');
      await provider.setAiVoiceLanguage('gu');

      expect(provider.appLangCode, 'en');
      expect(provider.currentLanguage.name, 'English');
      expect(provider.aiVoiceLangCode, 'gu');
      expect(provider.currentAiVoiceLanguage.name, 'Gujarati');
      expect(provider.currentAiVoiceLanguage.nativeName, 'ગુજરાતી');

      // Now switch AI Voice Language to Marathi without changing display language
      await provider.setAiVoiceLanguage('mr');
      expect(provider.appLangCode, 'en');
      expect(provider.aiVoiceLangCode, 'mr');
      expect(provider.currentAiVoiceLanguage.name, 'Marathi');

      // Now switch App Display Language to Hindi without changing voice language
      await provider.setAppLanguage('hi');
      expect(provider.appLangCode, 'hi');
      expect(provider.currentLanguage.nativeName, 'हिन्दी');
      expect(provider.aiVoiceLangCode, 'mr'); // remains Marathi!
    });

    test('Both preferences persist independently in SharedPreferences', () async {
      final prefs = await SharedPreferences.getInstance();
      final provider = LanguageProvider();

      await provider.setAppLanguage('gu');
      await provider.setAiVoiceLanguage('mr');

      expect(prefs.getString('app_display_language'), 'gu');
      expect(prefs.getString('ai_voice_language'), 'mr');

      // Verify static getter reads AI voice language correctly
      final voiceLang = await LanguageProvider.getSavedAiVoiceLanguage();
      expect(voiceLang, 'mr');
    });

    test('All 4 core languages have speech and tts locales configured', () {
      final langs = LanguageProvider.supportedLanguages;

      final en = langs.firstWhere((l) => l.code == 'en');
      expect(en.speechLocale, 'en_IN');
      expect(en.ttsLocale, 'en-IN');

      final hi = langs.firstWhere((l) => l.code == 'hi');
      expect(hi.speechLocale, 'hi_IN');
      expect(hi.ttsLocale, 'hi-IN');

      final mr = langs.firstWhere((l) => l.code == 'mr');
      expect(mr.speechLocale, 'mr_IN');
      expect(mr.ttsLocale, 'mr-IN');

      final gu = langs.firstWhere((l) => l.code == 'gu');
      expect(gu.speechLocale, 'gu_IN');
      expect(gu.ttsLocale, 'gu-IN');
    });
  });
}
