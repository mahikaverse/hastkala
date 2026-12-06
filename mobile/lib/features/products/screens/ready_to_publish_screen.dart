import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/guidance/guidance.dart';
import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/localization/language_provider.dart';
import '../../../core/services/data_service.dart';
import '../../../core/services/tts_service.dart';
import '../../../core/widgets/catalogue_step_header.dart';
import '../models/product_draft.dart';
import '../widgets/draft_image_widget.dart';
import 'set_price_screen.dart';
import 'voice_step1_details_screen.dart';
import 'voice_step2_quantity_screen.dart';
import 'voice_step3_story_screen.dart';

class ReadyToPublishScreen extends StatefulWidget {
  final ProductDraft draft;

  const ReadyToPublishScreen({super.key, required this.draft});

  @override
  State<ReadyToPublishScreen> createState() => _ReadyToPublishScreenState();
}

class _ReadyToPublishScreenState extends State<ReadyToPublishScreen> {
  bool _isPublishing = false;
  final TtsService _ttsService = TtsService();

  @override
  void initState() {
    super.initState();
    _ttsService.initialize();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _playGuidance();
    });
  }

  void _playGuidance() {
    if (!mounted) return;
    final lang = LanguageProvider.of(context);
    final voiceLang = lang.aiVoiceLangCode;
    final text = lang.getTtsGuidance('readyToPublishTtsGuidance');
    _ttsService.speak(text, language: voiceLang);
  }

  void _onStepTapped(int targetStep) {
    if (targetStep == 5) return;
    _ttsService.stop();
    if (targetStep == 1) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => VoiceStep1DetailsScreen(draft: widget.draft)));
    } else if (targetStep == 2) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => VoiceStep2QuantityScreen(draft: widget.draft)));
    } else if (targetStep == 3) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => VoiceStep3StoryScreen(draft: widget.draft)));
    } else if (targetStep == 4) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => SetPriceScreen(draft: widget.draft)));
    }
  }

  @override
  void dispose() {
    _ttsService.stop();
    super.dispose();
  }

  String _valOrDash(String? val) {
    final trimmed = val?.trim() ?? '';
    return trimmed.isEmpty ? '—' : trimmed;
  }

  String _boolOrDash(bool? val) {
    if (val == null) return '—';
    return val ? 'Yes' : 'No';
  }

  Widget _buildImageWidget(String path) {
    return DraftImageWidget(
      imagePath: path,
      allImages: widget.draft.allImages,
      fit: BoxFit.cover,
      placeholder: _buildPlaceholder(),
    );
  }

  Widget _buildImage() {
    final path = widget.draft.imagePath;
    if (path != null && path.isNotEmpty) {
      return _buildImageWidget(path);
    }
    return _buildPlaceholder();
  }

  String _formatSpecLabel(String key) {
    return key
        .replaceAll('_', ' ')
        .split(' ')
        .where((w) => w.isNotEmpty)
        .map((w) => w[0].toUpperCase() + w.substring(1))
        .join(' ');
  }

  Widget _buildPlaceholder() {
    return Container(
      color: AppColors.warmBeige,
      child: const Icon(Icons.image, color: AppColors.textSecondary, size: 40),
    );
  }

  Future<void> _handleSaveAsDraft() async {
    if (_isPublishing) return;
    setState(() => _isPublishing = true);
    _ttsService.stop();
    try {
      await DataService().publishProductDraft(widget.draft, isPublished: false);
      if (!mounted) return;
      final lang = LanguageProvider.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(lang.t('saveAsDraft')),
          backgroundColor: AppColors.oliveGreen,
        ),
      );
      Navigator.of(context).pushNamedAndRemoveUntil(
        AppRoutes.myProducts,
        (route) => route.isFirst,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isPublishing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to save draft: $e')),
      );
    }
  }

  Future<void> _handlePublish() async {
    if (_isPublishing) return;
    _ttsService.stop();
    setState(() => _isPublishing = true);
    final lang = LanguageProvider.of(context);

    try {
      await DataService().publishProductDraft(widget.draft);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(lang.t('productPublished')),
            backgroundColor: AppColors.oliveGreen,
          ),
        );
        Navigator.of(context).pushNamedAndRemoveUntil(
          AppRoutes.myProducts,
          (route) => route.isFirst,
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Note: Product saved locally. Error syncing: $e'),
            backgroundColor: AppColors.terracotta,
          ),
        );
        Navigator.of(context).pushNamedAndRemoveUntil(
          AppRoutes.myProducts,
          (route) => route.isFirst,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isPublishing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final draft = widget.draft;
    final lang = LanguageProvider.of(context);

    return ScreenGuidanceScope(
      speakOnEnter: false,
      contextData: ScreenContextData(
        route: AppRoutes.readyToPublish,
        screenId: 'ready_to_publish',
        title: 'Ready to Publish',
        purpose: 'Review all product images, details, story, and final price before publishing.',
        currentStep: 'Step ${draft.isReadyMade ? 4 : 5} of ${draft.isReadyMade ? 4 : 5}',
        formState: {
          'productName': draft.productName ?? '',
          'price': draft.price,
          'imageCount': draft.allImages.length,
        },
      ),
      child: Scaffold(
      backgroundColor: AppColors.background,
      body: GestureDetector(
        onHorizontalDragEnd: (details) {
          final velocity = details.primaryVelocity ?? 0;
          if (velocity > 250) {
            _ttsService.stop();
            Navigator.of(context).pop();
          }
        },
        child: Column(
          children: [
            CatalogueStepHeader(
              currentStep: 5,
              productType: draft.productType,
              onBack: () {
                _ttsService.stop();
                Navigator.of(context).pop();
              },
              onStepTapped: _onStepTapped,
              onReplayGuidance: _playGuidance,
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppDimensions.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
              // Hero Product Card with Image(s), Badges & Final Price
              Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.borderLight),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.brown.withValues(alpha: 0.06),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(AppDimensions.md),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: SizedBox(
                              width: 100,
                              height: 100,
                              child: _buildImage(),
                            ),
                          ),
                          const SizedBox(width: AppDimensions.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: (draft.isReadyMade ? AppColors.brown : AppColors.oliveGreen)
                                            .withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Text(
                                        draft.productType ?? 'Handmade',
                                        style: AppTextStyles.caption.copyWith(
                                          color: draft.isReadyMade ? AppColors.brown : AppColors.oliveGreen,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    if (draft.category != null && draft.category!.isNotEmpty)
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: AppColors.terracotta.withValues(alpha: 0.1),
                                          borderRadius: BorderRadius.circular(20),
                                        ),
                                        child: Text(
                                          draft.category!,
                                          style: AppTextStyles.caption.copyWith(
                                            color: AppColors.terracotta,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  draft.productName ?? lang.t('productFallback'),
                                  style: AppTextStyles.titleMedium.copyWith(
                                    color: AppColors.charcoal,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  draft.price != null ? '₹${draft.price}' : '₹---',
                                  style: AppTextStyles.titleLarge.copyWith(
                                    color: AppColors.terracotta,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                if ((draft.artisanName ?? '').isNotEmpty || (draft.location ?? draft.artisanLocation ?? '').isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    [
                                      if ((draft.artisanName ?? '').isNotEmpty) draft.artisanName!,
                                      if ((draft.artisanLocation ?? draft.location ?? '').isNotEmpty)
                                        (draft.artisanLocation ?? draft.location!),
                                    ].join(' • '),
                                    style: AppTextStyles.caption.copyWith(color: AppColors.textSecondary),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (draft.allImages.length > 1)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppDimensions.md,
                          0,
                          AppDimensions.md,
                          AppDimensions.md,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'All Product Photos (${draft.allImages.length})',
                              style: AppTextStyles.caption.copyWith(
                                fontWeight: FontWeight.w700,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            SizedBox(
                              height: 60,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                itemCount: draft.allImages.length,
                                separatorBuilder: (_, __) => const SizedBox(width: 8),
                                itemBuilder: (_, idx) => GestureDetector(
                                  onTap: () => DraftImageWidget.openGalleryPreview(
                                    context,
                                    images: draft.allImages,
                                    initialIndex: idx,
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: SizedBox(
                                      width: 60,
                                      height: 60,
                                      child: DraftImageWidget.buildRawImage(
                                        draft.allImages[idx],
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (draft.allImages.length > 1) ...[
                      const Divider(height: 1),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(AppDimensions.md, 10, AppDimensions.md, 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Photos (${draft.allImages.length})',
                              style: AppTextStyles.caption.copyWith(
                                color: AppColors.textSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 8),
                            SizedBox(
                              height: 56,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                itemCount: draft.allImages.length,
                                separatorBuilder: (_, _) => const SizedBox(width: 8),
                                itemBuilder: (_, idx) => ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: SizedBox(
                                    width: 56,
                                    height: 56,
                                    child: _buildImageWidget(draft.allImages[idx]),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppDimensions.lg),
              _buildPreviewSection(
                title: lang.t('stepProgressDetails'),
                icon: Icons.inventory_2_outlined,
                onEdit: () => _onStepTapped(1),
                rows: [
                  _PreviewRow(lang.t('productName'), _valOrDash(draft.productName)),
                  _PreviewRow(lang.t('selectProductType'), _valOrDash(draft.productType ?? 'Handmade')),
                  _PreviewRow(lang.t('category'), _valOrDash(draft.category)),
                  if (draft.isReadyMade) ...[
                    _PreviewRow(lang.t('brandName'), _valOrDash(draft.brand)),
                    _PreviewRow(lang.t('supplierDetails'), _valOrDash(draft.supplierDetails)),
                  ] else
                    _PreviewRow(lang.t('craftTechnique'), _valOrDash(draft.craft)),
                  _PreviewRow(lang.t('material'), _valOrDash(draft.material)),
                  _PreviewRow(lang.t('colors'), _valOrDash(draft.color)),
                  _PreviewRow(lang.t('sizeDimensions'), _valOrDash(draft.size)),
                  _PreviewRow(lang.t('weight'), _valOrDash(draft.weight)),
                  ...draft.categorySpecs.entries
                      .map((e) => _PreviewRow(_formatSpecLabel(e.key), _valOrDash(e.value))),
                ],
              ),
              const SizedBox(height: AppDimensions.md),
              _buildPreviewSection(
                title: lang.t('stepProgressQuantity'),
                icon: Icons.warehouse_outlined,
                onEdit: () => _onStepTapped(2),
                rows: [
                  _PreviewRow(lang.t('readyStockQty'), draft.quantity != null ? '${draft.quantity}' : '—'),
                  if (draft.isReadyMade) ...[
                    _PreviewRow(lang.t('minOrderQty'), draft.minOrderQuantity != null ? '${draft.minOrderQuantity}' : '—'),
                    _PreviewRow(lang.t('restockingTime'), _valOrDash(draft.restockingTime)),
                    _PreviewRow(lang.t('reorderAvailable'), _boolOrDash(draft.reorderAvailable)),
                  ] else ...[
                    _PreviewRow(lang.t('productionCapacity'), _valOrDash(draft.productionCapacity)),
                    _PreviewRow(lang.t('makingTime'), _valOrDash(draft.makingTime)),
                    _PreviewRow(lang.t('makingProcess'), _valOrDash(draft.makingProcess)),
                  ],
                  _PreviewRow(lang.t('customOrders'), _boolOrDash(draft.customizationAvailable)),
                  _PreviewRow(lang.t('bulkOrders'), _boolOrDash(draft.bulkOrderAvailable)),
                ],
              ),
              const SizedBox(height: AppDimensions.md),
              _buildPreviewSection(
                title: draft.isReadyMade ? lang.t('productBrandDescription') : lang.t('stepProgressStory'),
                icon: Icons.auto_stories_outlined,
                onEdit: () => _onStepTapped(3),
                rows: [
                  _PreviewRow(lang.t('description'), _valOrDash(draft.description)),
                  if (draft.isHandmade) ...[
                    _PreviewRow(lang.t('craftOriginHeritage'), _valOrDash(draft.craftStory)),
                    _PreviewRow(lang.t('culturalSignificance'), _valOrDash(draft.culturalSignificance)),
                  ],
                  _PreviewRow(lang.t('location'), _valOrDash(draft.location)),
                  _PreviewRow(lang.t('artisanName'), _valOrDash(draft.artisanName)),
                  if (draft.isHandmade)
                    _PreviewRow(lang.t('craft'), _valOrDash(draft.artisanCraft)),
                  _PreviewRow(lang.t('artisanLocation'), _valOrDash(draft.artisanLocation)),
                  _PreviewRow(lang.t('artisanIntro'), _valOrDash(draft.artisanIntro)),
                ],
              ),
              const SizedBox(height: AppDimensions.md),
              _buildPreviewSection(
                title: lang.t('stepProgressPrice'),
                icon: Icons.currency_rupee_rounded,
                onEdit: () => _onStepTapped(4),
                rows: [
                  _PreviewRow('Final Price', draft.price != null ? '₹${draft.price}' : '—'),
                ],
              ),
              const SizedBox(height: AppDimensions.xl),
              Text(
                lang.t('checklist'),
                style: AppTextStyles.titleLarge,
              ),
              const SizedBox(height: AppDimensions.md),
              _buildCheckItem(
                lang.t('productDetails'),
                completed: (draft.productName ?? '').isNotEmpty,
              ),
              _buildCheckItem(
                lang.t('enhancedPhoto'),
                completed: (draft.imagePath ?? '').isNotEmpty,
              ),
              _buildCheckItem(
                lang.t('descriptionLabel'),
                completed: (draft.description ?? '').isNotEmpty,
              ),
              if (draft.isHandmade)
                _buildCheckItem(
                  lang.t('craftStory'),
                  completed: (draft.craftStory ?? '').isNotEmpty,
                ),
              _buildCheckItem(
                lang.t('stepProgressPrice'),
                completed: draft.price != null && draft.price! > 0,
              ),
              const SizedBox(height: AppDimensions.xxl),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isPublishing ? null : _handlePublish,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.terracotta,
                    foregroundColor: AppColors.cream,
                    padding: const EdgeInsets.symmetric(
                      vertical: AppDimensions.md,
                      horizontal: AppDimensions.lg,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
                    ),
                    elevation: 0,
                  ),
                  child: _isPublishing
                      ? const SizedBox(
                          height: 22,
                          width: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            valueColor: AlwaysStoppedAnimation<Color>(AppColors.cream),
                          ),
                        )
                      : Text(
                          lang.t('publishProduct'),
                          style: AppTextStyles.buttonLarge.copyWith(
                            color: AppColors.cream,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: AppDimensions.md),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: _isPublishing ? null : _handleSaveAsDraft,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.brown,
                    side: const BorderSide(color: AppColors.border),
                    padding: const EdgeInsets.symmetric(
                      vertical: AppDimensions.md,
                      horizontal: AppDimensions.lg,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
                    ),
                  ),
                  child: Text(
                    lang.t('saveAsDraft'),
                    style: AppTextStyles.buttonMedium.copyWith(
                      color: AppColors.brown,
                    ),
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

  Widget _buildPreviewSection({
    required String title,
    required IconData icon,
    required VoidCallback onEdit,
    required List<_PreviewRow> rows,
  }) {
    if (rows.isEmpty) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderLight),
        boxShadow: [
          BoxShadow(
            color: AppColors.brown.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppDimensions.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: AppColors.terracotta.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(icon, size: 16, color: AppColors.terracotta),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      title,
                      style: AppTextStyles.titleSmall.copyWith(
                        fontWeight: FontWeight.bold,
                        color: AppColors.brown,
                      ),
                    ),
                  ],
                ),
                TextButton.icon(
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined, size: 15, color: AppColors.terracotta),
                  label: Text(
                    LanguageProvider.of(context).t('edit'),
                    style: const TextStyle(color: AppColors.terracotta, fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                ),
              ],
            ),
            const Divider(height: 16),
            ...rows.map(
              (r) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 125,
                      child: Text(
                        r.label,
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        r.value,
                        style: AppTextStyles.bodySmall.copyWith(
                          color: r.value == '—' ? AppColors.textSecondary : AppColors.charcoal,
                          height: 1.35,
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
    );
  }

  Widget _buildCheckItem(String label, {bool completed = true}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppDimensions.sm),
      child: Row(
        children: [
          Icon(
            completed ? Icons.check_circle : Icons.radio_button_unchecked,
            color: completed ? AppColors.oliveGreen : AppColors.textSecondary,
            size: 20,
          ),
          const SizedBox(width: AppDimensions.sm),
          Text(
            label,
            style: AppTextStyles.bodyMedium.copyWith(
              color: completed ? AppColors.charcoal : AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _PreviewRow {
  final String label;
  final String value;
  const _PreviewRow(this.label, this.value);
}
