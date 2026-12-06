import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/user_role.dart';
import '../services/api_config.dart';
import '../services/auth_service.dart';
import 'faq_intent_matcher.dart';
import 'guidance_scripts.dart';
import 'help_faq_model.dart';
import 'learned_faq_cache.dart';
import 'screen_context.dart';

enum GuidanceIntentType {
  replay,
  nextStep,
  goBack,
  mute,
  navigate,
  faqMatch,
  cachedAiMatch,
  aiAnswer,
  unknown,
}

class GuidanceIntentResult {
  final GuidanceIntentType type;
  final String displayAnswer;
  final String spokenResponse;
  final HelpFAQModel? matchedFaq;
  final String? targetRoute;
  final String? highlightActionId;
  final bool requiresConfirmation;

  const GuidanceIntentResult({
    required this.type,
    required this.displayAnswer,
    required this.spokenResponse,
    this.matchedFaq,
    this.targetRoute,
    this.highlightActionId,
    this.requiresConfirmation = false,
  });
}

/// Smart Hybrid Intent & FAQ Router:
/// 1. Local navigation/control intents (0 API calls)
/// 2. Predefined 7-language FAQ library (0 API calls)
/// 3. Locally stored previously-answered questions via [LearnedFaqCache] (0 API calls)
/// 4. Calls backend AI (`/api/ai/guide`) ONLY for genuinely new questions,
///    then stores the answer in [LearnedFaqCache] so future asks need no API call.
class VoiceIntentRouter {
  VoiceIntentRouter._();

  static Future<GuidanceIntentResult> resolve({
    required String transcript,
    required String displayLangCode,
    required String voiceLangCode,
    required ScreenContextData? screenContext,
    UserRole? overrideRole,
    bool allowAiForNewQuestion = true,
  }) async {
    final text = transcript.trim().toLowerCase();
    final role = overrideRole ?? AuthService().userRole;

    if (text.isEmpty) {
      final desc = _describeCurrentScreen(screenContext, voiceLangCode);
      final disp = _describeCurrentScreen(screenContext, displayLangCode);
      return GuidanceIntentResult(
        type: GuidanceIntentType.nextStep,
        displayAnswer: disp,
        spokenResponse: desc,
        highlightActionId: screenContext?.nextRecommendedActionId,
      );
    }

    // 1. Mute / stop
    if (_containsAny(text, [
      'mute',
      'chup',
      'band karo',
      'stop speaking',
      'चुप',
      'बंद',
      'शांत',
      'બંધ',
    ])) {
      return const GuidanceIntentResult(
        type: GuidanceIntentType.mute,
        displayAnswer: '',
        spokenResponse: '',
      );
    }

    // 2. Replay / explain again
    if (_containsAny(text, [
      'replay',
      'repeat',
      'dobara',
      'phir se',
      'samjhao',
      'explain',
      'दोबारा',
      'फिर से',
      'समझाओ',
      'ફરીથી',
      'पुन्हा',
      'మళ్లీ',
      'மீண்டும்',
      'ਦੁਬਾਰਾ',
    ])) {
      return GuidanceIntentResult(
        type: GuidanceIntentType.replay,
        displayAnswer: _describeCurrentScreen(screenContext, displayLangCode),
        spokenResponse: _describeCurrentScreen(screenContext, voiceLangCode),
        highlightActionId: screenContext?.nextRecommendedActionId,
      );
    }

    // 3. Go back
    if (_containsAny(text, [
      'go back',
      'wapas',
      'vapas',
      'piche',
      'back',
      'वापस',
      'पीछे',
      'પાછા',
      'मागे',
      'వెనక్కి',
      'பின்னால்',
      'ਪਿੱਛੇ',
    ])) {
      return GuidanceIntentResult(
        type: GuidanceIntentType.goBack,
        displayAnswer: GuidanceScripts.uiText('goingBack', displayLangCode),
        spokenResponse: GuidanceScripts.uiText('goingBack', voiceLangCode),
      );
    }

    // 4. Current screen "what to do here"
    if (_containsAny(text, [
      'what to do here',
      'kya karna hai',
      'aage kya',
      'is page',
      'इस पेज',
      'यहाँ क्या',
      'શું કરવાનું',
      'काय करायचे',
    ])) {
      return GuidanceIntentResult(
        type: GuidanceIntentType.nextStep,
        displayAnswer: _describeCurrentScreen(screenContext, displayLangCode),
        spokenResponse: _describeCurrentScreen(screenContext, voiceLangCode),
        highlightActionId: screenContext?.nextRecommendedActionId,
      );
    }

    // 5. Predefined deterministic FAQ match (0 API calls)
    final faqMatch = FAQIntentMatcher.match(query: transcript, role: role);
    if (faqMatch.matched && faqMatch.faq != null) {
      final faq = faqMatch.faq!;
      return GuidanceIntentResult(
        type: GuidanceIntentType.faqMatch,
        displayAnswer: faq.answerFor(displayLangCode),
        spokenResponse: faq.shortVoiceFor(voiceLangCode),
        matchedFaq: faq,
        targetRoute: faq.targetRoute,
        highlightActionId: faq.highlightActionId,
        requiresConfirmation: faq.targetRoute != null,
      );
    }

    // 6. Learned FAQ cache match from previously stored AI answers (0 API calls)
    final cache = LearnedFaqCache();
    final cached = await cache.findMatch(
      query: transcript,
      role: role.dbValue,
      language: displayLangCode,
    );
    if (cached != null) {
      return GuidanceIntentResult(
        type: GuidanceIntentType.cachedAiMatch,
        displayAnswer: cached.answer,
        spokenResponse: cached.answer,
        targetRoute: cached.targetRoute,
        highlightActionId: cached.highlightActionId,
        requiresConfirmation: cached.targetRoute != null,
      );
    }

    // 7. Brand-new question: call AI once and store the answer for future reuse
    if (allowAiForNewQuestion) {
      final aiResult = await _callBackendAndStore(
        question: transcript,
        displayLangCode: displayLangCode,
        voiceLangCode: voiceLangCode,
        role: role.dbValue,
        screenContext: screenContext,
      );
      if (aiResult != null) return aiResult;
    }

    // 8. Offline / unavailable fallback
    return GuidanceIntentResult(
      type: GuidanceIntentType.unknown,
      displayAnswer: GuidanceScripts.uiText('unknownFaq', displayLangCode),
      spokenResponse: GuidanceScripts.uiText('unknownFaq', voiceLangCode),
    );
  }

  static Future<GuidanceIntentResult?> _callBackendAndStore({
    required String question,
    required String displayLangCode,
    required String voiceLangCode,
    required String role,
    required ScreenContextData? screenContext,
  }) async {
    final payload = jsonEncode({
      'question': question,
      'language': displayLangCode,
      'role': role,
      'screen_context': screenContext?.toJson() ?? {},
    });

    for (final host in ApiConfig.candidateUrls) {
      try {
        final res = await http
            .post(
              Uri.parse('$host/api/ai/guide'),
              headers: {'Content-Type': 'application/json'},
              body: payload,
            )
            .timeout(const Duration(seconds: 10));
        if (res.statusCode == 200) {
          final data = jsonDecode(res.body) as Map<String, dynamic>;
          final success = data['success'] == true;
          final answer = (data['answer'] ?? '').toString().trim();
          if (success && answer.isNotEmpty) {
            final route = data['suggested_route']?.toString();
            final hl = data['highlight_action_id']?.toString();
            final validRoute =
                (route != null && route.isNotEmpty) ? route : null;
            final validHl = (hl != null && hl.isNotEmpty) ? hl : null;

            // Store so future identical/similar questions require NO API call
            await LearnedFaqCache().save(
              question: question,
              answer: answer,
              role: role,
              language: displayLangCode,
              highlightActionId: validHl,
              targetRoute: validRoute,
            );

            return GuidanceIntentResult(
              type: GuidanceIntentType.aiAnswer,
              displayAnswer: answer,
              spokenResponse: answer,
              targetRoute: validRoute,
              highlightActionId: validHl,
              requiresConfirmation: data['requires_confirmation'] == true,
            );
          }
        }
      } catch (_) {}
    }
    return null;
  }

  static String _describeCurrentScreen(
    ScreenContextData? ctx,
    String langCode,
  ) {
    if (ctx == null) {
      return GuidanceScripts.roleWelcome(
        AuthService().userRole == UserRole.seller,
        langCode,
      );
    }
    if (ctx.validationErrors.isNotEmpty) {
      return ctx.validationErrors.first;
    }
    final intro = GuidanceScripts.screenIntro(ctx.screenId, langCode);
    if (intro.isNotEmpty) return intro;
    return ctx.purpose;
  }

  static bool _containsAny(String input, List<String> phrases) {
    for (final phrase in phrases) {
      if (input.contains(phrase)) return true;
    }
    return false;
  }
}
