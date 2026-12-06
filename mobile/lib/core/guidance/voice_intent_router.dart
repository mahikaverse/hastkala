import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../app/router.dart';
import '../models/user_role.dart';
import '../services/api_config.dart';
import '../services/auth_service.dart';
import 'guidance_scripts.dart';
import 'screen_context.dart';

enum GuidanceIntentType {
  replay,
  nextStep,
  goBack,
  mute,
  navigate,
  aiAnswer,
}

class GuidanceIntentResult {
  final GuidanceIntentType type;
  final String spokenResponse;
  final String? targetRoute;
  final String? highlightActionId;
  final bool requiresConfirmation;

  const GuidanceIntentResult({
    required this.type,
    required this.spokenResponse,
    this.targetRoute,
    this.highlightActionId,
    this.requiresConfirmation = false,
  });
}

/// Hybrid intent router:
/// 1. Fast local matching for navigation, replay, back, mute, and next-step.
/// 2. Backend `/api/ai/guide` LLM call ONLY for unexpected/complex questions.
class VoiceIntentRouter {
  VoiceIntentRouter._();

  static Future<GuidanceIntentResult> resolve({
    required String transcript,
    required String langCode,
    required ScreenContextData? screenContext,
  }) async {
    final text = transcript.trim().toLowerCase();
    final role = AuthService().userRole;
    final isSeller = role == UserRole.seller;

    if (text.isEmpty) {
      return GuidanceIntentResult(
        type: GuidanceIntentType.nextStep,
        spokenResponse: _describeCurrentScreen(screenContext, langCode),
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
      return GuidanceIntentResult(
        type: GuidanceIntentType.mute,
        spokenResponse: '',
      );
    }

    // 2. Replay / repeat / explain again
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
      'फरी',
      'ફરીથી',
      'पुन्हा',
      'మళ్లీ',
      'மீண்டும்',
      'ਦੁਬਾਰਾ',
    ])) {
      final intro = screenContext != null
          ? GuidanceScripts.screenIntro(screenContext.screenId, langCode)
          : '';
      return GuidanceIntentResult(
        type: GuidanceIntentType.replay,
        spokenResponse: intro.isNotEmpty
            ? intro
            : _describeCurrentScreen(screenContext, langCode),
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
      'पाछा',
      'પાછા',
      'मागे',
      'వెనక్కి',
      'பின்னால்',
      'ਪਿੱਛੇ',
    ])) {
      return GuidanceIntentResult(
        type: GuidanceIntentType.goBack,
        spokenResponse: GuidanceScripts.pick({
          'en': 'Going back.',
          'hi': 'वापस जा रहे हैं।',
          'mr': 'मागे जात आहे.',
          'gu': 'પાછા જઈ રહ્યા છીએ.',
          'te': 'వెనక్కి వెళ్తున్నాము.',
          'ta': 'பின்னால் செல்கிறோம்.',
          'pa': 'ਪਿੱਛੇ ਜਾ ਰਹੇ ਹਾਂ।',
        }, langCode),
      );
    }

    // 4. What to do here / next step
    if (_containsAny(text, [
      'what to do',
      'what next',
      'kya karna',
      'aage kya',
      'which button',
      'is page',
      'क्या करना',
      'आगे क्या',
      'इस बटन',
      'શું કરવાનું',
      'આ પેજ',
      'काय करायचे',
      'ఏమి చేయాలి',
      'என்ன செய்ய',
      'ਕੀ ਕਰਨਾ',
    ])) {
      return GuidanceIntentResult(
        type: GuidanceIntentType.nextStep,
        spokenResponse: _describeCurrentScreen(screenContext, langCode),
        highlightActionId: screenContext?.nextRecommendedActionId,
      );
    }

    // 5. Role-aware direct navigation intents to existing routes
    final navMatch = _matchNavigationIntent(text, isSeller, langCode);
    if (navMatch != null) {
      return navMatch;
    }

    // 6. Fallback to backend contextual AI guide
    return _callBackendGuide(
      question: transcript,
      langCode: langCode,
      role: role.dbValue,
      screenContext: screenContext,
    );
  }

  static GuidanceIntentResult? _matchNavigationIntent(
    String text,
    bool isSeller,
    String langCode,
  ) {
    if (isSeller) {
      if (_containsAny(text, [
        'add product',
        'new product',
        'product add',
        'naya product',
        'प्रोडक्ट जोड़',
        'उत्पादन जोडा',
        'ઉત્પાદન ઉમેરો',
      ])) {
        return _navResult(AppRoutes.artisanAddProduct, langCode, {
          'en': 'Opening Add Product.',
          'hi': 'नया प्रोडक्ट जोड़ने की स्क्रीन खोल रहे हैं।',
          'mr': 'नवीन उत्पादन जोडण्याची स्क्रीन उघडत आहे.',
          'gu': 'નવું ઉત્પાદન ઉમેરવાની સ્ક્રીન ખોલી રહ્યા છીએ.',
          'te': 'కొత్త ఉత్పత్తిని జోడించే స్క్రీన్ తెరుస్తున్నాము.',
          'ta': 'புதிய பொருளைச் சேர்க்கும் திரையைத் திறக்கிறோம்.',
          'pa': 'ਨਵਾਂ ਉਤਪਾਦ ਜੋੜਨ ਵਾਲੀ ਸਕ੍ਰੀਨ ਖੋਲ੍ਹ ਰਹੇ ਹਾਂ।',
        });
      }
      if (_containsAny(text, [
        'my product',
        'products',
        'meri product',
        'प्रोडक्ट दिखाओ',
        'उत्पादने',
        'મારા ઉત્પાદનો',
      ])) {
        return _navResult(AppRoutes.myProducts, langCode, {
          'en': 'Opening My Products.',
          'hi': 'आपके सभी प्रोडक्ट खोल रहे हैं।',
          'mr': 'तुमची उत्पादने उघडत आहे.',
          'gu': 'તમારા ઉત્પાદનો ખોલી રહ્યા છીએ.',
          'te': 'మీ ఉత్పత్తులను తెరుస్తున్నాము.',
          'ta': 'உங்கள் பொருட்களைத் திறக்கிறோம்.',
          'pa': 'ਤੁਹਾਡੇ ਉਤਪਾਦ ਖੋਲ੍ਹ ਰਹੇ ਹਾਂ।',
        });
      }
      if (_containsAny(text, [
        'scheme',
        'exhibition',
        'yojana',
        'सरकारी योजना',
        'प्रदर्शन',
        'યોજના',
      ])) {
        return _navResult(AppRoutes.schemesEvents, langCode, {
          'en': 'Opening Government Schemes and Exhibitions.',
          'hi': 'सरकारी योजनाएँ और प्रदर्शनियाँ खोल रहे हैं।',
          'mr': 'सरकारी योजना आणि प्रदर्शने उघडत आहे.',
          'gu': 'સરકારી યોજનાઓ અને પ્રદર્શનો ખોલી રહ્યા છીએ.',
          'te': 'ప్రభుత్వ పథకాలు మరియు ప్రదర్శనలు తెరుస్తున్నాము.',
          'ta': 'அரசு திட்டங்கள் மற்றும் கண்காட்சிகளைத் திறக்கிறோம்.',
          'pa': 'ਸਰਕਾਰੀ ਸਕੀਮਾਂ ਅਤੇ ਪ੍ਰਦਰਸ਼ਨੀਆਂ ਖੋਲ੍ਹ ਰਹੇ ਹਾਂ।',
        });
      }
      if (_containsAny(text, [
        'marketplace',
        'export',
        'amazon',
        'flipkart',
        'मार्केटप्लेस',
        'एक्सपोर्ट',
      ])) {
        return _navResult(AppRoutes.marketplaceHub, langCode, {
          'en': 'Opening Marketplace Hub.',
          'hi': 'मार्केटप्लेस हब खोल रहे हैं।',
          'mr': 'मार्केटप्लेस हब उघडत आहे.',
          'gu': 'માર્કેટપ્લેસ હબ ખોલી રહ્યા છીએ.',
          'te': 'మార్కెట్‌ప్లేస్ హబ్ తెరుస్తున్నాము.',
          'ta': 'மார்க்கெட்பிளேஸ் ஹப்பைத் திறக்கிறோம்.',
          'pa': 'ਮਾਰਕੀਟਪਲੇਸ ਹੱਬ ਖੋਲ੍ਹ ਰਹੇ ਹਾਂ।',
        });
      }
      if (_containsAny(text, ['profile', 'प्रोफ़ाइल', 'प्रोफाइल', 'પ્રોફાઇલ'])) {
        return _navResult(AppRoutes.artisanProfileNew, langCode, {
          'en': 'Opening your Artisan Profile.',
          'hi': 'आपकी कारीगर प्रोफ़ाइल खोल रहे हैं।',
          'mr': 'तुमची कारागीर प्रोफाइल उघडत आहे.',
          'gu': 'તમારી કારીગર પ્રોફાઇલ ખોલી રહ્યા છીએ.',
          'te': 'మీ కళాకారుల ప్రొఫైల్ తెరుస్తున్నాము.',
          'ta': 'உங்கள் கலைஞர் சுயவிவரத்தைத் திறக்கிறோம்.',
          'pa': 'ਤੁਹਾਡੀ ਕਾਰੀਗਰ ਪ੍ਰੋਫਾਈਲ ਖੋਲ੍ਹ ਰਹੇ ਹਾਂ।',
        });
      }
    } else {
      if (_containsAny(text, ['cart', 'कार्ट', 'કાર્ટ'])) {
        return _navResult(AppRoutes.cart, langCode, {
          'en': 'Opening your Cart.',
          'hi': 'आपका कार्ट खोल रहे हैं।',
          'mr': 'तुमचे कार्ट उघडत आहे.',
          'gu': 'તમારું કાર્ટ ખોલી રહ્યા છીએ.',
          'te': 'మీ కార్ట్ తెరుస్తున్నాము.',
          'ta': 'உங்கள் கார்ட்டைத் திறக்கிறோம்.',
          'pa': 'ਤੁਹਾਡਾ ਕਾਰਟ ਖੋਲ੍ਹ ਰਹੇ ਹਾਂ।',
        });
      }
      if (_containsAny(text, ['order', 'ऑर्डर', 'ઓર્ડર'])) {
        return _navResult(AppRoutes.orderTracking, langCode, {
          'en': 'Opening your Orders.',
          'hi': 'आपके ऑर्डर खोल रहे हैं।',
          'mr': 'तुमच्या ऑर्डर्स उघडत आहे.',
          'gu': 'તમારા ઓર્ડર ખોલી રહ્યા છીએ.',
          'te': 'మీ ఆర్డర్లు తెరుస్తున్నాము.',
          'ta': 'உங்கள் ஆர்டர்களைத் திறக்கிறோம்.',
          'pa': 'ਤੁਹਾਡੇ ਆਰਡਰ ਖੋਲ੍ਹ ਰਹੇ ਹਾਂ।',
        });
      }
      if (_containsAny(text, ['explore', 'browse', 'खोजें', 'શોધો'])) {
        return _navResult(AppRoutes.productListing, langCode, {
          'en': 'Opening Product Explorer.',
          'hi': 'हस्तशिल्प उत्पाद खोजने की स्क्रीन खोल रहे हैं।',
          'mr': 'उत्पादने शोधण्याची स्क्रीन उघडत आहे.',
          'gu': 'ઉત્પાદનો શોધવાની સ્ક્રીન ખોલી રહ્યા છીએ.',
          'te': 'ఉత్పత్తుల అన్వేషణ తెరుస్తున్నాము.',
          'ta': 'பொருட்கள் தேடும் திரையைத் திறக்கிறோம்.',
          'pa': 'ਉਤਪਾਦ ਖੋਜ ਸਕ੍ਰੀਨ ਖੋਲ੍ਹ ਰਹੇ ਹਾਂ।',
        });
      }
    }
    return null;
  }

  static GuidanceIntentResult _navResult(
    String route,
    String langCode,
    Map<String, String> messages,
  ) {
    return GuidanceIntentResult(
      type: GuidanceIntentType.navigate,
      spokenResponse: GuidanceScripts.pick(messages, langCode),
      targetRoute: route,
      requiresConfirmation: true,
    );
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

  static Future<GuidanceIntentResult> _callBackendGuide({
    required String question,
    required String langCode,
    required String role,
    required ScreenContextData? screenContext,
  }) async {
    final payload = jsonEncode({
      'question': question,
      'language': langCode,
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
          final answer = (data['answer'] ?? '').toString().trim();
          if (answer.isNotEmpty) {
            final route = data['suggested_route']?.toString();
            final hl = data['highlight_action_id']?.toString();
            final confirm = data['requires_confirmation'] == true;
            return GuidanceIntentResult(
              type: route != null && route.isNotEmpty
                  ? GuidanceIntentType.navigate
                  : GuidanceIntentType.aiAnswer,
              spokenResponse: answer,
              targetRoute: (route != null && route.isNotEmpty) ? route : null,
              highlightActionId: (hl != null && hl.isNotEmpty) ? hl : null,
              requiresConfirmation: confirm,
            );
          }
        }
      } catch (_) {}
    }

    return GuidanceIntentResult(
      type: GuidanceIntentType.aiAnswer,
      spokenResponse: _describeCurrentScreen(screenContext, langCode),
      highlightActionId: screenContext?.nextRecommendedActionId,
    );
  }

  static bool _containsAny(String input, List<String> phrases) {
    for (final phrase in phrases) {
      if (input.contains(phrase)) return true;
    }
    return false;
  }
}
