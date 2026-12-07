import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../localization/language_provider.dart';
import 'dual_language_selector_sheet.dart';

/// Compact language selector pill matching the Seller dashboard header style.
/// Opens [DualLanguageSelectorSheet] on tap.
class LanguageSelectorButton extends StatelessWidget {
  const LanguageSelectorButton({super.key});

  @override
  Widget build(BuildContext context) {
    final lang = LanguageProvider.of(context);
    return GestureDetector(
      key: const ValueKey('language_selector_button'),
      onTap: () => DualLanguageSelectorSheet.show(context),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: AppColors.brown.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.language_rounded, size: 18, color: AppColors.brown),
            const SizedBox(width: 4),
            Text(
              lang.currentLanguage.nativeName,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppColors.brown,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
