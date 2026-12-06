import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hastkala/core/guidance/guidance.dart';
import 'package:hastkala/core/localization/language_provider.dart';

void main() {
  group('GuidanceScripts 7-language coverage', () {
    const langs = ['en', 'hi', 'mr', 'gu', 'te', 'ta', 'pa'];

    test('All 7 languages have role welcome scripts', () {
      for (final code in langs) {
        expect(GuidanceScripts.roleWelcome(true, code), isNotEmpty);
        expect(GuidanceScripts.roleWelcome(false, code), isNotEmpty);
      }
    });

    test('All 7 languages have screen intro scripts for core screens', () {
      const screens = [
        'onboarding',
        'role_selection',
        'login',
        'signup',
        'artisan_dashboard',
        'my_products',
        'schemes_events',
        'marketplace_hub',
        'b2b_home',
        'b2b_explore',
        'b2b_requirements',
        'checkout',
      ];
      for (final s in screens) {
        for (final code in langs) {
          expect(
            GuidanceScripts.screenIntro(s, code),
            isNotEmpty,
            reason: 'Missing $s for $code',
          );
        }
      }
    });

    test('Punjabi STT limitation is reported honestly', () {
      expect(GuidanceScripts.isSttSupported('pa'), isFalse);
      expect(GuidanceScripts.isSttSupported('hi'), isTrue);
      expect(GuidanceScripts.sttFallbackNotice('pa'), isNotEmpty);
    });
  });

  group('ScreenContextController', () {
    test('Tracks active context and one-time session intros', () {
      final ctrl = ScreenContextController();
      ctrl.resetSession();

      expect(ctrl.hasBeenIntroduced('my_products'), isFalse);
      ctrl.markIntroduced('my_products');
      expect(ctrl.hasBeenIntroduced('my_products'), isTrue);

      ctrl.registerContext(const ScreenContextData(
        route: '/my-products',
        screenId: 'my_products',
        title: 'My Products',
        purpose: 'View and edit products.',
      ));
      expect(ctrl.currentContext?.screenId, 'my_products');

      ctrl.unregisterContext('my_products');
      expect(ctrl.currentContext, isNull);
    });

    test('Pause and resume recording lock', () {
      final ctrl = ScreenContextController();
      ctrl.pauseForRecording();
      expect(ctrl.isRecordingExternal, isTrue);
      ctrl.resumeAfterRecording();
      expect(ctrl.isRecordingExternal, isFalse);
    });
  });

  group('VoiceIntentRouter', () {
    test('Resolves replay, back, and mute locally across languages', () async {
      const ctx = ScreenContextData(
        route: '/my-products',
        screenId: 'my_products',
        title: 'My Products',
        purpose: 'View products',
      );

      final replay = await VoiceIntentRouter.resolve(
        transcript: 'दोबारा समझाओ',
        langCode: 'hi',
        screenContext: ctx,
      );
      expect(replay.type, GuidanceIntentType.replay);
      expect(replay.spokenResponse, isNotEmpty);

      final back = await VoiceIntentRouter.resolve(
        transcript: 'પાછા जाओ',
        langCode: 'gu',
        screenContext: ctx,
      );
      expect(back.type, GuidanceIntentType.goBack);

      final mute = await VoiceIntentRouter.resolve(
        transcript: 'चुप हो जाओ',
        langCode: 'hi',
        screenContext: ctx,
      );
      expect(mute.type, GuidanceIntentType.mute);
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
}
