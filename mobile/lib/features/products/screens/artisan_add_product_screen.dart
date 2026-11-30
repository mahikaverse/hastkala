import 'package:flutter/material.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/localization/language_provider.dart';
import '../models/product_draft.dart';

class ArtisanAddProductScreen extends StatefulWidget {
  const ArtisanAddProductScreen({super.key});

  @override
  State<ArtisanAddProductScreen> createState() => _ArtisanAddProductScreenState();
}

class _ArtisanAddProductScreenState extends State<ArtisanAddProductScreen> {
  bool _isProcessing = false;
  String? _statusMessage;
  bool _hasOpenedCamera = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_hasOpenedCamera) {
        _hasOpenedCamera = true;
        _openCamera();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && mounted && Navigator.canPop(context)) {
          Navigator.pop(context);
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: SafeArea(
          child: _isProcessing
              ? _buildProcessingState()
              : const SizedBox.shrink(),
        ),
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
                color: AppColors.countryRubble.withValues(alpha: 0.35),
                shape: BoxShape.circle,
              ),
              child: const SizedBox(
                width: 40,
                height: 40,
                child: CircularProgressIndicator(
                  strokeWidth: 3,
                  valueColor: AlwaysStoppedAnimation(AppColors.umbra),
                ),
              ),
            ),
            const SizedBox(height: AppDimensions.xl),
            Text(
              _statusMessage ?? lang.t('processing'),
              style: AppTextStyles.titleMedium.copyWith(color: AppColors.umbra),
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

  void _openCamera() async {
    final result = await Navigator.pushNamed(context, AppRoutes.customCamera);
    if (!mounted) return;

    if (result != null) {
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
          return;
        }
      } else if (result is String) {
        _navigateToImageStudio(result);
        return;
      }
    }

    // Camera was closed, cancelled or back pressed -> return directly to previous screen
    if (mounted && Navigator.canPop(context)) {
      Navigator.pop(context);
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

    if (result == null) {
      // User pressed back from AI image studio -> return to previous screen
      if (mounted && Navigator.canPop(context)) {
        Navigator.pop(context);
      }
      return;
    }

    if (result is Map<String, dynamic>) {
      final String? returnedPath = (result['primaryImagePath'] ?? result['imagePath']) as String?;
      final List<String>? allPaths = (result['allImagePaths'] as List<dynamic>?)?.map((e) => e.toString()).toList();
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
          size: finalSize,
          voiceLanguage: lang.currentAiVoiceLanguage.speechLocale,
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
        return;
      }
    }

    // If result was not valid, return cleanly
    if (mounted && Navigator.canPop(context)) {
      Navigator.pop(context);
    }
  }
}
