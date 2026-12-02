import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_dimensions.dart';
import '../../app/theme/app_text_styles.dart';
import '../localization/language_provider.dart';
import 'dual_language_selector_sheet.dart';
import 'voice_mute_button.dart';

/// Top bar header and interactive step progress indicator for all steps in
/// Hastkala's AI-powered dynamic catalogue creation workflow.
class CatalogueStepHeader extends StatelessWidget {
  final int currentStep; // 1 to 5
  final String? productType;
  final VoidCallback? onBack;
  final ValueChanged<int>? onStepTapped;
  final VoidCallback? onReplayGuidance;
  final bool showBackButton;
  final String? customTitle;

  const CatalogueStepHeader({
    super.key,
    required this.currentStep,
    this.productType,
    this.onBack,
    this.onStepTapped,
    this.onReplayGuidance,
    this.showBackButton = true,
    this.customTitle,
  });

  static Future<void> showAiVoiceLanguageSelector(BuildContext context) {
    return DualLanguageSelectorSheet.show(context);
  }

  @override
  Widget build(BuildContext context) {
    final lang = LanguageProvider.of(context);
    final voiceLang = lang.currentAiVoiceLanguage;

    final steps = [
      lang.t('stepProgressDetails'),
      lang.t('stepProgressQuantity'),
      lang.t('stepProgressStory'),
      lang.t('stepProgressPrice'),
      lang.t('stepProgressPreview'),
    ];

    return Container(
      color: AppColors.brown,
      child: SafeArea(
        bottom: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Top Navigation & Action Row
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  if (showBackButton)
                    IconButton(
                      icon: const Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.cream, size: 20),
                      onPressed: onBack ?? () => Navigator.of(context).pop(),
                      tooltip: 'Back',
                    )
                  else
                    const SizedBox(width: 48),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          customTitle ?? lang.t('hastkalaAiStudio'),
                          style: AppTextStyles.titleMedium.copyWith(
                            color: AppColors.cream,
                            fontWeight: FontWeight.bold,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (productType != null && productType!.isNotEmpty)
                          Container(
                            margin: const EdgeInsets.only(top: 2),
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.terracotta.withValues(alpha: 0.28),
                              borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
                            ),
                            child: Text(
                              productType!,
                              style: AppTextStyles.caption.copyWith(
                                color: AppColors.cream,
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),

                  // Synchronized AI Voice Language Selector Button
                  InkWell(
                    onTap: () => showAiVoiceLanguageSelector(context),
                    borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: AppColors.cream.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
                        border: Border.all(color: AppColors.cream.withValues(alpha: 0.3)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.record_voice_over_rounded, color: AppColors.cream, size: 14),
                          const SizedBox(width: 6),
                          Text(
                            voiceLang.nativeName,
                            style: AppTextStyles.caption.copyWith(
                              color: AppColors.cream,
                              fontWeight: FontWeight.w700,
                              fontSize: 11,
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(Icons.arrow_drop_down_rounded, color: AppColors.cream, size: 16),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  const VoiceMuteButton(color: AppColors.cream),
                  if (onReplayGuidance != null)
                    IconButton(
                      icon: const Icon(Icons.volume_up_rounded, color: AppColors.cream, size: 20),
                      onPressed: onReplayGuidance,
                      tooltip: 'Replay AI voice guidance',
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
            ),

            // Clickable 5-step progress indicator
            Container(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Row(
                children: List.generate(steps.length * 2 - 1, (index) {
                  if (index.isOdd) {
                    final stepBefore = (index ~/ 2) + 1;
                    final isDone = stepBefore < currentStep;
                    return Expanded(
                      child: Container(
                        height: 2,
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        color: isDone
                            ? AppColors.terracotta
                            : AppColors.cream.withValues(alpha: 0.25),
                      ),
                    );
                  }

                  final stepNum = (index ~/ 2) + 1;
                  final isActive = stepNum == currentStep;
                  final isCompleted = stepNum < currentStep;

                  return GestureDetector(
                    onTap: onStepTapped != null ? () => onStepTapped!(stepNum) : null,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isActive
                                ? AppColors.terracotta
                                : (isCompleted
                                    ? AppColors.oliveGreen
                                    : AppColors.cream.withValues(alpha: 0.2)),
                            border: isActive
                                ? Border.all(color: AppColors.cream, width: 1.5)
                                : null,
                          ),
                          child: Center(
                            child: isCompleted
                                ? const Icon(Icons.check_rounded, color: Colors.white, size: 14)
                                : Text(
                                    '$stepNum',
                                    style: TextStyle(
                                      color: isActive
                                          ? Colors.white
                                          : AppColors.cream.withValues(alpha: 0.75),
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          steps[stepNum - 1],
                          style: TextStyle(
                            color: isActive
                                ? AppColors.cream
                                : AppColors.cream.withValues(alpha: 0.7),
                            fontSize: 10,
                            fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
