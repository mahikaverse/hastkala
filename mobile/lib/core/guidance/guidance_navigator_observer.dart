import 'package:flutter/material.dart';

import 'ai_guidance_service.dart';
import 'screen_context.dart';

/// Stops previous TTS speech and clears visual highlights when navigating.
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
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
    _onNavigate();
  }
}
