import 'locales/en_translation.dart';
import 'locales/hi_translation.dart';
import 'locales/mr_translation.dart';
import 'locales/gu_translation.dart';
import 'locales/te_translation.dart';
import 'locales/ta_translation.dart';
import 'locales/pa_translation.dart';

class AppTranslations {
  AppTranslations._();

  static const Map<String, Map<String, String>> _strings = {
    'en': enTranslations,
    'hi': hiTranslations,
    'mr': mrTranslations,
    'gu': guTranslations,
    'te': teTranslations,
    'ta': taTranslations,
    'pa': paTranslations,
  };

  static String t(String langCode, String key) {
    return _strings[langCode]?[key] ?? _strings['en']?[key] ?? key;
  }
}
