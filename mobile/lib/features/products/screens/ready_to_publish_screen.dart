import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/localization/language_provider.dart';
import '../../../core/services/data_service.dart';
import '../../../core/services/tts_service.dart';
import '../../../core/widgets/catalogue_step_header.dart';
import '../models/product_draft.dart';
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
  int _selectedImageIndex = 0;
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

  @override
  void dispose() {
    _ttsService.stop();
    super.dispose();
  }

  Future<void> _navigateToStep(int step) async {
    _ttsService.stop();
    Widget screen;
    switch (step) {
      case 1:
        screen = VoiceStep1DetailsScreen(draft: widget.draft);
        break;
      case 2:
        screen = VoiceStep2QuantityScreen(draft: widget.draft);
        break;
      case 3:
        screen = VoiceStep3StoryScreen(draft: widget.draft);
        break;
      case 4:
        screen = SetPriceScreen(draft: widget.draft);
        break;
      default:
        return;
    }

    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => screen),
    );
    if (mounted) {
      setState(() {});
    }
  }

  void _showEditOptionsSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          decoration: const BoxDecoration(
            color: Color(0xFFF5F4F7),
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
                        color: const Color(0xFFBAC8E0),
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
                          color: const Color(0xFF2563EB).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.edit_note_rounded, color: Color(0xFF2563EB), size: 22),
                      ),
                      const SizedBox(width: 12),
                      const Text(
                        'Select Section to Edit',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1F1F1F),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _buildSheetEditTile(
                    step: 1,
                    title: 'Step 1: Basic Specifications',
                    subtitle: 'Category, Product Type, Name, Material, Colors',
                    icon: Icons.tune_rounded,
                  ),
                  _buildSheetEditTile(
                    step: 2,
                    title: 'Step 2: Inventory & Stock Details',
                    subtitle: 'Units in Stock, MOQ, Making/Restock Time',
                    icon: Icons.inventory_2_outlined,
                  ),
                  _buildSheetEditTile(
                    step: 3,
                    title: 'Step 3: Craftsmanship & Origin Details',
                    subtitle: 'Artisan Story, Supplier, Country of Origin',
                    icon: Icons.history_edu_rounded,
                  ),
                  _buildSheetEditTile(
                    step: 4,
                    title: 'Step 4: Pricing Breakdown',
                    subtitle: 'Listing Price, Expected Price, AI Strategy',
                    icon: Icons.payments_outlined,
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSheetEditTile({
    required int step,
    required String title,
    required String subtitle,
    required IconData icon,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFBAC8E0).withValues(alpha: 0.7)),
      ),
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: const Color(0xFFEBDBD3),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: const Color(0xFF1F1F1F), size: 18),
        ),
        title: Text(title, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: Color(0xFF1F1F1F))),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
        trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: Color(0xFF1F1F1F)),
        onTap: () {
          Navigator.pop(context);
          _navigateToStep(step);
        },
      ),
    );
  }

  Future<void> _handlePublish() async {
    if (_isPublishing) return;
    _ttsService.stop();
    setState(() => _isPublishing = true);

    try {
      await DataService().publishProductDraft(widget.draft);

      if (mounted) {
        Navigator.of(context).pushNamed(
          '/publish-success',
          arguments: widget.draft,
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
        Navigator.of(context).pushNamed(
          '/publish-success',
          arguments: widget.draft,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isPublishing = false);
      }
    }
  }

  Widget _buildSingleImage(String? path) {
    if (path == null || path.isEmpty) {
      return _buildPlaceholder();
    }
    if (path.startsWith('data:')) {
      final base64Str = path.contains(',') ? path.split(',').last : path;
      try {
        return Image.memory(base64Decode(base64Str), fit: BoxFit.contain);
      } catch (_) {
        return _buildPlaceholder();
      }
    } else {
      final file = File(path);
      if (file.existsSync()) {
        return Image.file(file, fit: BoxFit.contain);
      }
    }
    return _buildPlaceholder();
  }

  Widget _buildPlaceholder() {
    return Container(
      color: const Color(0xFFEBDBD3),
      child: const Center(
        child: Icon(Icons.image_outlined, color: Color(0xFF8F917C), size: 48),
      ),
    );
  }

  Widget _buildImageGallery(List<String> images) {
    if (images.isEmpty) {
      return Container(
        height: 200,
        width: double.infinity,
        decoration: BoxDecoration(
          color: const Color(0xFFEBDBD3),
          borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
          border: Border.all(color: const Color(0xFFBAC8E0)),
        ),
        child: _buildPlaceholder(),
      );
    }

    final activePath = (_selectedImageIndex < images.length)
        ? images[_selectedImageIndex]
        : images.first;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Main Active Image Showcase
        Container(
          height: 220,
          width: double.infinity,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
            border: Border.all(color: const Color(0xFFBAC8E0)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
                child: SizedBox(
                  width: double.infinity,
                  height: 220,
                  child: _buildSingleImage(activePath),
                ),
              ),
              Positioned(
                bottom: 8,
                right: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1F1F1F).withValues(alpha: 0.75),
                    borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
                  ),
                  child: Text(
                    '${_selectedImageIndex + 1} of ${images.length}',
                    style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ),

        // Thumbnail row if multiple images exist
        if (images.length > 1) ...[
          const SizedBox(height: 10),
          SizedBox(
            height: 60,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: images.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, idx) {
                final isSelected = idx == _selectedImageIndex;
                return GestureDetector(
                  onTap: () => setState(() => _selectedImageIndex = idx),
                  child: Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isSelected ? const Color(0xFF2563EB) : const Color(0xFFBAC8E0),
                        width: isSelected ? 2.2 : 1,
                      ),
                      boxShadow: isSelected
                          ? [
                              BoxShadow(
                                color: const Color(0xFF2563EB).withValues(alpha: 0.25),
                                blurRadius: 4,
                              )
                            ]
                          : null,
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: _buildSingleImage(images[idx]),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildSectionCard({
    required String title,
    required IconData icon,
    required int step,
    required List<Widget> children,
  }) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: AppDimensions.md),
      padding: const EdgeInsets.all(AppDimensions.md),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
        border: Border.all(color: const Color(0xFFBAC8E0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: const Color(0xFFEBDBD3),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Icon(icon, color: const Color(0xFF1F1F1F), size: 16),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1F1F1F),
                  ),
                ),
              ),
              InkWell(
                onTap: () => _navigateToStep(step),
                borderRadius: BorderRadius.circular(4),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF5F4F7),
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: const Color(0xFFBAC8E0)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.edit, size: 12, color: Color(0xFF1F1F1F)),
                      const SizedBox(width: 4),
                      Text(
                        'Edit',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF1F1F1F),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Divider(height: 1, color: Color(0xFFF5F4F7)),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value, {bool isHighlighted = false, bool isFullText = false}) {
    if (value.trim().isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: isFullText
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 3),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF5F4F7),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    value,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: Color(0xFF1F1F1F),
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 130,
                  child: Text(
                    label,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    value,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: isHighlighted ? FontWeight.bold : FontWeight.w500,
                      color: isHighlighted ? const Color(0xFF2563EB) : const Color(0xFF1F1F1F),
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final draft = widget.draft;
    final lang = LanguageProvider.of(context);
    final allImgs = draft.allImages;

    return Scaffold(
      backgroundColor: const Color(0xFFF5F4F7),
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragEnd: (details) {
          if (details.primaryVelocity != null && details.primaryVelocity! > 250) {
            Navigator.pop(context);
          }
        },
        child: Column(
          children: [
            CatalogueStepHeader(
              currentStep: 5,
              productType: widget.draft.productType,
              onBack: () => Navigator.pop(context),
              onStepTapped: _navigateToStep,
              onReplayGuidance: _playGuidance,
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppDimensions.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Multi-Image Gallery Showcase
                    _buildImageGallery(allImgs),
                    const SizedBox(height: AppDimensions.lg),

                    // Section 1: Basic Specifications
                    _buildSectionCard(
                      title: 'Basic Specifications',
                      icon: Icons.tune_rounded,
                      step: 1,
                      children: [
                        _buildDetailRow('Product Name', draft.productName ?? lang.t('productFallback'), isHighlighted: true),
                        _buildDetailRow('Category', draft.category ?? 'Not specified'),
                        _buildDetailRow('Product Type', draft.productType ?? 'Handmade'),
                        if (draft.material != null && draft.material!.isNotEmpty)
                          _buildDetailRow('Material', draft.material!),
                        if (draft.color != null && draft.color!.isNotEmpty)
                          _buildDetailRow('Color', draft.color!),
                        if (draft.size != null && draft.size!.isNotEmpty)
                          _buildDetailRow('Size', draft.size!),
                        if (draft.weight != null && draft.weight!.isNotEmpty)
                          _buildDetailRow('Weight', draft.weight!),
                        if (draft.description != null && draft.description!.isNotEmpty)
                          _buildDetailRow('Description', draft.description!, isFullText: true),
                      ],
                    ),

                    // Section 2: Inventory & Stock Details
                    _buildSectionCard(
                      title: 'Inventory & Stock Details',
                      icon: Icons.inventory_2_outlined,
                      step: 2,
                      children: [
                        _buildDetailRow('Units in Stock', draft.quantity != null ? '${draft.quantity} units' : 'Not set', isHighlighted: true),
                        if (draft.minOrderQuantity != null)
                          _buildDetailRow('Min Order Qty (MOQ)', '${draft.minOrderQuantity} units'),
                        if (draft.productionCapacity != null && draft.productionCapacity!.isNotEmpty)
                          _buildDetailRow('Production Capacity', draft.productionCapacity!),
                        if (draft.makingTime != null && draft.makingTime!.isNotEmpty)
                          _buildDetailRow('Making Time', draft.makingTime!),
                        if (draft.restockingTime != null && draft.restockingTime!.isNotEmpty)
                          _buildDetailRow('Restocking Time', draft.restockingTime!),
                        if (draft.leadTime != null && draft.leadTime!.isNotEmpty)
                          _buildDetailRow('Lead Time', draft.leadTime!),
                        _buildDetailRow('Customization', draft.customizationAvailable == true ? 'Available on request' : 'Standard catalog item'),
                        _buildDetailRow('Bulk Orders', draft.bulkOrderAvailable == true ? 'Accepted' : 'Single orders only'),
                      ],
                    ),

                    // Section 3: Craftsmanship / Supplier & Origin Details
                    _buildSectionCard(
                      title: draft.isHandmade
                          ? 'Craftsmanship & Heritage'
                          : (draft.isReadyMade ? 'Brand & Supplier Details' : 'Import & Sourcing Details'),
                      icon: draft.isHandmade
                          ? Icons.handyman_outlined
                          : (draft.isReadyMade ? Icons.storefront_outlined : Icons.local_shipping_outlined),
                      step: 3,
                      children: [
                        if (draft.isHandmade) ...[
                          if (draft.craft != null && draft.craft!.isNotEmpty)
                            _buildDetailRow('Craft Technique', draft.craft!),
                          if (draft.makingProcess != null && draft.makingProcess!.isNotEmpty)
                            _buildDetailRow('Making Process', draft.makingProcess!, isFullText: true),
                          if (draft.artisanIntro != null && draft.artisanIntro!.isNotEmpty)
                            _buildDetailRow('Artisan Intro', draft.artisanIntro!),
                          if (draft.location != null && draft.location!.isNotEmpty)
                            _buildDetailRow('Origin Region', draft.location!),
                          if (draft.culturalSignificance != null && draft.culturalSignificance!.isNotEmpty)
                            _buildDetailRow('Cultural Value', draft.culturalSignificance!),
                          if (draft.craftStory != null && draft.craftStory!.isNotEmpty)
                            _buildDetailRow('Artisan Story', draft.craftStory!, isFullText: true),
                        ] else if (draft.isReadyMade) ...[
                          if (draft.brand != null && draft.brand!.isNotEmpty)
                            _buildDetailRow('Brand Name', draft.brand!),
                          if (draft.supplierDetails != null && draft.supplierDetails!.isNotEmpty)
                            _buildDetailRow('Supplier / Distributor', draft.supplierDetails!),
                          if (draft.warehouseLocation != null && draft.warehouseLocation!.isNotEmpty)
                            _buildDetailRow('Warehouse Hub', draft.warehouseLocation!),
                          _buildDetailRow('Reorder Support', draft.reorderAvailable == true ? 'Active reordering available' : 'Limited inventory run'),
                        ] else ...[
                          if (draft.countryOfOrigin != null && draft.countryOfOrigin!.isNotEmpty)
                            _buildDetailRow('Country of Origin', draft.countryOfOrigin!),
                          if (draft.sourcingLocation != null && draft.sourcingLocation!.isNotEmpty)
                            _buildDetailRow('Sourcing Hub', draft.sourcingLocation!),
                          if (draft.productGrade != null && draft.productGrade!.isNotEmpty)
                            _buildDetailRow('Grade / Spec', draft.productGrade!),
                          if (draft.warehouseLocation != null && draft.warehouseLocation!.isNotEmpty)
                            _buildDetailRow('Import Warehouse', draft.warehouseLocation!),
                          if (draft.supplierDetails != null && draft.supplierDetails!.isNotEmpty)
                            _buildDetailRow('Importer Details', draft.supplierDetails!),
                        ],
                      ],
                    ),

                    // Section 4: Pricing Breakdown
                    _buildSectionCard(
                      title: 'Pricing Breakdown',
                      icon: Icons.payments_outlined,
                      step: 4,
                      children: [
                        _buildDetailRow(
                          'Listing Price',
                          draft.price != null ? '₹${draft.price}' : (draft.expectedPrice != null ? '₹${draft.expectedPrice}' : '₹---'),
                          isHighlighted: true,
                        ),
                        if (draft.expectedPrice != null)
                          _buildDetailRow('Target Base Price', '₹${draft.expectedPrice}'),
                        if (draft.suggestedPrice != null)
                          _buildDetailRow('AI Optimal Price', '₹${draft.suggestedPrice}'),
                        _buildDetailRow('Marketplace Fee Margin', 'Included in optimized net payout'),
                        if (draft.pricingRationale != null && draft.pricingRationale!.isNotEmpty)
                          _buildDetailRow('AI Pricing Rationale', draft.pricingRationale!, isFullText: true),
                      ],
                    ),

                    const SizedBox(height: AppDimensions.sm),

                    // Action Buttons
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton(
                        onPressed: _isPublishing ? null : _handlePublish,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF1F1F1F),
                          foregroundColor: const Color(0xFFF5F4F7),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppDimensions.radiusFull)),
                          elevation: 2,
                        ),
                        child: _isPublishing
                            ? const SizedBox(
                                height: 22,
                                width: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                ),
                              )
                            : Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(Icons.check_circle_outline, size: 20),
                                  const SizedBox(width: 8),
                                  Text(
                                    lang.t('publishProduct'),
                                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                                  ),
                                ],
                              ),
                      ),
                    ),
                    const SizedBox(height: AppDimensions.md),

                    // Edit Details action button
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: OutlinedButton(
                        onPressed: _showEditOptionsSheet,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF1F1F1F),
                          side: const BorderSide(color: Color(0xFFBAC8E0), width: 1.5),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppDimensions.radiusFull)),
                        ),
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.edit_note_rounded, size: 20),
                            SizedBox(width: 8),
                            Text(
                              'Edit Product Details',
                              style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppDimensions.sm),

                    // Save as Draft
                    SizedBox(
                      width: double.infinity,
                      height: 44,
                      child: TextButton(
                        onPressed: () {
                          Navigator.of(context).pushNamedAndRemoveUntil(
                            AppRoutes.manageProducts,
                            (route) => route.isFirst,
                          );
                        },
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.textSecondary,
                        ),
                        child: Text(
                          lang.t('saveAsDraft'),
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppDimensions.lg),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
