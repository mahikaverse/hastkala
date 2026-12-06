import 'package:flutter/material.dart';

import '../localization/language_provider.dart';
import 'ai_guidance_service.dart';
import 'screen_context.dart';

/// Stops previous TTS speech and clears visual highlights when navigating.
/// When popping back to a previous screen after >= 30s away, replays that
/// screen's intro once.
class GuidanceNavigatorObserver extends NavigatorObserver {
  void _onNavigate() {
    ScreenContextController().clearHighlight();
    AiGuidanceService().stopSpeaking();
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPush(route, previousRoute);
    _onNavigate();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPop(route, previousRoute);
    _onNavigate();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctrl = ScreenContextController();
      final top = ctrl.currentContext;
      final navCtx = ctrl.navigatorKey.currentContext;
      if (top == null || navCtx == null) return;
      final lang = LanguageProvider.maybeOf(navCtx)?.aiVoiceLangCode ?? 'en';
      AiGuidanceService().speakScreenIntroIfNeeded(
        screenId: top.screenId,
        langCode: lang,
      );
    });
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
    _onNavigate();
  }
}
