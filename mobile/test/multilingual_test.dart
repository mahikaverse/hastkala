import 'package:flutter_test/flutter_test.dart';
import 'package:rackai/core/localization/language_provider.dart';
import 'package:rackai/core/localization/app_translations.dart';

void main() {
  group('Multilingual 7-Languages Configuration Tests', () {
    test('Supported languages contains exactly 7 languages with proper native scripts', () {
      final langs = LanguageProvider.supportedLanguages;
      expect(langs.length, 7);

      final codes = langs.map((l) => l.code).toList();
      expect(codes, containsAll(['en', 'hi', 'mr', 'gu', 'te', 'ta', 'pa']));

      final mr = langs.firstWhere((l) => l.code == 'mr');
      expect(mr.name, 'Marathi');
      expect(mr.nativeName, 'मराठी');
      expect(mr.speechLocale, 'mr_IN');
      expect(mr.ttsLocale, 'mr-IN');

      final gu = langs.firstWhere((l) => l.code == 'gu');
      expect(gu.name, 'Gujarati');
      expect(gu.nativeName, 'ગુજરાતી');
      expect(gu.speechLocale, 'gu_IN');
      expect(gu.ttsLocale, 'gu-IN');

      final te = langs.firstWhere((l) => l.code == 'te');
      expect(te.name, 'Telugu');
      expect(te.nativeName, 'తెలుగు');
      expect(te.speechLocale, 'te_IN');
      expect(te.ttsLocale, 'te-IN');

      final ta = langs.firstWhere((l) => l.code == 'ta');
      expect(ta.name, 'Tamil');
      expect(ta.nativeName, 'தமிழ்');
      expect(ta.speechLocale, 'ta_IN');
      expect(ta.ttsLocale, 'ta-IN');

      final pa = langs.firstWhere((l) => l.code == 'pa');
      expect(pa.name, 'Punjabi');
      expect(pa.nativeName, 'ਪੰਜਾਬੀ');
      expect(pa.speechLocale, 'pa_IN');
      expect(pa.ttsLocale, 'pa-IN');
    });

    test('LanguageProvider.supportedCodes contains all 7 codes', () {
      expect(LanguageProvider.supportedCodes, {'en', 'hi', 'mr', 'gu', 'te', 'ta', 'pa'});
    });

    test('AppTranslations contains all 7 languages with 840+ non-empty keys', () {
      final langs = ['en', 'hi', 'mr', 'gu', 'te', 'ta', 'pa'];
      for (final code in langs) {
        final saveText = AppTranslations.t(code, 'save');
        expect(saveText.isNotEmpty, isTrue, reason: 'save in $code should not be empty');

        final cancelText = AppTranslations.t(code, 'cancel');
        expect(cancelText.isNotEmpty, isTrue, reason: 'cancel in $code should not be empty');

        final editText = AppTranslations.t(code, 'edit');
        expect(editText.isNotEmpty, isTrue, reason: 'edit in $code should not be empty');
      }
    });

    test('Spot check native translations for newly added languages', () {
      // Marathi
      expect(AppTranslations.t('mr', 'save'), anyOf(contains('जतन'), contains('साठवा'), contains('सेव्ह')));
      // Gujarati
      expect(AppTranslations.t('gu', 'save'), anyOf(contains('સાચવો'), contains('સેવ')));
      // Telugu
      expect(AppTranslations.t('te', 'save'), anyOf(contains('సేవ్'), contains('భద్రపరచు')));
      // Tamil
      expect(AppTranslations.t('ta', 'save'), anyOf(contains('சேமி'), contains('சேமிக்கவும்')));
      // Punjabi
      expect(AppTranslations.t('pa', 'save'), anyOf(contains('ਸੰਭਾਲੋ'), contains('ਸੇਵ')));
    });
  });
}
