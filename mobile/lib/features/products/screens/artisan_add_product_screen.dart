import 'package:flutter/material.dart';

import '../../../app/router.dart';
import '../../../core/guidance/guidance.dart';
import '../../../core/localization/language_provider.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_text_styles.dart';
import '../models/product_draft.dart';

class ArtisanAddProductScreen extends StatefulWidget {
  const ArtisanAddProductScreen({super.key});

  @override
  State<ArtisanAddProductScreen> createState() => _ArtisanAddProductScreenState();
}

class _ArtisanAddProductScreenState extends State<ArtisanAddProductScreen> {
  bool _isProcessing = false;
  String? _statusMessage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _openImageWorkflow());
  }

  @override
  Widget build(BuildContext context) {
    return ScreenGuidanceScope(
      speakOnEnter: false,
      contextData: ScreenContextData(
        route: AppRoutes.artisanAddProduct,
        screenId: 'artisan_add_product',
        title: 'Add Product',
        purpose: 'Start Smart Product Photography Workflow to capture or upload photos.',
        currentStep: _isProcessing ? 'Preparing photos' : 'Waiting for photo workflow',
      ),
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: SafeArea(
          child: Column(
            children: [
              _buildHeader(),
              Expanded(
                child: _isProcessing
                    ? _buildProcessingState()
                    : _buildWaitingForPhoto(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    final lang = LanguageProvider.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppDimensions.lg,
        vertical: AppDimensions.md,
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          ),
          Expanded(
            child: Text(
              lang.t('addYourCraft'),
              style: AppTextStyles.titleLarge.copyWith(color: AppColors.charcoal),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWaitingForPhoto() {
    final lang = LanguageProvider.of(context);
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 100,
            height: 100,
            decoration: BoxDecoration(
              color: AppColors.terracotta.withValues(alpha: 0.1),
              shape: BoxShape.circle,
              border: Border.all(
                color: AppColors.terracotta.withValues(alpha: 0.3),
                width: 2,
              ),
            ),
            child: Icon(
              Icons.camera_alt_rounded,
              color: AppColors.terracotta,
              size: 44,
            ),
          ),
          const SizedBox(height: AppDimensions.xl),
          Text(
            lang.t('openingCamera'),
            style: AppTextStyles.titleMedium.copyWith(color: AppColors.charcoal),
          ),
          const SizedBox(height: AppDimensions.sm),
          Text(
            lang.t('takePhotoOfCraft'),
            style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: AppDimensions.xxl),
          SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation(AppColors.terracotta),
            ),
          ),
          const SizedBox(height: AppDimensions.xxl),
          GestureDetector(
            onTap: _openImageWorkflow,
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppDimensions.xl,
                vertical: AppDimensions.md,
              ),
              decoration: BoxDecoration(
                color: AppColors.terracotta,
                borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.camera_alt, color: AppColors.cream, size: 18),
                  const SizedBox(width: AppDimensions.sm),
                  Text(
                    lang.t('openCamera'),
                    style: AppTextStyles.buttonMedium.copyWith(color: AppColors.cream),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProcessingState() {
    final lang = LanguageProvider.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppDimensions.xxl),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: AppColors.warmBeige.withValues(alpha: 0.5),
                shape: BoxShape.circle,
              ),
              child: const SizedBox(
                width: 40,
                height: 40,
                child: CircularProgressIndicator(
                  strokeWidth: 3,
                  valueColor: AlwaysStoppedAnimation(AppColors.terracotta),
                ),
              ),
            ),
            const SizedBox(height: AppDimensions.xl),
            Text(
              _statusMessage ?? lang.t('processing'),
              style: AppTextStyles.titleMedium.copyWith(color: AppColors.charcoal),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppDimensions.sm),
            Text(
              lang.t('pleaseWait'),
              style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openImageWorkflow() async {
    final result = await Navigator.pushNamed(context, AppRoutes.imageWorkflow);
    if (!mounted) return;
    if (result == null) {
      Navigator.pop(context);
      return;
    }
    if (result is Map<String, dynamic>) {
      final urls = (result['approvedImageUrls'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .where((e) => e.isNotEmpty)
          .toList();
      if (urls.isNotEmpty) {
        final lang = LanguageProvider.of(context);
        final prodName = result['productName']?.toString().trim();
        final cat = result['category']?.toString().trim();
        final dims = result['dimensions'];
        String? sizeStr;
        if (dims is Map && dims.isNotEmpty) {
          final unit = dims['dimension_unit']?.toString() ?? 'cm';
          final parts = <String>[];
          if (dims['length_cm'] != null) parts.add('L: ${dims['length_cm']} $unit');
          if (dims['width_cm'] != null) parts.add('W: ${dims['width_cm']} $unit');
          if (dims['height_cm'] != null) parts.add('H: ${dims['height_cm']} $unit');
          if (parts.isNotEmpty) sizeStr = parts.join(' × ');
        }
        final draft = ProductDraft(
          imagePath: urls.first,
          additionalImages: urls.length > 1 ? urls.sublist(1) : const [],
          useEnhanced: true,
          productName: (prodName != null && prodName.isNotEmpty) ? prodName : null,
          category: (cat != null && cat.isNotEmpty) ? cat : null,
          size: sizeStr,
          voiceLanguage: lang.currentAiVoiceLanguage.speechLocale,
        );
        Navigator.pushReplacementNamed(
          context,
          AppRoutes.tellAboutProduct,
          arguments: draft,
        );
        return;
      }
    }
    Navigator.pop(context);
  }

  // ignore: unused_element
  void _openCamera() async {
    final result = await Navigator.pushNamed(context, AppRoutes.customCamera);
    if (!mounted) return;
    if (result == null) {
      Navigator.pop(context);
      return;
    }
    if (result is Map<String, dynamic>) {
        final String? imagePath = result['imagePath'] as String?;
        final double? height = result['heightValue'] is num
            ? (result['heightValue'] as num).toDouble()
            : null;
        final String? heightStr = result['height'] as String?;
        if (imagePath != null) {
          _navigateToImageStudio(
            imagePath,
            detectedHeight: height,
            heightStr: heightStr,
          );
        }
      } else if (result is String) {
        _navigateToImageStudio(result);
      }
  }

  void _navigateToImageStudio(
    String imagePath, {
    double? detectedHeight,
    String? heightStr,
  }) async {
    if (!mounted) return;

    final lang = LanguageProvider.of(context);
    setState(() {
      _isProcessing = true;
      _statusMessage = lang.t('enhancingPhoto');
    });

    final result = await Navigator.pushNamed(
      context,
      AppRoutes.aiImageStudio,
      arguments: imagePath,
    );

    if (!mounted) return;

    if (result != null && result is Map<String, dynamic>) {
      if (result['retake'] == true) {
        setState(() {
          _isProcessing = false;
          _statusMessage = null;
        });
        return;
      }
      final String? returnedPath =
          (result['primaryImagePath'] ?? result['imagePath']) as String?;
      final List<String>? allPaths = (result['allImagePaths'] as List<dynamic>?)
          ?.map((e) => e.toString())
          .toList();
      final bool useEnhanced = result['useEnhanced'] == true;

      if (returnedPath != null) {
        final String? finalSize = heightStr ??
            (detectedHeight != null
                ? '${detectedHeight.toStringAsFixed(1)} cm'
                : null);

        final draft = ProductDraft(
          imagePath: returnedPath,
          additionalImages: allPaths != null && allPaths.length > 1
              ? allPaths.sublist(1)
              : const [],
          useEnhanced: useEnhanced,
          voiceLanguage: lang.currentAiVoiceLanguage.speechLocale,
          size: finalSize,
        );

        setState(() {
          _statusMessage = lang.t('preparingVoice');
        });

        Navigator.pushReplacementNamed(
          context,
          AppRoutes.tellAboutProduct,
          arguments: draft,
        ).then((_) {
          if (mounted) {
            setState(() {
              _isProcessing = false;
              _statusMessage = null;
            });
          }
        });
      } else {
        setState(() {
          _isProcessing = false;
          _statusMessage = null;
        });
      }
    } else {
      setState(() {
        _isProcessing = false;
        _statusMessage = null;
      });
    }
  }
}
