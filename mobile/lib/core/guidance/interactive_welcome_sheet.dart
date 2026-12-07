import 'dart:ui';

import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../localization/language_provider.dart';
import '../services/tts_service.dart';
import 'ai_guidance_service.dart';
import 'audio_lines_icon.dart';
import 'guidance_button_grid.dart';
import 'guidance_scripts.dart';
import 'screen_context.dart';
import 'voice_intent_router.dart';

class WelcomeOption {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const WelcomeOption({
    required this.icon,
    required this.label,
    required this.onTap,
  });
}

/// Centered voice-first overview styled in HastKala's clean cream & terracotta
/// palette, allowing the user to tap a feature button OR speak to choose.
class InteractiveWelcomeSheet {
  InteractiveWelcomeSheet._();

  static void showIfNeeded({
    required BuildContext context,
    required bool isSeller,
    required List<WelcomeOption> options,
  }) {
    final controller = ScreenContextController();
    if (controller.welcomeShownThisSession) return;
    controller.markWelcomeShown();

    final langCode = LanguageProvider.of(context).aiVoiceLangCode;
    AiGuidanceService().speakRoleWelcome(
      isSeller: isSeller,
      langCode: langCode,
    );

    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Voice Guide',
      barrierColor: Colors.black.withValues(alpha: 0.55),
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (_, _, _) => Center(
        child: _WelcomeVoiceDialog(
          isSeller: isSeller,
          options: options,
        ),
      ),
      transitionBuilder: (_, anim, _, child) {
        final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutBack);
        final sigma = 6.0 * anim.value;
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
          child: FadeTransition(
            opacity: anim,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.92, end: 1.0).animate(curved),
              child: child,
            ),
          ),
        );
      },
    );
  }
}

class _WelcomeVoiceDialog extends StatefulWidget {
  final bool isSeller;
  final List<WelcomeOption> options;

  const _WelcomeVoiceDialog({
    required this.isSeller,
    required this.options,
  });

  @override
  State<_WelcomeVoiceDialog> createState() => _WelcomeVoiceDialogState();
}

class _WelcomeVoiceDialogState extends State<_WelcomeVoiceDialog> {
  final ScreenContextController _ctx = ScreenContextController();
  final AiGuidanceService _guide = AiGuidanceService();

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

  Future<void> _toggleMic(String displayLang, String voiceLang) async {
    if (_guide.isListening) {
      final result = await _guide.stopAndProcessVoiceQuestion(
        displayLangCode: displayLang,
        voiceLangCode: voiceLang,
      );
      if (!mounted) return;
      if (result.type == GuidanceIntentType.goBack) {
        Navigator.pop(context);
        return;
      }
      if ((result.type == GuidanceIntentType.navigate ||
              result.type == GuidanceIntentType.faqMatch) &&
          result.targetRoute != null) {
        Navigator.pop(context);
        _ctx.navigatorKey.currentState?.pushNamed(result.targetRoute!);
      }
    } else {
      await _guide.startVoiceQuestion(
        langCode: voiceLang,
        onPartialTranscript: (_) {},
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = LanguageProvider.of(context);
    final displayLang = lang.langCode;
    final voiceLang = lang.aiVoiceLangCode;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 360,
          maxHeight: MediaQuery.of(context).size.height * 0.85,
        ),
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: AppColors.borderLight, width: 1.5),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.18),
                blurRadius: 28,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    ValueListenableBuilder<bool>(
                      valueListenable: TtsService.isMutedNotifier,
                      builder: (_, isMuted, _) => IconButton(
                        tooltip: isMuted ? 'Unmute' : 'Mute',
                        style: IconButton.styleFrom(
                          backgroundColor: AppColors.cream,
                        ),
                        icon: Icon(
                          isMuted
                              ? Icons.volume_off_rounded
                              : Icons.volume_up_rounded,
                          color: AppColors.brown,
                          size: 20,
                        ),
                        onPressed: () => TtsService().toggleMute(),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.cream,
                      ),
                      icon: const Icon(
                        Icons.close_rounded,
                        color: AppColors.brown,
                        size: 20,
                      ),
                      onPressed: () {
                        AiGuidanceService().stopSpeaking();
                        Navigator.pop(context);
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                GestureDetector(
                  onTap: () => _toggleMic(displayLang, voiceLang),
                  child: Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: _guide.isListening
                            ? const [
                                AppColors.oliveGreen,
                                Color(0xFF3E5221),
                              ]
                            : const [
                                AppColors.terracotta,
                                AppColors.terracottaDark,
                              ],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: (_guide.isListening
                                  ? AppColors.oliveGreen
                                  : AppColors.terracotta)
                              .withValues(alpha: 0.32),
                          blurRadius: 18,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Center(
                      child: _guide.isThinking
                          ? const SizedBox(
                              width: 28,
                              height: 28,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: Colors.white,
                              ),
                            )
                          : const AudioLinesIcon(
                              size: 36,
                              color: Colors.white,
                            ),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                GuidanceButtonGrid(
                  items: widget.options
                      .map(
                        (opt) => GuideGridItem(
                          label: opt.label,
                          icon: opt.icon,
                          onTap: () {
                            Navigator.pop(context);
                            opt.onTap();
                          },
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.brown,
                          backgroundColor: AppColors.cream,
                          side: const BorderSide(color: AppColors.border),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: () => AiGuidanceService().speakRoleWelcome(
                          isSeller: widget.isSeller,
                          langCode: voiceLang,
                        ),
                        icon: const Icon(Icons.replay_rounded, size: 18),
                        label: Text(
                          GuidanceScripts.uiText('replay', displayLang),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _guide.isListening
                              ? AppColors.oliveGreen
                              : AppColors.terracotta,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: () => _toggleMic(displayLang, voiceLang),
                        icon: Icon(
                          _guide.isListening
                              ? Icons.stop_rounded
                              : Icons.mic_rounded,
                          size: 18,
                        ),
                        label: Text(
                          _guide.isListening
                              ? GuidanceScripts.uiText('listening', displayLang)
                              : GuidanceScripts.uiText('askByVoice', displayLang),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
