import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../localization/language_provider.dart';
import '../services/tts_service.dart';
import 'ai_guidance_service.dart';
import 'guidance_scripts.dart';
import 'guidance_spotlight_overlay.dart';
import 'screen_context.dart';
import 'voice_intent_router.dart';

/// Global non-intrusive AI voice assistant overlay mounted at app root.
class GlobalAiAssistantOverlay extends StatefulWidget {
  final Widget child;
  const GlobalAiAssistantOverlay({super.key, required this.child});

  @override
  State<GlobalAiAssistantOverlay> createState() =>
      _GlobalAiAssistantOverlayState();
}

class _GlobalAiAssistantOverlayState extends State<GlobalAiAssistantOverlay> {
  final ScreenContextController _ctx = ScreenContextController();
  final AiGuidanceService _guide = AiGuidanceService();
  bool _sheetOpen = false;

  @override
  void initState() {
    super.initState();
    _ctx.addListener(_onChanged);
    _guide.addListener(_onChanged);
  }

  @override
  void dispose() {
    _ctx.removeListener(_onChanged);
    _guide.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  void _openAssistantSheet() {
    if (_sheetOpen) return;
    final navContext = _ctx.navigatorKey.currentContext;
    if (navContext == null) return;
    _sheetOpen = true;
    showModalBottomSheet<void>(
      context: navContext,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => const _AiAssistantSheet(),
    ).whenComplete(() {
      _sheetOpen = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final screen = _ctx.currentContext;
    final showPill = screen != null && screen.screenId != 'splash';

    return Stack(
      children: [
        widget.child,
        const GuidanceSpotlightOverlay(),
        if (showPill)
          Positioned(
            right: 14,
            bottom: 84,
            child: ValueListenableBuilder<bool>(
              valueListenable: TtsService.isMutedNotifier,
              builder: (context, isMuted, _) {
                return Material(
                  color: Colors.transparent,
                  child: GestureDetector(
                    onTap: _openAssistantSheet,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.brown,
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(
                          color: _guide.isListening
                              ? AppColors.mustardGold
                              : AppColors.terracotta,
                          width: 1.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.2),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _guide.isListening
                                ? Icons.graphic_eq_rounded
                                : (isMuted
                                    ? Icons.volume_off_rounded
                                    : Icons.record_voice_over_rounded),
                            color: AppColors.mustardGold,
                            size: 18,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            GuidanceScripts.uiText(
                              'assistantTitle',
                              LanguageProvider.of(context).aiVoiceLangCode,
                            ).split(' ').last,
                            style: const TextStyle(
                              color: AppColors.cream,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}

class _AiAssistantSheet extends StatefulWidget {
  const _AiAssistantSheet();

  @override
  State<_AiAssistantSheet> createState() => _AiAssistantSheetState();
}

class _AiAssistantSheetState extends State<_AiAssistantSheet> {
  final ScreenContextController _ctx = ScreenContextController();
  final AiGuidanceService _guide = AiGuidanceService();
  String _partialTranscript = '';
  GuidanceIntentResult? _pendingNavIntent;

  @override
  void initState() {
    super.initState();
    _guide.addListener(_refresh);
  }

  @override
  void dispose() {
    _guide.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  Future<void> _toggleMic(String langCode) async {
    if (_guide.isListening) {
      final result =
          await _guide.stopAndProcessVoiceQuestion(langCode: langCode);
      if (!mounted) return;
      _handleIntentResult(result, langCode);
    } else {
      setState(() {
        _partialTranscript = '';
        _pendingNavIntent = null;
      });
      await _guide.startVoiceQuestion(
        langCode: langCode,
        onPartialTranscript: (text) {
          if (mounted) setState(() => _partialTranscript = text);
        },
      );
    }
  }

  void _handleIntentResult(GuidanceIntentResult result, String langCode) {
    if (result.type == GuidanceIntentType.goBack) {
      Navigator.pop(context);
      final nav = _ctx.navigatorKey.currentState;
      if (nav != null && nav.canPop()) nav.pop();
      return;
    }
    if (result.type == GuidanceIntentType.navigate &&
        result.targetRoute != null) {
      if (result.requiresConfirmation) {
        setState(() => _pendingNavIntent = result);
      } else {
        Navigator.pop(context);
        _ctx.navigatorKey.currentState?.pushNamed(result.targetRoute!);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = LanguageProvider.of(context);
    final voiceLang = lang.aiVoiceLangCode;
    final screen = _ctx.currentContext;
    final introText = screen != null
        ? GuidanceScripts.screenIntro(screen.screenId, voiceLang)
        : '';
    final displayMsg = _guide.lastSpokenMessage.isNotEmpty
        ? _guide.lastSpokenMessage
        : (introText.isNotEmpty ? introText : (screen?.purpose ?? ''));

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(
                  Icons.auto_awesome,
                  color: AppColors.terracotta,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    screen?.title ??
                        GuidanceScripts.uiText('assistantTitle', voiceLang),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.brown,
                    ),
                  ),
                ),
                ValueListenableBuilder<bool>(
                  valueListenable: TtsService.isMutedNotifier,
                  builder: (_, isMuted, _) => IconButton(
                    icon: Icon(
                      isMuted
                          ? Icons.volume_off_rounded
                          : Icons.volume_up_rounded,
                      color: AppColors.brown,
                    ),
                    onPressed: () => TtsService().toggleMute(),
                  ),
                ),
              ],
            ),
            if (_guide.statusNotice != null) ...[
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.mustardGold.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _guide.statusNotice!,
                  style: const TextStyle(fontSize: 12, color: AppColors.brown),
                ),
              ),
            ],
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.cream,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.borderLight),
              ),
              child: Text(
                _guide.isListening
                    ? (_partialTranscript.isNotEmpty
                        ? _partialTranscript
                        : GuidanceScripts.uiText('listening', voiceLang))
                    : displayMsg,
                style: const TextStyle(
                  fontSize: 13.5,
                  color: AppColors.charcoal,
                  height: 1.4,
                ),
              ),
            ),
            if (_pendingNavIntent != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.terracotta.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.terracotta),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        GuidanceScripts.uiText('confirmNavigate', voiceLang),
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          color: AppColors.brown,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () =>
                          setState(() => _pendingNavIntent = null),
                      child: Text(GuidanceScripts.uiText('cancelBtn', voiceLang)),
                    ),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.terracotta,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () {
                        final route = _pendingNavIntent!.targetRoute!;
                        Navigator.pop(context);
                        _ctx.navigatorKey.currentState?.pushNamed(route);
                      },
                      child: Text(GuidanceScripts.uiText('openBtn', voiceLang)),
                    ),
                  ],
                ),
              ),
            ],
            if (screen != null && screen.availableActions.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: screen.availableActions.take(6).map((action) {
                  return ActionChip(
                    avatar: const Icon(
                      Icons.touch_app_rounded,
                      size: 15,
                      color: AppColors.terracotta,
                    ),
                    label: Text(
                      action.label,
                      style: const TextStyle(fontSize: 12),
                    ),
                    backgroundColor: AppColors.surface,
                    side: const BorderSide(color: AppColors.border),
                    onPressed: () async {
                      Navigator.pop(context);
                      if (action.targetKey != null) {
                        await _ctx.highlightAction(action.id);
                      }
                      await _guide.speak(
                        action.description,
                        langCode: voiceLang,
                      );
                    },
                  );
                }).toList(),
              ),
            ],
            const SizedBox(height: 14),
            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: () => _guide.replayCurrent(langCode: voiceLang),
                  icon: const Icon(Icons.replay_rounded, size: 18),
                  label: Text(GuidanceScripts.uiText('replay', voiceLang)),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    _guide.highlightNextStep(langCode: voiceLang);
                  },
                  icon: const Icon(Icons.lightbulb_outline_rounded, size: 18),
                  label:
                      Text(GuidanceScripts.uiText('highlightNext', voiceLang)),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: _guide.isListening
                    ? AppColors.error
                    : AppColors.terracotta,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed:
                  _guide.isThinking ? null : () => _toggleMic(voiceLang),
              icon: Icon(
                _guide.isListening ? Icons.stop_rounded : Icons.mic_rounded,
              ),
              label: Text(
                _guide.isListening
                    ? GuidanceScripts.uiText('listening', voiceLang)
                    : GuidanceScripts.uiText('askByVoice', voiceLang),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
