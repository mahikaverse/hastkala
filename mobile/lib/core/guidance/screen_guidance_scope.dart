import 'package:flutter/material.dart';

import '../localization/language_provider.dart';
import 'ai_guidance_service.dart';
import 'screen_context.dart';

/// Declarative wrapper that registers a screen's [ScreenContextData]
/// on mount/update, speaks a concise one-time session intro, and cleans up on dispose.
class ScreenGuidanceScope extends StatefulWidget {
  final ScreenContextData contextData;
  final bool speakOnEnter;
  final Widget child;

  const ScreenGuidanceScope({
    super.key,
    required this.contextData,
    this.speakOnEnter = true,
    required this.child,
  });

  @override
  State<ScreenGuidanceScope> createState() => _ScreenGuidanceScopeState();
}

class _ScreenGuidanceScopeState extends State<ScreenGuidanceScope> {
  final ScreenContextController _controller = ScreenContextController();
  final AiGuidanceService _guide = AiGuidanceService();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _controller.registerContext(widget.contextData);
      if (widget.speakOnEnter) {
        final lang = LanguageProvider.of(context).aiVoiceLangCode;
        _guide.speakScreenIntroIfNeeded(
          screenId: widget.contextData.screenId,
          langCode: lang,
        );
      }
    });
  }

  @override
  void didUpdateWidget(covariant ScreenGuidanceScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (oldWidget.contextData.screenId != widget.contextData.screenId) {
        _controller.unregisterContext(oldWidget.contextData.screenId);
        _controller.registerContext(widget.contextData);
        if (widget.speakOnEnter) {
          final lang = LanguageProvider.of(context).aiVoiceLangCode;
          _guide.speakScreenIntroIfNeeded(
            screenId: widget.contextData.screenId,
            langCode: lang,
          );
        }
      } else {
        _controller.updateContext(widget.contextData);
      }
    });
  }

  @override
  void dispose() {
    _controller.unregisterContext(widget.contextData.screenId);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
