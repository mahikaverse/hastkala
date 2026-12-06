import 'dart:async';

import 'package:flutter/widgets.dart';

import '../services/deepgram_stream_service.dart';
import '../services/tts_service.dart';
import 'guidance_scripts.dart';
import 'screen_context.dart';
import 'voice_intent_router.dart';

/// Centralized deterministic playback & reminder controller.
/// Reuses [TtsService] and [DeepgramStreamService] without duplicate engines.
class AiGuidanceService extends ChangeNotifier with WidgetsBindingObserver {
  static final AiGuidanceService _instance = AiGuidanceService._internal();
  factory AiGuidanceService() => _instance;
  AiGuidanceService._internal() {
    WidgetsBinding.instance.addObserver(this);
  }

  final TtsService _tts = TtsService();
  final ScreenContextController _ctx = ScreenContextController();
  DeepgramStreamService? _stt;

  bool _isListening = false;
  bool _isThinking = false;
  bool _isAppForeground = true;
  String _lastTranscript = '';
  String _lastSpokenMessage = '';
  String? _statusNotice;
  Timer? _introDebounce;

  /// Per-screen cooldown before replaying when returning from another screen.
  Duration get reminderInterval => _ctx.introCooldown;

  bool get isListening => _isListening;
  bool get isThinking => _isThinking;
  bool get isAppForeground => _isAppForeground;
  String get lastTranscript => _lastTranscript;
  String get lastSpokenMessage => _lastSpokenMessage;
  String? get statusNotice => _statusNotice;
  String get currentVoiceLocale => _tts.currentLocale;

  void configureReminderInterval(Duration interval) {
    _ctx.introCooldown = interval;
    notifyListeners();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final active = state == AppLifecycleState.resumed;
    if (_isAppForeground != active) {
      _isAppForeground = active;
      if (!active) {
        stopSpeaking();
      }
      notifyListeners();
    }
  }

  Future<void> speakScreenIntroIfNeeded({
    required String screenId,
    required String langCode,
    bool force = false,
  }) async {
    _introDebounce?.cancel();
    if (!_isAppForeground || _ctx.isRecordingExternal || _isListening) return;
    if (!force && _ctx.hasBeenIntroduced(screenId)) return;

    final text = GuidanceScripts.screenIntro(screenId, langCode);
    if (text.isEmpty) return;

    _ctx.markIntroduced(screenId);
    _introDebounce = Timer(const Duration(milliseconds: 350), () {
      if (!_isAppForeground || _ctx.isRecordingExternal || _isListening) return;
      speak(text, langCode: langCode);
    });
  }

  Future<void> speakRoleWelcome({
    required bool isSeller,
    required String langCode,
  }) async {
    final text = GuidanceScripts.roleWelcome(isSeller, langCode);
    await speak(text, langCode: langCode);
  }

  Future<void> speak(String text, {required String langCode}) async {
    if (text.trim().isEmpty) return;
    _lastSpokenMessage = text;
    notifyListeners();
    if (!_isAppForeground || _tts.isMuted || _ctx.isRecordingExternal) return;
    await _tts.initialize();
    await _tts.speak(text, language: langCode);
  }

  Future<void> stopSpeaking() async {
    _introDebounce?.cancel();
    await _tts.stop();
  }

  Future<void> replayCurrent({required String langCode}) async {
    final ctx = _ctx.currentContext;
    if (ctx != null) {
      final intro = GuidanceScripts.screenIntro(ctx.screenId, langCode);
      final text = intro.isNotEmpty ? intro : ctx.purpose;
      if (ctx.nextRecommendedActionId != null) {
        await _ctx.highlightAction(ctx.nextRecommendedActionId!);
      }
      await speak(text, langCode: langCode);
      return;
    }
    if (_lastSpokenMessage.isNotEmpty) {
      await speak(_lastSpokenMessage, langCode: langCode);
    }
  }

  Future<void> highlightNextStep({required String langCode}) async {
    final ctx = _ctx.currentContext;
    if (ctx == null) return;
    final actionId = ctx.nextRecommendedActionId ??
        (ctx.availableActions.isNotEmpty ? ctx.availableActions.first.id : null);
    if (actionId != null) {
      await _ctx.highlightAction(actionId);
      final action = ctx.findAction(actionId);
      if (action != null) {
        await speak(action.description, langCode: langCode);
        return;
      }
    }
    await replayCurrent(langCode: langCode);
  }

  /// Developer-only test helper to verify TTS output in any of the 7 languages.
  Future<void> developerPlayLanguageSample(String testLangCode) async {
    final ctx = _ctx.currentContext;
    final screenId = ctx?.screenId ?? 'artisan_dashboard';
    final text = GuidanceScripts.screenIntro(screenId, testLangCode);
    if (text.isEmpty) return;
    await _tts.initialize();
    await _tts.setVoiceLanguage(testLangCode);
    await speak(text, langCode: testLangCode);
  }

  Future<GuidanceIntentResult?> startVoiceQuestion({
    required String langCode,
    required void Function(String partial) onPartialTranscript,
  }) async {
    if (_ctx.isRecordingExternal || _isListening) return null;

    await stopSpeaking();
    _statusNotice = null;
    _lastTranscript = '';

    String sttLang = langCode;
    if (!GuidanceScripts.isSttSupported(langCode)) {
      _statusNotice = GuidanceScripts.sttFallbackNotice(langCode);
      sttLang = 'hi';
    }

    _stt = DeepgramStreamService();
    _stt!.onTranscript = (text, _) {
      _lastTranscript = text;
      onPartialTranscript(text);
      notifyListeners();
    };
    _stt!.onError = (_) {
      _statusNotice = GuidanceScripts.uiText('micUnavailable', langCode);
      notifyListeners();
    };

    final started = await _stt!.start(language: sttLang);
    if (!started) {
      _statusNotice = GuidanceScripts.uiText('micUnavailable', langCode);
      _isListening = false;
      notifyListeners();
      return null;
    }

    _isListening = true;
    notifyListeners();
    return null;
  }

  Future<GuidanceIntentResult> stopAndProcessVoiceQuestion({
    required String displayLangCode,
    required String voiceLangCode,
  }) async {
    _isListening = false;
    _isThinking = true;
    notifyListeners();

    String finalTranscript = _lastTranscript;
    try {
      final result = await _stt?.stop();
      if (result != null && result.trim().isNotEmpty) {
        finalTranscript = result.trim();
      }
    } catch (_) {}
    _stt = null;

    _lastTranscript = finalTranscript;
    final intent = await VoiceIntentRouter.resolve(
      transcript: finalTranscript,
      displayLangCode: displayLangCode,
      voiceLangCode: voiceLangCode,
      screenContext: _ctx.currentContext,
    );

    _isThinking = false;
    notifyListeners();

    if (intent.type == GuidanceIntentType.mute) {
      _tts.mute();
      return intent;
    }
    if (intent.highlightActionId != null) {
      await _ctx.highlightAction(intent.highlightActionId!);
    }
    if (intent.spokenResponse.isNotEmpty) {
      await speak(intent.spokenResponse, langCode: voiceLangCode);
    }
    return intent;
  }

  Future<GuidanceIntentResult> askTextQuestion({
    required String question,
    required String displayLangCode,
    required String voiceLangCode,
  }) async {
    _isThinking = true;
    _lastTranscript = question;
    notifyListeners();

    final intent = await VoiceIntentRouter.resolve(
      transcript: question,
      displayLangCode: displayLangCode,
      voiceLangCode: voiceLangCode,
      screenContext: _ctx.currentContext,
    );

    _isThinking = false;
    notifyListeners();

    if (intent.type == GuidanceIntentType.mute) {
      _tts.mute();
      return intent;
    }
    if (intent.highlightActionId != null) {
      await _ctx.highlightAction(intent.highlightActionId!);
    }
    if (intent.spokenResponse.isNotEmpty) {
      await speak(intent.spokenResponse, langCode: voiceLangCode);
    }
    return intent;
  }
}
