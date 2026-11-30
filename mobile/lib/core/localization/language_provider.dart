import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/tts_service.dart';
import 'app_translations.dart';

class AppLanguage {
  final String code;
  final String name;
  final String nativeName;
  final String speechLocale;
  final String ttsLocale;

  const AppLanguage({
    required this.code,
    required this.name,
    required this.nativeName,
    required this.speechLocale,
    required this.ttsLocale,
  });

  String get displayName => '$nativeName ($name)';
}

class LanguageProvider extends ChangeNotifier {
  static const _appDisplayPrefKey = 'app_display_language';
  static const _legacyPrefKey = 'app_language';
  static const _aiVoicePrefKey = 'ai_voice_language';

  String _langCode = 'en';
  String _aiVoiceLangCode = 'hi';

  static const Set<String> supportedCodes = {
    'en',
    'hi',
    'mr',
    'gu',
    'te',
    'ta',
    'pa',
  };

  /// The four core languages required for RACK V1
  static const List<String> coreLanguageCodes = ['en', 'hi', 'mr', 'gu'];

  static const List<AppLanguage> supportedLanguages = [
    AppLanguage(
      code: 'en',
      name: 'English',
      nativeName: 'English',
      speechLocale: 'en_IN',
      ttsLocale: 'en-IN',
    ),
    AppLanguage(
      code: 'hi',
      name: 'Hindi',
      nativeName: 'हिन्दी',
      speechLocale: 'hi_IN',
      ttsLocale: 'hi-IN',
    ),
    AppLanguage(
      code: 'mr',
      name: 'Marathi',
      nativeName: 'मराठी',
      speechLocale: 'mr_IN',
      ttsLocale: 'mr-IN',
    ),
    AppLanguage(
      code: 'gu',
      name: 'Gujarati',
      nativeName: 'ગુજરાતી',
      speechLocale: 'gu_IN',
      ttsLocale: 'gu-IN',
    ),
    AppLanguage(
      code: 'te',
      name: 'Telugu',
      nativeName: 'తెలుగు',
      speechLocale: 'te_IN',
      ttsLocale: 'te-IN',
    ),
    AppLanguage(
      code: 'ta',
      name: 'Tamil',
      nativeName: 'தமிழ்',
      speechLocale: 'ta_IN',
      ttsLocale: 'ta-IN',
    ),
    AppLanguage(
      code: 'pa',
      name: 'Punjabi',
      nativeName: 'ਪੰਜਾਬੀ',
      speechLocale: 'pa_IN',
      ttsLocale: 'pa-IN',
    ),
  ];

  /// Core 4 languages prominently used in RACK V1
  List<AppLanguage> get coreLanguages => supportedLanguages
      .where((l) => coreLanguageCodes.contains(l.code))
      .toList();

  /// App Display Language code (e.g. 'en', 'hi', 'mr', 'gu')
  String get langCode => _langCode;
  String get appLangCode => _langCode;

  /// Independent AI Voice Language code (e.g. 'hi', 'gu', 'mr', 'en')
  String get aiVoiceLangCode => _aiVoiceLangCode;

  AppLanguage get currentLanguage => supportedLanguages.firstWhere(
        (l) => l.code == _langCode,
        orElse: () => supportedLanguages.first,
      );

  AppLanguage get currentAiVoiceLanguage => supportedLanguages.firstWhere(
        (l) => l.code == _aiVoiceLangCode,
        orElse: () => supportedLanguages[1], // default Hindi
      );

  /// Translates a key using the active App Display Language
  String t(String key) => AppTranslations.t(_langCode, key);

  /// Translates a key using the independent AI Assistant Voice Language
  String tVoice(String key) => AppTranslations.t(_aiVoiceLangCode, key);

  /// Returns language-appropriate TTS guidance text matching the active AI Voice Language
  String getTtsGuidance(String key) {
    // 1. Try canonical key in active AI Voice Language
    final text = tVoice(key);
    if (text.isNotEmpty && text != key) {
      return text;
    }
    // 2. Fallback to legacy key naming if canonical is not found
    final suffix = _aiVoiceLangCode == 'en' ? 'En' : 'Hi';
    final legacy = tVoice('$key$suffix');
    if (legacy.isNotEmpty && legacy != '$key$suffix') {
      return legacy;
    }
    return t(key);
  }

  LanguageProvider() {
    _loadSaved();
  }

  Future<void> _loadSaved() async {
    final prefs = await SharedPreferences.getInstance();
    // 1. Load display language
    final savedDisplay = prefs.getString(_appDisplayPrefKey) ??
        prefs.getString(_legacyPrefKey);
    if (savedDisplay != null && supportedCodes.contains(savedDisplay)) {
      _langCode = savedDisplay;
    }

    // 2. Load AI voice language
    final savedVoice = prefs.getString(_aiVoicePrefKey);
    if (savedVoice != null && supportedCodes.contains(savedVoice)) {
      _aiVoiceLangCode = savedVoice;
    } else {
      // Default to Hindi if not set, or English if app is in English
      _aiVoiceLangCode = _langCode == 'hi' ? 'hi' : 'en';
    }

    // Immediately synchronize TTS engine with the active AI Voice Language
    try {
      await TtsService().setVoiceLanguage(_aiVoiceLangCode);
    } catch (_) {}

    notifyListeners();
  }

  /// Changes the App Display Language. Updates the UI immediately and persists.
  /// Must NOT change the AI Assistant Voice Language.
  Future<void> setAppLanguage(String code) async {
    if (!supportedCodes.contains(code)) return;
    if (_langCode == code) return;
    _langCode = code;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_appDisplayPrefKey, code);
    await prefs.setString(_legacyPrefKey, code);
  }

  /// Backward-compatible alias for setAppLanguage
  Future<void> setLanguage(String code) => setAppLanguage(code);

  /// Changes the AI Assistant Voice Language INDEPENDENTLY.
  /// Must NOT change the App Display Language. Persists across sessions.
  /// Immediately configures the TTS engine and stops any active speech.
  Future<void> setAiVoiceLanguage(String code) async {
    if (!supportedCodes.contains(code)) return;
    if (_aiVoiceLangCode == code) return;
    _aiVoiceLangCode = code;

    // 1. Stop any active speech immediately
    try {
      await TtsService().stop();
    } catch (_) {}

    // 2. Configure TTS service immediately for the new language
    try {
      await TtsService().setVoiceLanguage(code);
    } catch (_) {}

    // 3. Notify all listeners
    notifyListeners();

    // 4. Persist preference
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_aiVoicePrefKey, code);
  }

  /// Helper to get saved AI voice language statically
  static Future<String> getSavedAiVoiceLanguage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_aiVoicePrefKey) ?? 'hi';
    } catch (_) {
      return 'hi';
    }
  }

  static LanguageProvider of(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<_LanguageInherited>()!.data;
  }
}

class _LanguageInherited extends InheritedNotifier {
  final LanguageProvider data;
  const _LanguageInherited({required this.data, required super.child})
      : super(notifier: data);

  @override
  bool updateShouldNotify(_LanguageInherited old) => data != old.data;
}

class LanguageScope extends StatelessWidget {
  final LanguageProvider provider;
  final Widget child;
  const LanguageScope({super.key, required this.provider, required this.child});

  @override
  Widget build(BuildContext context) {
    return _LanguageInherited(data: provider, child: child);
  }
}
