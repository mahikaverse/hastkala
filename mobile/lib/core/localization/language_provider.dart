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
  static const _aiVoiceSameAsAppPrefKey = 'ai_voice_same_as_app';

  String _langCode = 'en';
  String _aiVoiceLangCode = 'en';
  bool _aiVoiceSameAsApp = true;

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

  /// Whether AI Assistant Voice Language automatically follows App Display Language (default: true)
  bool get aiVoiceSameAsApp => _aiVoiceSameAsApp;

  /// Effective AI Voice Language code (follows App Display Language when [aiVoiceSameAsApp] is true)
  String get aiVoiceLangCode => _aiVoiceSameAsApp ? _langCode : _aiVoiceLangCode;

  AppLanguage get currentLanguage => supportedLanguages.firstWhere(
        (l) => l.code == _langCode,
        orElse: () => supportedLanguages.first,
      );

  AppLanguage get currentAiVoiceLanguage => supportedLanguages.firstWhere(
        (l) => l.code == aiVoiceLangCode,
        orElse: () => supportedLanguages.first,
      );

  /// Translates a key using the active App Display Language
  String t(String key) => AppTranslations.t(_langCode, key);

  /// Translates a key using the effective AI Assistant Voice Language
  String tVoice(String key) => AppTranslations.t(aiVoiceLangCode, key);

  /// Returns language-appropriate TTS guidance text matching the effective AI Voice Language
  String getTtsGuidance(String key) {
    final effectiveVoice = aiVoiceLangCode;
    // 1. Try canonical key in effective AI Voice Language
    final text = AppTranslations.t(effectiveVoice, key);
    if (text.isNotEmpty && text != key) {
      return text;
    }
    // 2. Fallback to legacy key naming if canonical is not found
    final suffix = effectiveVoice == 'en' ? 'En' : 'Hi';
    final legacy = AppTranslations.t(effectiveVoice, '$key$suffix');
    if (legacy.isNotEmpty && legacy != '$key$suffix') {
      return legacy;
    }
    return AppTranslations.t('en', key);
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

    // 2. Load "Same as App Language" flag (default: true)
    _aiVoiceSameAsApp = prefs.getBool(_aiVoiceSameAsAppPrefKey) ?? true;

    // 3. Load independent AI voice language (used when _aiVoiceSameAsApp is false)
    final savedVoice = prefs.getString(_aiVoicePrefKey);
    if (savedVoice != null && supportedCodes.contains(savedVoice)) {
      _aiVoiceLangCode = savedVoice;
    } else {
      _aiVoiceLangCode = _langCode;
    }

    // Immediately synchronize TTS engine with the effective AI Voice Language
    try {
      await TtsService().setVoiceLanguage(aiVoiceLangCode);
    } catch (_) {}

    notifyListeners();
  }

  /// Changes the App Display Language. Updates the UI immediately and persists.
  /// Also synchronizes AI Voice Language to match the selected App Language.
  Future<void> setAppLanguage(String code) async {
    if (!supportedCodes.contains(code)) return;
    if (_langCode == code && _aiVoiceSameAsApp && _aiVoiceLangCode == code) return;
    _langCode = code;
    _aiVoiceSameAsApp = true;
    _aiVoiceLangCode = code;

    try {
      await TtsService().stop();
      await TtsService().setVoiceLanguage(code);
    } catch (_) {}

    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_appDisplayPrefKey, code);
    await prefs.setString(_legacyPrefKey, code);
    await prefs.setBool(_aiVoiceSameAsAppPrefKey, true);
    await prefs.setString(_aiVoicePrefKey, code);
  }

  /// Backward-compatible alias for setAppLanguage
  Future<void> setLanguage(String code) => setAppLanguage(code);

  /// Toggles whether AI Assistant Voice Language follows the App Display Language.
  Future<void> setAiVoiceSameAsApp(bool sameAsApp) async {
    if (_aiVoiceSameAsApp == sameAsApp) return;
    _aiVoiceSameAsApp = sameAsApp;

    if (!sameAsApp && !supportedCodes.contains(_aiVoiceLangCode)) {
      _aiVoiceLangCode = _langCode;
    }

    try {
      await TtsService().stop();
      await TtsService().setVoiceLanguage(aiVoiceLangCode);
    } catch (_) {}

    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_aiVoiceSameAsAppPrefKey, sameAsApp);
    if (!sameAsApp) {
      await prefs.setString(_aiVoicePrefKey, _aiVoiceLangCode);
    }
  }

  /// Changes the AI Assistant Voice Language INDEPENDENTLY and disables "Same as App Language".
  /// Must NOT change the App Display Language. Persists across sessions.
  /// Immediately configures the TTS engine and stops any active speech.
  Future<void> setAiVoiceLanguage(String code) async {
    if (!supportedCodes.contains(code)) return;
    if (!_aiVoiceSameAsApp && _aiVoiceLangCode == code) return;
    _aiVoiceSameAsApp = false;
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

    // 4. Persist preferences
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_aiVoiceSameAsAppPrefKey, false);
    await prefs.setString(_aiVoicePrefKey, code);
  }

  /// Helper to get saved AI voice language statically
  static Future<String> getSavedAiVoiceLanguage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final sameAsApp = prefs.getBool(_aiVoiceSameAsAppPrefKey) ?? true;
      if (sameAsApp) {
        return prefs.getString(_appDisplayPrefKey) ??
            prefs.getString(_legacyPrefKey) ??
            'en';
      }
      return prefs.getString(_aiVoicePrefKey) ??
          prefs.getString(_appDisplayPrefKey) ??
          'en';
    } catch (_) {
      return 'en';
    }
  }

  static LanguageProvider of(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<_LanguageInherited>()!.data;
  }

  static LanguageProvider? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<_LanguageInherited>()?.data;
  }
}

class _LanguageInherited extends InheritedNotifier {
  final LanguageProvider data;
  const _LanguageInherited({required this.data, required super.child})
      : super(notifier: data);

  @override
  bool updateShouldNotify(_LanguageInherited old) => true;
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
