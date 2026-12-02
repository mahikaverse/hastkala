import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

enum TtsState { idle, speaking, paused }

class TtsService {
  static final TtsService _instance = TtsService._internal();
  factory TtsService() => _instance;
  TtsService._internal();

  /// Global mute notifier: default is false (sound ON / unmuted).
  static final ValueNotifier<bool> isMutedNotifier = ValueNotifier<bool>(false);

  final FlutterTts _tts = FlutterTts();
  TtsState _state = TtsState.idle;
  bool _isInitialized = false;

  String _currentText = '';
  String _currentLanguage = 'en';
  String _currentLocale = 'en-IN';

  TtsState get state => _state;
  bool get isSpeaking => _state == TtsState.speaking;
  bool get isPaused => _state == TtsState.paused;
  bool get isIdle => _state == TtsState.idle;
  bool get isMuted => isMutedNotifier.value;
  String get currentLanguage => _currentLanguage;
  String get currentLocale => _currentLocale;

  /// Default locale mapping for all supported languages
  static const Map<String, String> defaultLocales = {
    'en': 'en-IN',
    'hi': 'hi-IN',
    'mr': 'mr-IN',
    'gu': 'gu-IN',
    'te': 'te-IN',
    'ta': 'ta-IN',
    'pa': 'pa-IN',
  };

  /// Fallback locale search priority list per language
  static const Map<String, List<String>> fallbackLocales = {
    'en': ['en-IN', 'en_IN', 'en-GB', 'en_GB', 'en-US', 'en_US', 'en'],
    'hi': ['hi-IN', 'hi_IN', 'hi'],
    'mr': ['mr-IN', 'mr_IN', 'mr', 'hi-IN', 'hi'],
    'gu': ['gu-IN', 'gu_IN', 'gu', 'hi-IN', 'hi'],
    'te': ['te-IN', 'te_IN', 'te', 'hi-IN', 'hi'],
    'ta': ['ta-IN', 'ta_IN', 'ta', 'hi-IN', 'hi'],
    'pa': ['pa-IN', 'pa_IN', 'pa', 'hi-IN', 'hi'],
  };

  void toggleMute() {
    isMutedNotifier.value = !isMutedNotifier.value;
    debugPrint('[TTS] Mute toggled: isMuted=${isMutedNotifier.value}');
    if (isMutedNotifier.value) {
      stop();
    }
  }

  void mute() {
    if (!isMutedNotifier.value) {
      isMutedNotifier.value = true;
      stop();
    }
  }

  void unmute() {
    isMutedNotifier.value = false;
  }

  void Function()? onStateChanged;

  Future<void> initialize() async {
    if (_isInitialized) return;
    _isInitialized = true;

    await _tts.setVolume(1.0);
    await _tts.setPitch(1.0);
    await _tts.setSpeechRate(0.5);
    await _tts.awaitSpeakCompletion(true);

    _tts.setStartHandler(() {
      if (_state != TtsState.paused) {
        _state = TtsState.speaking;
        debugPrint('[TTS] Speaking started');
      }
      onStateChanged?.call();
    });

    _tts.setCompletionHandler(() {
      _state = TtsState.idle;
      debugPrint('[TTS] Speaking completed');
      onStateChanged?.call();
    });

    _tts.setPauseHandler(() {
      _state = TtsState.paused;
      debugPrint('[TTS] Paused');
      onStateChanged?.call();
    });

    _tts.setContinueHandler(() {
      _state = TtsState.speaking;
      debugPrint('[TTS] Continued');
      onStateChanged?.call();
    });

    _tts.setErrorHandler((msg) {
      _state = TtsState.idle;
      debugPrint('[TTS] Error: $msg');
      onStateChanged?.call();
    });

    debugPrint('[TTS] Initialized with speechRate=0.5, volume=1.0, pitch=1.0');
  }

  Future<String> resolveSupportedLocale(String langCode) async {
    final fallbacks = fallbackLocales[langCode] ?? [defaultLocales[langCode] ?? 'en-IN'];
    try {
      final dynamic langs = await _tts.getLanguages;
      if (langs is List && langs.isNotEmpty) {
        final engineLangs = langs.map((l) => l.toString().replaceAll('_', '-').toLowerCase()).toSet();
        for (final candidate in fallbacks) {
          final normalized = candidate.replaceAll('_', '-').toLowerCase();
          final base = candidate.split(RegExp(r'[-_]')).first.toLowerCase();
          if (engineLangs.contains(normalized) || engineLangs.contains(base)) {
            return candidate;
          }
        }
      }
    } catch (e) {
      debugPrint('[TTS] Could not query engine languages: $e');
    }
    return defaultLocales[langCode] ?? 'en-IN';
  }

  Future<void> setVoiceLanguage(String langCode) async {
    _currentLanguage = langCode;
    final resolvedLocale = await resolveSupportedLocale(langCode);
    _currentLocale = resolvedLocale;

    try {
      await _tts.setLanguage(resolvedLocale);
    } catch (_) {
      try {
        await _tts.setLanguage(resolvedLocale.replaceAll('-', '_'));
      } catch (_) {}
    }

    try {
      final dynamic voices = await _tts.getVoices;
      if (voices is List && voices.isNotEmpty) {
        final targetNorm = resolvedLocale.replaceAll('_', '-').toLowerCase();
        final base = langCode.toLowerCase();
        Map? exactMatch;
        Map? baseMatch;
        for (final v in voices) {
          if (v is Map) {
            final voiceLocale = (v['locale'] ?? '').toString().replaceAll('_', '-').toLowerCase();
            if (voiceLocale == targetNorm && exactMatch == null) {
              exactMatch = v;
            } else if ((voiceLocale.startsWith('$base-') || voiceLocale == base) && baseMatch == null) {
              baseMatch = v;
            }
          }
        }
        final chosen = exactMatch ?? baseMatch;
        if (chosen != null && chosen['name'] != null) {
          await _tts.setVoice({
            "name": chosen['name'].toString(),
            "locale": chosen['locale'].toString(),
          });
          debugPrint('[TTS] Applied voice ${chosen['name']} (${chosen['locale']}) for $resolvedLocale');
        }
      }
    } catch (e) {
      debugPrint('[TTS] Could not query engine voices: $e');
    }

    // Re-apply language after setVoice so Android TTS engine strictly uses target locale
    try {
      await _tts.setLanguage(resolvedLocale);
    } catch (_) {}

    debugPrint('[TTS] Language set to $langCode (locale: $_currentLocale)');
  }

  Future<bool> isLanguageAvailable(String localeId) async {
    try {
      final langs = await _tts.getLanguages;
      if (langs == null || (langs is List && (langs as List).isEmpty)) {
        return true;
      }
      final normalizedTarget = localeId.replaceAll('_', '-').toLowerCase();
      final baseTarget = localeId.split(RegExp(r'[-_]')).first.toLowerCase();
      for (final l in langs) {
        final normalizedL = l.toString().replaceAll('_', '-').toLowerCase();
        if (normalizedL == normalizedTarget ||
            normalizedL.startsWith('$baseTarget-') ||
            normalizedL == baseTarget) {
          return true;
        }
      }
      return false;
    } catch (_) {
      return true; // Don't block TTS if engine list is unavailable
    }
  }

  Future<void> speak(String text, {String? language}) async {
    if (isMuted) {
      debugPrint('[TTS] Muted, skipping speak');
      return;
    }

    if (text.trim().isEmpty) {
      debugPrint('[TTS] Empty text, skipping');
      return;
    }

    final targetLang = language ?? _currentLanguage;
    _currentText = text;

    if (_state == TtsState.speaking || _state == TtsState.paused) {
      await stop();
      await Future<void>.delayed(const Duration(milliseconds: 80));
    }

    if (_currentLanguage != targetLang) {
      await setVoiceLanguage(targetLang);
    } else {
      try {
        await _tts.setLanguage(_currentLocale);
      } catch (_) {}
    }

    debugPrint('[TTS] Speaking in $_currentLocale (lang: $targetLang): "${text.substring(0, text.length.clamp(0, 60))}..."');
    await _tts.speak(text);
  }

  Future<void> pause() async {
    if (_state == TtsState.speaking) {
      debugPrint('[TTS] Pausing...');
      await _tts.pause();
    }
  }

  Future<void> resume() async {
    if (_state == TtsState.paused) {
      debugPrint('[TTS] Resuming...');
      await _tts.awaitSpeakCompletion(true);
      await _tts.speak(_currentText);
    }
  }

  Future<void> replay() async {
    final text = _currentText;
    final lang = _currentLanguage;
    if (text.isNotEmpty) {
      debugPrint('[TTS] Replaying from beginning in $lang');
      await speak(text, language: lang);
    }
  }

  Future<void> stop() async {
    await _tts.stop();
    _state = TtsState.idle;
    debugPrint('[TTS] Stopped');
    onStateChanged?.call();
  }

  void dispose() {
    _tts.stop();
    _state = TtsState.idle;
    _isInitialized = false;
  }
}
