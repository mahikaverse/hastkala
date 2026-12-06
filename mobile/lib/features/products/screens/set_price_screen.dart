import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/guidance/guidance.dart';
import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/localization/language_provider.dart';
import '../../../core/services/tts_service.dart';
import '../../../core/widgets/catalogue_step_header.dart';
import '../models/product_draft.dart';
import '../widgets/draft_image_widget.dart';
import 'ready_to_publish_screen.dart';
import 'voice_step1_details_screen.dart';
import 'voice_step2_quantity_screen.dart';
import 'voice_step3_story_screen.dart';

class SetPriceScreen extends StatefulWidget {
  final ProductDraft draft;

  const SetPriceScreen({super.key, required this.draft});

  @override
  State<SetPriceScreen> createState() => _SetPriceScreenState();
}

class _SetPriceScreenState extends State<SetPriceScreen> {
  late final TextEditingController _priceController;
  final FocusNode _focusNode = FocusNode();
  final TtsService _ttsService = TtsService();

  @override
  void initState() {
    super.initState();
    final initialPrice = widget.draft.expectedPrice ?? widget.draft.price ?? 700;
    _priceController = TextEditingController(text: '$initialPrice');
    _ttsService.initialize();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _playGuidance();
    });
  }

  void _playGuidance() {
    if (!mounted) return;
    final lang = LanguageProvider.of(context);
    final voiceLang = lang.aiVoiceLangCode;
    final text = lang.getTtsGuidance('setPriceTtsGuidance');
    _ttsService.speak(text, language: voiceLang);
  }

  @override
  void dispose() {
    _ttsService.stop();
    _priceController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onCheckPrice() {
    final entered = int.tryParse(_priceController.text.trim());
    if (entered == null || entered <= 0) {
      final lang = LanguageProvider.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(lang.t('invalidPrice'))),
      );
      return;
    }

    _ttsService.stop();
    widget.draft.expectedPrice = entered;
    widget.draft.price = entered;

    Navigator.pushNamed(
      context,
      '/ai-price-assistant',
      arguments: widget.draft,
    );
  }

  Widget _buildProductSummary() {
    final path = widget.draft.imagePath;
    final lang = LanguageProvider.of(context);
    final Widget imageWidget = (path != null && path.isNotEmpty)
        ? DraftImageWidget(
            imagePath: path,
            allImages: widget.draft.allImages,
            fit: BoxFit.cover,
            placeholder: _placeholderImage(),
          )
        : _placeholderImage();

    return Container(
      padding: const EdgeInsets.all(AppDimensions.md),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
        border: Border.all(color: AppColors.borderLight),
        boxShadow: [
          BoxShadow(
            color: AppColors.brown.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppDimensions.radiusSM),
            child: SizedBox(width: 56, height: 56, child: imageWidget),
          ),
          const SizedBox(width: AppDimensions.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.draft.productName ?? lang.t('productFallback'),
                  style: AppTextStyles.titleMedium.copyWith(color: AppColors.charcoal),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 3),
                Text(
                  widget.draft.craft ?? widget.draft.material ?? lang.t('traditionalCraft'),
                  style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _placeholderImage() {
    return Container(
      color: AppColors.warmBeige,
      child: const Icon(Icons.image_outlined, color: AppColors.textSecondary, size: 28),
    );
  }

  void _onStepTapped(int targetStep) {
    if (targetStep == 4) return;
    _ttsService.stop();
    if (targetStep == 1) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => VoiceStep1DetailsScreen(draft: widget.draft)));
    } else if (targetStep == 2) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => VoiceStep2QuantityScreen(draft: widget.draft)));
    } else if (targetStep == 3) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => VoiceStep3StoryScreen(draft: widget.draft)));
    } else if (targetStep == 5) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => ReadyToPublishScreen(draft: widget.draft)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = LanguageProvider.of(context);
    return ScreenGuidanceScope(
      speakOnEnter: false,
      contextData: ScreenContextData(
        route: AppRoutes.setPrice,
        screenId: 'set_price',
        title: lang.t('setYourPrice'),
        purpose: 'Enter expected selling price and check AI market price recommendation.',
        currentStep: 'Step 4 of ${widget.draft.isReadyMade ? 4 : 5}',
        formState: {'expectedPrice': widget.draft.expectedPrice ?? widget.draft.price},
      ),
      child: Scaffold(
      backgroundColor: AppColors.background,
      body: GestureDetector(
        onHorizontalDragEnd: (details) {
          final velocity = details.primaryVelocity ?? 0;
          if (velocity > 250) {
            _ttsService.stop();
            Navigator.of(context).pop();
          } else if (velocity < -250) {
            _onCheckPrice();
          }
        },
        child: Column(
          children: [
            CatalogueStepHeader(
              currentStep: 4,
              productType: widget.draft.productType,
              customTitle: lang.t('setYourPrice'),
              onBack: () {
                _ttsService.stop();
                Navigator.of(context).pop();
              },
              onStepTapped: _onStepTapped,
              onReplayGuidance: _playGuidance,
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppDimensions.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const SizedBox(height: AppDimensions.md),
              _buildProductSummary(),
              const SizedBox(height: AppDimensions.xxl),

              // Title
              Text(
                lang.t('howMuchSell'),
                style: AppTextStyles.headlineMedium.copyWith(
                  color: AppColors.charcoal,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppDimensions.sm),

              // Subtitle
              Text(
                lang.t('tellUsPrice'),
                style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppDimensions.xxxl),

              // Large ₹ input field
              Container(
                padding: const EdgeInsets.symmetric(horizontal: AppDimensions.xl, vertical: AppDimensions.lg),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(AppDimensions.radiusLG),
                  border: Border.all(color: AppColors.terracotta.withValues(alpha: 0.3)),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.terracotta.withValues(alpha: 0.05),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '₹',
                      style: AppTextStyles.displayLarge.copyWith(
                        color: AppColors.terracotta,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(width: AppDimensions.sm),
                    IntrinsicWidth(
                      child: TextField(
                        controller: _priceController,
                        focusNode: _focusNode,
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.center,
                        style: AppTextStyles.displayLarge.copyWith(
                          color: AppColors.terracotta,
                          fontWeight: FontWeight.bold,
                        ),
                        decoration: InputDecoration(
                          border: InputBorder.none,
                          hintText: lang.t('priceHint'),
                          hintStyle: TextStyle(color: AppColors.warmBeige),
                          contentPadding: EdgeInsets.zero,
                          isDense: true,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppDimensions.md),
              Text(
                lang.t('examplePrice'),
                style: AppTextStyles.caption.copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: AppDimensions.xxl),

              // Reassurance info
              Container(
                padding: const EdgeInsets.symmetric(horizontal: AppDimensions.lg, vertical: AppDimensions.md),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
                  border: Border.all(color: AppColors.borderLight),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline, size: 18, color: AppColors.mustardGold),
                    const SizedBox(width: AppDimensions.sm),
                    Expanded(
                      child: Text(
                        lang.t('aiCheckPrice'),
                        style: AppTextStyles.bodySmall.copyWith(color: AppColors.charcoal),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppDimensions.xxxl),

              // Button: Check Price
              SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton(
                  onPressed: _onCheckPrice,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.terracotta,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
                    ),
                    elevation: 0,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.auto_awesome, size: 20, color: Colors.white),
                      const SizedBox(width: AppDimensions.sm),
                      Text(
                        lang.t('checkPrice'),
                        style: AppTextStyles.buttonLarge.copyWith(color: Colors.white),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }
}
