import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../localization/language_provider.dart';
import 'ai_guidance_service.dart';
import 'guidance_scripts.dart';
import 'screen_context.dart';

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

/// Interactive role-aware welcome sheet shown once per session on Home screens.
/// Speaks a natural welcome in the selected AI voice language and presents
/// clickable options mapped to actual existing features.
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

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        final voiceLang = LanguageProvider.of(ctx).aiVoiceLangCode;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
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
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.terracotta.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.record_voice_over_rounded,
                        color: AppColors.terracotta,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        GuidanceScripts.uiText('welcomeOptions', voiceLang),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppColors.brown,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.replay_rounded, color: AppColors.brown),
                      onPressed: () => AiGuidanceService().speakRoleWelcome(
                        isSeller: isSeller,
                        langCode: voiceLang,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  GuidanceScripts.roleWelcome(isSeller, voiceLang),
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: options.map((opt) {
                    return ActionChip(
                      avatar: Icon(opt.icon, size: 16, color: AppColors.terracotta),
                      label: Text(
                        opt.label,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.brown,
                        ),
                      ),
                      backgroundColor: AppColors.cream,
                      side: const BorderSide(color: AppColors.border),
                      onPressed: () {
                        Navigator.pop(ctx);
                        opt.onTap();
                      },
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
