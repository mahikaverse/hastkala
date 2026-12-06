import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hastkala/core/guidance/guidance.dart';
import 'package:hastkala/core/localization/language_provider.dart';
import 'package:hastkala/core/models/user_role.dart';

void main() {
  const langs = ['en', 'hi', 'mr', 'gu', 'te', 'ta', 'pa'];

  group('HelpGuidanceRepository 7-language coverage', () {
    test('All predefined FAQs have 7-language questions, answers, voice, and steps', () {
      expect(HelpGuidanceRepository.allFaqs.length, greaterThanOrEqualTo(13));
      for (final faq in HelpGuidanceRepository.allFaqs) {
        for (final code in langs) {
          expect(faq.question[code], isNotNull, reason: '${faq.id} question $code');
          expect(faq.answer[code], isNotNull, reason: '${faq.id} answer $code');
          expect(faq.shortVoice[code], isNotNull, reason: '${faq.id} voice $code');
          expect(faq.steps[code], isNotEmpty, reason: '${faq.id} steps $code');
        }
      }
    });

    test('Role-specific filtering separates Seller and Buyer FAQs', () {
      final sellerFaqs = HelpGuidanceRepository.faqsForRole(UserRole.seller);
      final buyerFaqs = HelpGuidanceRepository.faqsForRole(UserRole.buyer);
      expect(sellerFaqs.any((f) => f.id == 'seller_add_product'), isTrue);
      expect(sellerFaqs.any((f) => f.id == 'buyer_cart_checkout'), isFalse);
      expect(buyerFaqs.any((f) => f.id == 'buyer_post_requirement'), isTrue);
      expect(buyerFaqs.any((f) => f.id == 'seller_marketplace_export'), isFalse);
    });
  });

  group('Deterministic FAQIntentMatcher & VoiceIntentRouter (zero AI calls)', () {
    test('Maps EN, HI, and GU product upload questions to seller_add_product', () async {
      const queries = [
        'मुझे product upload करना है',
        'How to add a product?',
        'પ્રોડક્ટ કેવી રીતે ઉમેરવું?',
      ];
      for (final q in queries) {
        final result = await VoiceIntentRouter.resolve(
          transcript: q,
          displayLangCode: 'hi',
          voiceLangCode: 'hi',
          screenContext: null,
          overrideRole: UserRole.seller,
        );
        expect(result.type, GuidanceIntentType.faqMatch, reason: q);
        expect(result.matchedFaq?.id, 'seller_add_product', reason: q);
      }
    });

    test('Exact question match works across languages', () async {
      final faq = HelpGuidanceRepository.findById('buyer_cart_checkout')!;
      final result = await VoiceIntentRouter.resolve(
        transcript: faq.questionFor('mr'),
        displayLangCode: 'mr',
        voiceLangCode: 'gu',
        screenContext: null,
        overrideRole: UserRole.buyer,
      );
      expect(result.type, GuidanceIntentType.faqMatch);
      expect(result.matchedFaq?.id, 'buyer_cart_checkout');
      expect(result.displayAnswer, faq.answerFor('mr'));
      expect(result.spokenResponse, faq.shortVoiceFor('gu'));
    });

    test('Unknown question returns predefined fallback in selected language', () async {
      await LearnedFaqCache().clearAll();
      final result = await VoiceIntentRouter.resolve(
        transcript: 'xyzzy random unrelated weather forecast',
        displayLangCode: 'hi',
        voiceLangCode: 'hi',
        screenContext: null,
        overrideRole: UserRole.seller,
        allowAiForNewQuestion: false,
      );
      expect(result.type, GuidanceIntentType.unknown);
      expect(
        result.displayAnswer,
        GuidanceScripts.uiText('unknownFaq', 'hi'),
      );
    });

    test('LearnedFaqCache returns stored answer without API call on repeat', () async {
      final cache = LearnedFaqCache();
      await cache.clearAll();
      await cache.save(
        question: 'GST invoice kaise download kare?',
        answer: 'Order details me jakar invoice download kar sakte hain.',
        role: UserRole.seller.dbValue,
        language: 'hi',
      );

      final result = await VoiceIntentRouter.resolve(
        transcript: 'gst invoice kaise download kare',
        displayLangCode: 'hi',
        voiceLangCode: 'hi',
        screenContext: null,
        overrideRole: UserRole.seller,
        allowAiForNewQuestion: false,
      );
      expect(result.type, GuidanceIntentType.cachedAiMatch);
      expect(
        result.displayAnswer,
        'Order details me jakar invoice download kar sakte hain.',
      );
    });

    test('Resolves replay, back, and mute deterministically', () async {
      const ctx = ScreenContextData(
        route: '/my-products',
        screenId: 'my_products',
        title: 'My Products',
        purpose: 'View products',
      );

      final replay = await VoiceIntentRouter.resolve(
        transcript: 'दोबारा समझाओ',
        displayLangCode: 'hi',
        voiceLangCode: 'hi',
        screenContext: ctx,
      );
      expect(replay.type, GuidanceIntentType.replay);

      final back = await VoiceIntentRouter.resolve(
        transcript: 'પાછા',
        displayLangCode: 'gu',
        voiceLangCode: 'gu',
        screenContext: ctx,
      );
      expect(back.type, GuidanceIntentType.goBack);

      final mute = await VoiceIntentRouter.resolve(
        transcript: 'चुप',
        displayLangCode: 'hi',
        voiceLangCode: 'hi',
        screenContext: ctx,
      );
      expect(mute.type, GuidanceIntentType.mute);
    });
  });

  group('Playback & Cooldown Controller', () {
    test('30-second cooldown prevents repeat on same screen and resets after 30s', () {
      final service = AiGuidanceService();
      expect(service.reminderInterval, const Duration(seconds: 30));

      final ctx = ScreenContextController();
      ctx.resetSession();
      ctx.introCooldown = const Duration(seconds: 30);

      expect(ctx.hasBeenIntroduced('my_products'), isFalse);
      ctx.markIntroduced('my_products');
      // Immediately returning / staying on screen -> does NOT replay
      expect(ctx.hasBeenIntroduced('my_products'), isTrue);

      // Once 30s cooldown expires, only that screen resets
      ctx.introCooldown = Duration.zero;
      expect(ctx.hasBeenIntroduced('my_products'), isFalse);
      ctx.introCooldown = const Duration(seconds: 30);
    });
  });

  testWidgets('ScreenGuidanceScope + GlobalAiAssistantOverlay renders',
      (tester) async {
    final provider = LanguageProvider();
    await tester.pumpWidget(
      LanguageScope(
        provider: provider,
        child: MaterialApp(
          home: GlobalAiAssistantOverlay(
            child: ScreenGuidanceScope(
              speakOnEnter: false,
              contextData: const ScreenContextData(
                route: '/my-products',
                screenId: 'my_products',
                title: 'My Products',
                purpose: 'View products',
              ),
              child: const Scaffold(body: Text('Products')),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Products'), findsOneWidget);
  });

  testWidgets('GuidanceButtonGrid renders 3x2 grid on narrow 300px width without overflow',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 300,
              child: GuidanceButtonGrid(
                items: [
                  GuideGridItem(label: 'Add Product', icon: Icons.add, onTap: () {}),
                  GuideGridItem(label: 'My Products', icon: Icons.list, onTap: () {}),
                  GuideGridItem(label: 'Schemes & Events', icon: Icons.star, onTap: () {}),
                  GuideGridItem(label: 'Marketplace Hub', icon: Icons.store, onTap: () {}),
                  GuideGridItem(label: 'Bulk Opportunities', icon: Icons.work, onTap: () {}),
                  GuideGridItem(label: 'Profile', icon: Icons.person, onTap: () {}),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('Add Product'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);
  });
}
