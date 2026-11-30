import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_dimensions.dart';
import '../../app/theme/app_text_styles.dart';
import '../localization/language_provider.dart';
import '../services/tts_service.dart';

/// Top bar header and step progress indicator for all steps in the catalogue creation workflow.
/// Provides:
/// 1. Synchronized AI Assistant Voice Language selector button (linked to global LanguageProvider).
/// 2. Interactive visual step progress indicator (Details -> Quantity -> Story -> Pricing -> Preview).
/// 3. Back button with consistent handling.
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

  static void showAiVoiceLanguageSelector(BuildContext context) {
    final lang = LanguageProvider.of(context);
    final currentCode = lang.aiVoiceLangCode;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          decoration: const BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(AppDimensions.radiusLG)),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.divider,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.terracotta.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.record_voice_over_rounded, color: AppColors.terracotta, size: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              lang.t('aiVoiceLanguage'),
                              style: AppTextStyles.titleMedium.copyWith(
                                fontWeight: FontWeight.bold,
                                color: AppColors.charcoal,
                              ),
                            ),
                            Text(
                              lang.t('voiceAddProductDesc'),
                              style: AppTextStyles.caption.copyWith(color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  ...lang.coreLanguages.map((l) {
                    final isSelected = l.code == currentCode;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? AppColors.terracotta.withValues(alpha: 0.08)
                            : AppColors.surface,
                        borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
                        border: Border.all(
                          color: isSelected ? AppColors.terracotta : AppColors.borderLight,
                          width: isSelected ? 1.5 : 1.0,
                        ),
                      ),
                      child: ListTile(
                        dense: true,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
                        ),
                        leading: CircleAvatar(
                          radius: 16,
                          backgroundColor: isSelected ? AppColors.terracotta : AppColors.divider,
                          child: Text(
                            l.code.toUpperCase(),
                            style: TextStyle(
                              color: isSelected ? Colors.white : AppColors.charcoal,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        title: Text(
                          l.nativeName,
                          style: AppTextStyles.bodyMedium.copyWith(
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                            color: isSelected ? AppColors.terracotta : AppColors.charcoal,
                          ),
                        ),
                        subtitle: Text(l.name, style: AppTextStyles.caption),
                        trailing: isSelected
                            ? const Icon(Icons.check_circle_rounded, color: AppColors.terracotta)
                            : null,
                        onTap: () async {
                          // Stop TTS immediately
                          await TtsService().stop();
                          // Update single global source of truth in LanguageProvider
                          await lang.setAiVoiceLanguage(l.code);
                          if (ctx.mounted) Navigator.pop(ctx);
                        },
                      ),
                    );
                  }),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
        );
      },
    );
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
                          customTitle ?? 'RACK AI Studio',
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
                              color: AppColors.terracotta.withValues(alpha: 0.25),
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
                          const SizedBox(width: 2),
                          const Icon(Icons.arrow_drop_down, color: AppColors.cream, size: 16),
                        ],
                      ),
                    ),
                  ),

                  if (onReplayGuidance != null) ...[
                    const SizedBox(width: 4),
                    IconButton(
                      icon: const Icon(Icons.volume_up_rounded, color: AppColors.cream, size: 20),
                      onPressed: onReplayGuidance,
                      tooltip: 'Replay audio instruction',
                    ),
                  ],
                ],
              ),
            ),

            // Step Progress Row (Interactive Stepper with RACK Palette)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 12),
              child: Row(
                children: List.generate(steps.length, (idx) {
                  final stepNum = idx + 1;
                  final isCurrent = stepNum == currentStep;
                  final isDone = stepNum < currentStep;

                  return Expanded(
                    child: GestureDetector(
                      onTap: () {
                        if (onStepTapped != null) {
                          onStepTapped!(stepNum);
                        } else if (isDone && Navigator.canPop(context)) {
                          final popCount = currentStep - stepNum;
                          for (int p = 0; p < popCount; p++) {
                            if (Navigator.canPop(context)) Navigator.pop(context);
                          }
                        }
                      },
                      behavior: HitTestBehavior.opaque,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              // Left connecting line
                              Expanded(
                                child: Container(
                                  height: 2.5,
                                  color: idx == 0
                                      ? Colors.transparent
                                      : (stepNum <= currentStep
                                          ? AppColors.farmersMarket
                                          : AppColors.cream.withValues(alpha: 0.2)),
                                ),
                              ),
                              // Circle indicator
                              Container(
                                width: 24,
                                height: 24,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: isCurrent
                                      ? AppColors.countryRubble
                                      : (isDone ? AppColors.farmersMarket : Colors.transparent),
                                  border: Border.all(
                                    color: isCurrent
                                        ? AppColors.countryRubble
                                        : (isDone
                                            ? AppColors.farmersMarket
                                            : AppColors.cream.withValues(alpha: 0.35)),
                                    width: 1.8,
                                  ),
                                  boxShadow: isCurrent
                                      ? [
                                          BoxShadow(
                                            color: AppColors.countryRubble.withValues(alpha: 0.4),
                                            blurRadius: 6,
                                          ),
                                        ]
                                      : null,
                                ),
                                child: Center(
                                  child: isDone
                                      ? const Icon(Icons.check, size: 14, color: Colors.white)
                                      : Text(
                                          '$stepNum',
                                          style: TextStyle(
                                            color: isCurrent
                                                ? AppColors.umbra
                                                : AppColors.cream.withValues(alpha: 0.7),
                                            fontSize: 11,
                                            fontWeight: isCurrent ? FontWeight.w900 : FontWeight.w500,
                                          ),
                                        ),
                                ),
                              ),
                              // Right connecting line
                              Expanded(
                                child: Container(
                                  height: 2.5,
                                  color: idx == steps.length - 1
                                      ? Colors.transparent
                                      : (stepNum < currentStep
                                          ? AppColors.farmersMarket
                                          : AppColors.cream.withValues(alpha: 0.2)),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          Text(
                            steps[idx],
                            style: TextStyle(
                              color: isCurrent
                                  ? AppColors.cream
                                  : (isDone
                                      ? AppColors.cream.withValues(alpha: 0.9)
                                      : AppColors.cream.withValues(alpha: 0.45)),
                              fontSize: 10.5,
                              fontWeight: isCurrent ? FontWeight.w800 : (isDone ? FontWeight.w600 : FontWeight.normal),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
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
