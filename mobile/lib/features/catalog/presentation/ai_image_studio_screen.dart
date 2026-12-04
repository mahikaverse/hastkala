import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:image_picker/image_picker.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/localization/language_provider.dart';
import '../../../core/models/product_background.dart';
import '../../../core/services/api_config.dart';
import '../../../core/services/image_composition_service.dart';
import '../../../core/services/tts_service.dart';
import '../../../core/widgets/voice_mute_button.dart';

class AIImageStudioScreen extends StatefulWidget {
  const AIImageStudioScreen({super.key, this.imagePath});

  final String? imagePath;

  @override
  State<AIImageStudioScreen> createState() => _AIImageStudioScreenState();
}

class _AIImageStudioScreenState extends State<AIImageStudioScreen>
    with SingleTickerProviderStateMixin {
  bool _showEnhanced = true;
  bool _showBackgrounds = false;
  bool _isProcessing = true;
  bool _isGeneratingScene = false;
  bool _hasError = false;
  String? _errorMessage;
  String? _activeImagePath;
  String? _enhancedBase64;
  String? _transparentBase64;
  Uint8List? _autoStudioBytes;
  String? _autoSceneBgPath;
  int _sceneSeed = 42;
  String? _detectedCategory;
  String? _recommendedBackgroundId;
  String? _qualityWarning;
  String? _segmentationWarning;
  bool _bgRemovedValid = true;
  List<String> _completedSteps = [];
  int _currentStepIndex = 0;
  bool _hasNavigatedBack = false;
  late AnimationController _scanController;

  // Voice guidance TTS
  final TtsService _ttsService = TtsService();

  final List<String> _processingSteps = [
    'Analyzing your photo...',
    'Cleaning the background...',
    'Improving the lighting...',
    'Cropping for e-commerce...',
    'Finalizing your image...',
  ];

  @override
  void initState() {
    super.initState();
    _scanController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat();
    _ttsService.initialize();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _playGuidance();
    });
    _activeImagePath = widget.imagePath;
    if (_activeImagePath != null) {
      _enhanceImage();
    }
  }

  void _playGuidance() {
    if (!mounted) return;
    final lang = LanguageProvider.of(context);
    final voiceLang = lang.aiVoiceLangCode;
    final text = lang.getTtsGuidance('enhancerTtsGuidance');
    _ttsService.speak(text, language: voiceLang);
  }

  @override
  void dispose() {
    _ttsService.stop();
    _scanController.dispose();
    super.dispose();
  }

  Future<void> _enhanceImage() async {
    if (_activeImagePath == null) return;

    setState(() {
      _isProcessing = true;
      _hasError = false;
      _errorMessage = null;
      _completedSteps = [];
      _currentStepIndex = 0;
    });

    _simulateProgress();

    final stopwatch = Stopwatch()..start();

    try {
      final file = File(_activeImagePath!);
      final bytes = await file.readAsBytes();

      http.StreamedResponse? response;
      for (final host in ApiConfig.candidateUrls) {
        try {
          final uri = Uri.parse('$host/api/ai/enhance-image');
          final request = http.MultipartRequest('POST', uri);
          request.files.add(
            http.MultipartFile.fromBytes(
              'file',
              bytes,
              filename: 'photo.jpg',
              contentType: MediaType('image', 'jpeg'),
            ),
          );
          final res = await request.send().timeout(const Duration(seconds: 15));
          if (res.statusCode == 200) {
            response = res;
            break;
          }
        } catch (_) {
          continue;
        }
      }

      stopwatch.stop();
      final elapsed = stopwatch.elapsedMilliseconds;
      if (elapsed < 1200) {
        await Future.delayed(Duration(milliseconds: 1200 - elapsed));
      }

      if (response != null && response.statusCode == 200) {
        final responseBody = await response.stream.bytesToString();
        final data = jsonDecode(responseBody);
        if (data['success'] == true) {
          final enhancedB64 = data['enhanced_image'] as String?;
          final transparentB64 = data['transparent_image'] as String?;
          final detCat = data['detected_category']?.toString();
          final recBgId = data['recommended_background_id']?.toString();
          final qWarn = data['quality_warning']?.toString();
          final segWarn = data['segmentation_warning']?.toString();
          final bgValid = data['bg_removed_valid'] != false;
          final steps = List<String>.from(data['processing_steps'] ?? []);

          if (!mounted) return;
          setState(() {
            _enhancedBase64 = enhancedB64;
            _transparentBase64 = transparentB64;
            _autoStudioBytes = null;
            _autoSceneBgPath = null;
            _detectedCategory = detCat;
            _recommendedBackgroundId = recBgId;
            _qualityWarning = qWarn ?? segWarn;
            _segmentationWarning = segWarn;
            _bgRemovedValid = bgValid;
            _completedSteps = steps;
            _showEnhanced = true;
            _showBackgrounds = false;
            _isProcessing = false;
          });
          return;
        }
      }
      _setError('Enhancement failed. You can continue with the original.');
    } catch (e) {
      stopwatch.stop();
      _setError('Could not connect to server. You can continue with the original.');
    }
  }

  void _setError(String message) {
    if (mounted) {
      setState(() {
        _isProcessing = false;
        _hasError = true;
        _errorMessage = message;
      });
    }
  }

  void _simulateProgress() async {
    for (int i = 0; i < _processingSteps.length; i++) {
      await Future.delayed(const Duration(milliseconds: 1200));
      if (mounted && _isProcessing) {
        setState(() => _currentStepIndex = i);
      }
    }
  }

  ProductBackground _resolveRecommendedBackground(String? recId, String? cat) {
    if (recId != null && recId.isNotEmpty) {
      final exact = ProductBackground.library.where((b) => b.id == recId);
      if (exact.isNotEmpty) return exact.first;
    }
    final recs = ProductBackground.getRecommended(cat);
    if (recs.isNotEmpty) return recs.first;
    return ProductBackground.defaultBackground;
  }

  Future<void> _generateAISceneWithAI() async {
    if (_transparentBase64 == null || _transparentBase64!.isEmpty) {
      await _openBackgroundStudio(autoHarmonize: true);
      return;
    }
    setState(() => _isGeneratingScene = true);
    try {
      final clean = _transparentBase64!.contains(',')
          ? _transparentBase64!.split(',').last
          : _transparentBase64!;
      final cutoutBytes = base64Decode(clean);
      Uint8List? autoBytes;
      String? autoBgPath;

      final aiScene = await ImageCompositionService().generateAIScene(
        subjectBytes: cutoutBytes,
        category: _detectedCategory ?? '',
        seed: _sceneSeed,
        outputSize: 1080,
      );
      if (aiScene != null && aiScene['generatedBytes'] is Uint8List) {
        autoBytes = aiScene['generatedBytes'] as Uint8List;
        autoBgPath = aiScene['sceneBackgroundPath'] as String?;
      } else {
        final recBg = _resolveRecommendedBackground(
          _recommendedBackgroundId,
          _detectedCategory,
        );
        autoBytes = await ImageCompositionService().harmonizeScene(
          subjectBytes: cutoutBytes,
          background: recBg,
          shadowIntensity: recBg.shadowIntensity,
          outputSize: 1080,
        );
      }

      if (!mounted) return;
      setState(() {
        _isGeneratingScene = false;
        if (autoBytes != null) {
          _autoStudioBytes = autoBytes;
          _autoSceneBgPath = autoBgPath;
          _showEnhanced = true;
          _showBackgrounds = false;
          if (!_completedSteps.contains('AI studio scene added')) {
            _completedSteps = [..._completedSteps, 'AI studio scene added'];
          }
        }
      });
    } catch (_) {
      if (mounted) setState(() => _isGeneratingScene = false);
    }
  }

  Future<void> _approveAutoStudioPhoto() async {
    if (_hasNavigatedBack) return;
    _ttsService.stop();
    if (_autoStudioBytes != null && _activeImagePath != null) {
      Uint8List? cutoutBytes;
      if (_transparentBase64 != null && _transparentBase64!.isNotEmpty) {
        final clean = _transparentBase64!.contains(',')
            ? _transparentBase64!.split(',').last
            : _transparentBase64!;
        cutoutBytes = base64Decode(clean);
      }
      final recBg = _autoSceneBgPath != null
          ? ProductBackground(
              id: 'ai_generated_scene',
              name: 'AI Studio Scene',
              category: BackgroundCategory.studio,
              description: 'AI-generated editorial photography scene',
              colors: const [Color(0xFFD8AE86), Color(0xFF98623E)],
              shadowIntensity: 0.82,
              customImagePath: _autoSceneBgPath,
            )
          : _resolveRecommendedBackground(
              _recommendedBackgroundId,
              _detectedCategory,
            );
      final savedPath = await ImageCompositionService().compositeAndSave(
        originalPath: _activeImagePath!,
        transparentBytes: cutoutBytes,
        preHarmonizedBytes: _autoStudioBytes,
        background: recBg,
        shadowIntensity: recBg.shadowIntensity,
      );
      if (!mounted || _hasNavigatedBack) return;
      _hasNavigatedBack = true;
      Navigator.pop(context, {
        'primaryImagePath': savedPath,
        'allImagePaths': [savedPath],
        'useEnhanced': true,
      });
      return;
    }
    _useEnhancedPhoto();
  }

  Future<void> _openBackgroundStudio({bool autoHarmonize = false}) async {
    _ttsService.stop();
    final result = await Navigator.pushNamed(
      context,
      AppRoutes.productBackgroundStudio,
      arguments: {
        'initialImagePath': _activeImagePath,
        'initialTransparentBase64': _transparentBase64,
        'productCategory': _detectedCategory,
        'recommendedBackgroundId': _recommendedBackgroundId,
        'autoHarmonize': autoHarmonize,
      },
    );
    if (result != null && mounted) {
      if (!_hasNavigatedBack) {
        _hasNavigatedBack = true;
        Navigator.pop(context, result);
      }
    }
  }

  Future<void> _retakePhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Retake or Replace Photo',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.umbra,
                ),
              ),
              const SizedBox(height: 8),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0x1AB84E2F),
                  child: Icon(Icons.camera_alt_rounded, color: AppColors.terracotta),
                ),
                title: const Text('Take Photo (Camera)', style: TextStyle(fontWeight: FontWeight.w600)),
                onTap: () => Navigator.pop(ctx, ImageSource.camera),
              ),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0x1A4A2518),
                  child: Icon(Icons.photo_library_rounded, color: AppColors.brown),
                ),
                title: const Text('Choose from Gallery', style: TextStyle(fontWeight: FontWeight.w600)),
                onTap: () => Navigator.pop(ctx, ImageSource.gallery),
              ),
            ],
          ),
        ),
      ),
    );
    if (source == null || !mounted) return;

    final xFile = await ImagePicker().pickImage(source: source, imageQuality: 95);
    if (xFile == null || !mounted) return;

    setState(() {
      _activeImagePath = xFile.path;
      _autoStudioBytes = null;
      _autoSceneBgPath = null;
      _enhancedBase64 = null;
      _transparentBase64 = null;
      _qualityWarning = null;
    });
    await _enhanceImage();
  }

  void _useEnhancedPhoto() {
    if (_hasNavigatedBack) return;
    _hasNavigatedBack = true;
    _ttsService.stop();
    final useEnhanced = _enhancedBase64 != null;
    final imagePath = useEnhanced ? _enhancedBase64! : _activeImagePath!;
    Navigator.pop(context, {'useEnhanced': useEnhanced, 'imagePath': imagePath});
  }

  void _keepOriginal() {
    if (_hasNavigatedBack) return;
    _hasNavigatedBack = true;
    _ttsService.stop();
    Navigator.pop(context, {'useEnhanced': false, 'imagePath': _activeImagePath});
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_hasNavigatedBack,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && !_hasNavigatedBack) {
          _hasNavigatedBack = true;
          _ttsService.stop();
          Navigator.pop(context, null);
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.brown,
          foregroundColor: AppColors.cream,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
            onPressed: () {
              if (!_hasNavigatedBack) {
                _hasNavigatedBack = true;
                _ttsService.stop();
                Navigator.pop(context, null);
              }
            },
          ),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'AI Image Studio',
                style: AppTextStyles.headlineSmall.copyWith(
                  color: AppColors.cream,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Make your product ready for the market',
                style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.cream.withValues(alpha: 0.7),
                ),
              ),
            ],
          ),
          actions: [
            VoiceMuteButton(
              color: AppColors.cream,
              onReplay: _playGuidance,
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppDimensions.xl),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildImagePreview(),
                    const SizedBox(height: AppDimensions.xxl),
                    if (_isProcessing) ...[
                      _buildProcessingSection(),
                    ] else if (_hasError) ...[
                      _buildErrorBanner(),
                      const SizedBox(height: AppDimensions.xxl),
                      _buildSafetyNote(),
                    ] else ...[
                      _buildSegmentedControl(),
                      const SizedBox(height: AppDimensions.xxl),
                      _buildAIImprovements(),
                      const SizedBox(height: AppDimensions.xl),
                      _buildSafetyNote(),
                    ],
                  ],
                ),
              ),
            ),
            if (!_isProcessing) _buildBottomActions(),
          ],
        ),
      ),
    );
  }

  Widget _buildImagePreview() {
    return Container(
      width: double.infinity,
      height: 320,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppDimensions.radiusLG),
        border: Border.all(
          color: _isProcessing
              ? AppColors.mustardGold.withValues(alpha: 0.4)
              : _showBackgrounds
                  ? AppColors.umbra.withValues(alpha: 0.4)
                  : _showEnhanced
                      ? AppColors.oliveGreen.withValues(alpha: 0.4)
                      : AppColors.borderLight,
          width: _isProcessing || _showEnhanced || _showBackgrounds ? 2 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.brown.withValues(alpha: 0.12),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppDimensions.radiusLG),
        child: Stack(
          fit: StackFit.expand,
          children: [
            _buildCurrentImage(),
            if (_isProcessing || _isGeneratingScene) _buildScanningOverlay(),
            if (!_isProcessing && !_isGeneratingScene)
              Positioned(
                top: AppDimensions.md,
                left: AppDimensions.md,
                child: _buildImageBadge(
                  _showBackgrounds
                      ? 'Backgrounds'
                      : _showEnhanced
                          ? 'Enhanced'
                          : 'Original',
                  _showBackgrounds
                      ? AppColors.umbra
                      : _showEnhanced
                          ? AppColors.oliveGreen
                          : AppColors.charcoal,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCurrentImage() {
    if (_showBackgrounds && _transparentBase64 != null) {
      final base64Image = _transparentBase64!.contains(',')
          ? _transparentBase64!.split(',').last
          : _transparentBase64!;
      return Image.memory(
        base64Decode(base64Image),
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => _buildPlaceholder(),
      );
    }
    if (_showEnhanced && _autoStudioBytes != null) {
      return Image.memory(
        _autoStudioBytes!,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _buildPlaceholder(),
      );
    }
    if (_showEnhanced && _enhancedBase64 != null) {
      return Image.memory(
        base64Decode(_enhancedBase64!.split(',').last),
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _buildPlaceholder(),
      );
    }
    if (_activeImagePath != null) {
      final path = _activeImagePath!;
      if (path.startsWith('data:')) {
        return Image.memory(
          base64Decode(path.split(',').last),
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _buildPlaceholder(),
        );
      }
      return Image.file(
        File(path),
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _buildPlaceholder(),
      );
    }
    return _buildPlaceholder();
  }

  Widget _buildPlaceholder() {
    return Container(
      color: AppColors.warmBeige.withValues(alpha: 0.5),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: AppColors.terracotta.withValues(alpha: 0.08),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.camera_alt_outlined,
              size: 36,
              color: AppColors.terracotta.withValues(alpha: 0.6),
            ),
          ),
          const SizedBox(height: AppDimensions.md),
          Text(
            'Product photo',
            style: AppTextStyles.titleMedium.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScanningOverlay() {
    return AnimatedBuilder(
      animation: _scanController,
      builder: (context, child) {
        return Stack(
          children: [
            Container(
              decoration: BoxDecoration(
                color: AppColors.charcoal.withValues(alpha: 0.3),
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Transform.translate(
                offset: Offset(
                  0,
                  320 * _scanController.value,
                ),
                child: Container(
                  height: 3,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Colors.transparent,
                        AppColors.mustardGold.withValues(alpha: 0.8),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: AppDimensions.lg,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppDimensions.lg,
                    vertical: AppDimensions.sm,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.charcoal.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
                  ),
                  child: Text(
                    _currentStepIndex < _processingSteps.length
                        ? _processingSteps[_currentStepIndex]
                        : 'Finishing up...',
                    style: AppTextStyles.labelMedium.copyWith(
                      color: AppColors.cream,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildImageBadge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppDimensions.md,
        vertical: AppDimensions.xs,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
      ),
      child: Text(
        label,
        style: AppTextStyles.labelMedium.copyWith(
          color: AppColors.cream,
          fontSize: 11,
        ),
      ),
    );
  }

  Widget _buildProcessingSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation(AppColors.mustardGold),
              ),
            ),
            const SizedBox(width: AppDimensions.sm),
            Text(
              'Improving your product photo...',
              style: AppTextStyles.titleSmall.copyWith(
                color: AppColors.mustardGold,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppDimensions.lg),
        ...List.generate(_processingSteps.length, (i) {
          final isEnhancementComplete =
              !_isProcessing && _showEnhanced && !_hasError;
          final isDone = _completedSteps.contains(_processingSteps[i]) ||
              i < _currentStepIndex ||
              isEnhancementComplete;
          final isCurrent = i == _currentStepIndex && _isProcessing;
          return Padding(
            padding: const EdgeInsets.only(bottom: AppDimensions.sm),
            child: Row(
              children: [
                Icon(
                  isDone
                      ? Icons.check_circle
                      : isCurrent
                          ? Icons.radio_button_checked
                          : Icons.circle_outlined,
                  size: 18,
                  color: isDone
                      ? AppColors.oliveGreen
                      : isCurrent
                          ? AppColors.mustardGold
                          : AppColors.border,
                ),
                const SizedBox(width: AppDimensions.sm),
                Expanded(
                  child: Text(
                    _processingSteps[i],
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: isDone
                          ? AppColors.charcoal
                          : isCurrent
                              ? AppColors.mustardGold
                              : AppColors.textSecondary,
                    ),
                  ),
                ),
                if (isCurrent)
                  SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 1.5,
                      valueColor: AlwaysStoppedAnimation(AppColors.mustardGold),
                    ),
                  ),
              ],
            ),
          );
        }),
        if (_hasError) ...[
          const SizedBox(height: AppDimensions.lg),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppDimensions.lg),
            decoration: BoxDecoration(
              color: AppColors.mustardGold.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline, size: 18, color: AppColors.mustardGold),
                const SizedBox(width: AppDimensions.sm),
                Expanded(
                  child: Text(
                    _errorMessage ?? 'Something went wrong.',
                    style: AppTextStyles.bodySmall.copyWith(
                      color: AppColors.brown,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildSegmentedControl() {
    if (_enhancedBase64 == null) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppDimensions.xs),
      decoration: BoxDecoration(
        color: AppColors.warmBeige.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
      ),
      child: Row(
        children: [
          Expanded(
            child: _buildSegment('Backgrounds', _showBackgrounds, () {
              setState(() {
                _showBackgrounds = true;
                _showEnhanced = false;
              });
              _openBackgroundStudio();
            }),
          ),
          Expanded(
            child: _buildSegment('Enhanced', !_showBackgrounds && _showEnhanced, () {
              setState(() {
                _showBackgrounds = false;
                _showEnhanced = true;
              });
            }),
          ),
          Expanded(
            child: _buildSegment('Original', !_showBackgrounds && !_showEnhanced, () {
              setState(() {
                _showBackgrounds = false;
                _showEnhanced = false;
              });
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildSegment(String label, bool isSelected, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: AppDimensions.md),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.surface : Colors.transparent,
          borderRadius: BorderRadius.circular(AppDimensions.radiusSM - 2),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ]
              : null,
        ),
        child: Center(
          child: Text(
            label,
            style: AppTextStyles.buttonMedium.copyWith(
              color: isSelected ? AppColors.charcoal : AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAIImprovements() {
    final steps = _completedSteps.isNotEmpty
        ? _completedSteps
        : ['Background cleaned', 'Lighting improved', 'E-commerce crop'];

    final icons = [
      Icons.cleaning_services_outlined,
      Icons.wb_sunny_outlined,
      Icons.crop,
    ];

    final descriptions = [
      'Clean, professional background',
      'Bright, natural lighting',
      'Optimized for online selling',
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.auto_awesome, size: 16, color: AppColors.mustardGold),
            const SizedBox(width: AppDimensions.sm),
            Text(
              'AI IMPROVEMENTS',
              style: AppTextStyles.labelSmall.copyWith(
                color: AppColors.brown,
                letterSpacing: 1.0,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppDimensions.md),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppDimensions.lg),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
            border: Border.all(color: AppColors.borderLight),
          ),
          child: Column(
            children: List.generate(steps.length, (i) {
              return Padding(
                padding: const EdgeInsets.only(bottom: AppDimensions.md),
                child: Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: AppColors.oliveGreen.withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        i < icons.length ? icons[i] : Icons.check,
                        size: 16,
                        color: AppColors.oliveGreen,
                      ),
                    ),
                    const SizedBox(width: AppDimensions.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            steps[i],
                            style: AppTextStyles.titleSmall.copyWith(
                              color: AppColors.charcoal,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            i < descriptions.length
                                ? descriptions[i]
                                : 'Processing complete',
                            style: AppTextStyles.bodySmall.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }),
          ),
        ),
      ],
    );
  }

  Widget _buildErrorBanner() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppDimensions.lg),
      decoration: BoxDecoration(
        color: AppColors.warmBeige.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.info_outline, size: 18, color: AppColors.mustardGold),
              const SizedBox(width: AppDimensions.sm),
              Text(
                'Enhancement unavailable',
                style: AppTextStyles.titleSmall.copyWith(color: AppColors.charcoal),
              ),
            ],
          ),
          const SizedBox(height: AppDimensions.sm),
          Text(
            _errorMessage ?? 'Something went wrong.',
            style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: AppDimensions.md),
          Text(
            'You can still continue with your original photo.',
            style: AppTextStyles.bodySmall.copyWith(color: AppColors.brown),
          ),
        ],
      ),
    );
  }

  Widget _buildSafetyNote() {
    return Column(
      children: [
        if (_qualityWarning != null) ...[
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: AppDimensions.sm),
            padding: const EdgeInsets.all(AppDimensions.md),
            decoration: BoxDecoration(
              color: AppColors.error.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(AppDimensions.radiusSM),
              border: Border.all(color: AppColors.error.withValues(alpha: 0.35)),
            ),
            child: Row(
              children: [
                const Icon(Icons.warning_amber_rounded, size: 18, color: AppColors.error),
                const SizedBox(width: AppDimensions.sm),
                Expanded(
                  child: Text(
                    _qualityWarning!,
                    style: AppTextStyles.bodySmall.copyWith(color: AppColors.error),
                  ),
                ),
              ],
            ),
          ),
        ],
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(
            horizontal: AppDimensions.lg,
            vertical: AppDimensions.md,
          ),
          decoration: BoxDecoration(
            color: AppColors.mustardGold.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(AppDimensions.radiusSM),
          ),
          child: Row(
            children: [
              Icon(Icons.shield_outlined, size: 16, color: AppColors.mustardGold),
              const SizedBox(width: AppDimensions.sm),
              Expanded(
                child: Text(
                  'Your original photo is always kept safe.',
                  style: AppTextStyles.bodySmall.copyWith(color: AppColors.brown),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBottomActions() {
    final hasEnhanced = _enhancedBase64 != null;
    late final String primaryLabel;
    late final VoidCallback primaryAction;
    late final String secondaryLabel;
    late final VoidCallback secondaryAction;
    late final String tertiaryLabel;
    late final VoidCallback tertiaryAction;

    if (_showBackgrounds) {
      primaryLabel = 'Edit in Manual Studio';
      primaryAction = () => _openBackgroundStudio(autoHarmonize: false);
      secondaryLabel = 'Edit with AI';
      secondaryAction = _generateAISceneWithAI;
      tertiaryLabel = 'Retake Photo';
      tertiaryAction = _retakePhoto;
    } else if (_showEnhanced && (!_bgRemovedValid || _segmentationWarning != null)) {
      primaryLabel = 'Manual Mask Correction';
      primaryAction = () => _openBackgroundStudio(autoHarmonize: false);
      secondaryLabel = 'Retake Photo';
      secondaryAction = _retakePhoto;
      tertiaryLabel = 'Keep Original Photo';
      tertiaryAction = _keepOriginal;
    } else if (_showEnhanced && (_autoStudioBytes != null || hasEnhanced)) {
      primaryLabel = 'Approve & Continue';
      primaryAction = _approveAutoStudioPhoto;
      secondaryLabel = _autoStudioBytes == null ? 'Edit with AI' : 'Regenerate AI';
      secondaryAction = () {
        if (_autoStudioBytes != null) _sceneSeed += 17;
        _generateAISceneWithAI();
      };
      tertiaryLabel = _qualityWarning != null ? 'Retake Photo' : 'Choose BG';
      tertiaryAction = _qualityWarning != null
          ? _retakePhoto
          : () => _openBackgroundStudio(autoHarmonize: false);
    } else if (hasEnhanced) {
      primaryLabel = 'Keep Original Photo';
      primaryAction = _keepOriginal;
      secondaryLabel = 'Edit with AI';
      secondaryAction = _generateAISceneWithAI;
      tertiaryLabel = 'Choose BG';
      tertiaryAction = () => _openBackgroundStudio(autoHarmonize: false);
    } else {
      primaryLabel = 'Keep Original Photo';
      primaryAction = _keepOriginal;
      secondaryLabel = 'Choose BG';
      secondaryAction = () => _openBackgroundStudio(autoHarmonize: false);
      tertiaryLabel = 'Retake Photo';
      tertiaryAction = _retakePhoto;
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppDimensions.xl,
        AppDimensions.md,
        AppDimensions.xl,
        AppDimensions.lg,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.borderLight)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 44,
                    child: OutlinedButton.icon(
                      onPressed: secondaryAction,
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: AppColors.border),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
                        ),
                      ),
                      icon: const Icon(Icons.auto_awesome, size: 16, color: AppColors.umbra),
                      label: Flexible(
                        child: Text(
                          secondaryLabel,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.umbra,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SizedBox(
                    height: 44,
                    child: OutlinedButton.icon(
                      onPressed: tertiaryAction,
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: AppColors.border),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
                        ),
                      ),
                      icon: Icon(
                        tertiaryLabel == 'Retake Photo'
                            ? Icons.camera_alt_outlined
                            : Icons.wallpaper_rounded,
                        size: 16,
                        color: AppColors.umbra,
                      ),
                      label: Flexible(
                        child: Text(
                          tertiaryLabel,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.umbra,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppDimensions.sm),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: primaryAction,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.umbra,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
                  ),
                  elevation: 0,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.check_circle_outline_rounded, size: 20),
                    const SizedBox(width: AppDimensions.sm),
                    Flexible(
                      child: Text(
                        primaryLabel,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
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
}
