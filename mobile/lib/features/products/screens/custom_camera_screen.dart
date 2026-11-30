import 'dart:io';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/localization/language_provider.dart';
import '../../../core/services/tts_service.dart';
import 'image_editor_screen.dart';

/// Strict Palette as specified for Camera Height Measurement:
const Color _kCaptureRed = Color(0xFFFF2D35);
const Color _kMeasurementYellow = Color(0xFFFFD400);
const Color _kDarkControl = Color(0xFF1F1F1F);
const Color _kPrimaryWhite = Color(0xFFFFFFFF);

class CustomCameraScreen extends StatefulWidget {
  const CustomCameraScreen({super.key});

  @override
  State<CustomCameraScreen> createState() => _CustomCameraScreenState();
}

class _CustomCameraScreenState extends State<CustomCameraScreen> with SingleTickerProviderStateMixin {
  CameraController? _controller;
  List<CameraDescription> _cameras = [];
  int _currentCameraIndex = 0;
  bool _isInitialized = false;
  bool _isCapturing = false;
  bool _showCapturedOverlay = false;
  bool _showProcessing = false;
  bool _isExiting = false;
  late AnimationController _flashController;
  late Animation<double> _flashOpacity;

  // Real-time height detection state
  double _topLineY = 0.29; // Normalized position (0.0 - 1.0)
  double _bottomLineY = 0.71; // Normalized position (0.0 - 1.0)
  bool _showRuler = true;
  static const double _cameraFOV = 53.0; // Typical smartphone camera vertical FOV in degrees

  // Voice guidance TTS & sound toggle
  final TtsService _ttsService = TtsService();
  bool _isMuted = false;

  // Gallery image & editor state
  String? _selectedImagePath;
  bool _isUsingGalleryImage = false;

  @override
  void initState() {
    super.initState();
    _flashController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _flashOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _flashController, curve: Curves.easeOut),
    );
    _ttsService.initialize();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _playGuidance();
    });
    _initCamera();
  }

  void _playGuidance() {
    if (!mounted || _isMuted || _isExiting) return;
    final lang = LanguageProvider.of(context);
    final voiceLang = lang.aiVoiceLangCode;
    final text = lang.getTtsGuidance('cameraTtsGuidance');
    _ttsService.speak(text, language: voiceLang);
  }

  void _toggleMute() {
    setState(() {
      _isMuted = !_isMuted;
      if (_isMuted) {
        _ttsService.stop();
      } else {
        _playGuidance();
      }
    });
  }

  /// Calculates detected height in cm at typical holding distance (~30cm)
  double _calculateHeight() {
    final heightRatio = (_bottomLineY - _topLineY).abs();
    // At ~30cm distance, visible height is 2 * 30 * tan(FOV / 2)
    final visibleHeight = 2 * 30.0 * math.tan(_cameraFOV * math.pi / 360.0);
    return heightRatio * visibleHeight;
  }

  Future<void> _initCamera() async {
    try {
      _cameras = await availableCameras();
      if (_cameras.isEmpty) {
        if (mounted && !_isExiting) _handleBack();
        return;
      }
      await _setupCamera(_cameras[_currentCameraIndex]);
    } catch (e) {
      if (mounted && !_isExiting) {
        final lang = LanguageProvider.of(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(lang.t('cameraNotAvailable')),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppDimensions.radiusSM)),
            backgroundColor: _kDarkControl,
          ),
        );
        _handleBack();
      }
    }
  }

  Future<void> _setupCamera(CameraDescription camera) async {
    if (_isExiting) return;
    final oldController = _controller;
    _controller = null;
    await oldController?.dispose();

    final newController = CameraController(
      camera,
      ResolutionPreset.high,
      enableAudio: false,
    );

    _controller = newController;
    try {
      await newController.initialize();
      if (mounted && !_isExiting && _controller == newController) {
        setState(() => _isInitialized = true);
      }
    } catch (e) {
      if (mounted && !_isExiting) {
        final lang = LanguageProvider.of(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(lang.t('couldNotStartCamera')),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppDimensions.radiusSM)),
            backgroundColor: _kDarkControl,
          ),
        );
        _handleBack();
      }
    }
  }

  Future<void> _capturePhoto() async {
    if (_isCapturing || _isExiting) return;

    // If user has loaded and edited a photo from gallery, use that directly!
    if (_isUsingGalleryImage && _selectedImagePath != null) {
      _finishWithImage(_selectedImagePath!);
      return;
    }

    if (_controller == null || !_controller!.value.isInitialized) return;
    _ttsService.stop();
    setState(() => _isCapturing = true);

    try {
      // Flash effect
      await _flashController.forward();
      _flashController.reverse();

      final XFile photo = await _controller!.takePicture();

      if (!mounted || _isExiting) return;

      // Show captured overlay
      setState(() {
        _showCapturedOverlay = true;
        _isCapturing = false;
      });

      // Wait a moment to show the checkmark
      await Future.delayed(const Duration(milliseconds: 700));

      if (!mounted || _isExiting) return;

      // Show processing state
      setState(() {
        _showCapturedOverlay = false;
        _showProcessing = true;
      });

      // Wait to show processing
      await Future.delayed(const Duration(milliseconds: 500));

      if (mounted && !_isExiting) {
        _finishWithImage(photo.path);
      }
    } catch (e) {
      if (mounted && !_isExiting) {
        setState(() {
          _isCapturing = false;
          _showCapturedOverlay = false;
          _showProcessing = false;
        });
        final lang = LanguageProvider.of(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(lang.t('failedToCapture')),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppDimensions.radiusSM)),
            backgroundColor: _kDarkControl,
          ),
        );
      }
    }
  }

  void _finishWithImage(String path) {
    final double? detectedHeight = _showRuler ? _calculateHeight() : null;
    final String? heightStr = detectedHeight != null
        ? '${detectedHeight.toStringAsFixed(1)} cm'
        : null;
    final double? heightVal = detectedHeight != null
        ? double.parse(detectedHeight.toStringAsFixed(1))
        : null;

    Navigator.pop(context, {
      'imagePath': path,
      'height': heightStr,
      'heightValue': heightVal,
    });
  }

  void _switchCamera() async {
    if (_cameras.length < 2 || _isExiting) return;
    setState(() {
      _isInitialized = false;
      _currentCameraIndex = (_currentCameraIndex + 1) % _cameras.length;
    });
    await _setupCamera(_cameras[_currentCameraIndex]);
  }

  Future<void> _openGallery() async {
    _ttsService.stop();
    final picker = ImagePicker();
    try {
      final XFile? image = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 2400,
        maxHeight: 2400,
        imageQuality: 95,
      );

      if (image != null && mounted && !_isExiting) {
        // Open dedicated Image Editing Screen before loading into camera
        final editedPath = await Navigator.push<String?>(
          context,
          MaterialPageRoute(
            builder: (context) => ImageEditorScreen(imagePath: image.path),
          ),
        );

        if (editedPath != null && mounted && !_isExiting) {
          setState(() {
            _selectedImagePath = editedPath;
            _isUsingGalleryImage = true;
          });
        }
      }
    } catch (e) {
      if (mounted && !_isExiting) {
        final lang = LanguageProvider.of(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(lang.t('couldNotOpenGallery')),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppDimensions.radiusSM)),
            backgroundColor: _kDarkControl,
          ),
        );
      }
    }
  }

  /// Re-opens image editor on current gallery image
  Future<void> _reopenImageEditor() async {
    if (_selectedImagePath == null || _isExiting) return;
    final editedPath = await Navigator.push<String?>(
      context,
      MaterialPageRoute(
        builder: (context) => ImageEditorScreen(imagePath: _selectedImagePath!),
      ),
    );
    if (editedPath != null && mounted && !_isExiting) {
      setState(() {
        _selectedImagePath = editedPath;
      });
    }
  }

  /// Cleanly closes the camera and exits directly to previous screen without intermediate screens
  Future<void> _handleBack() async {
    if (_isExiting) return;
    _isExiting = true;
    _ttsService.stop();

    try {
      final ctrl = _controller;
      _controller = null;
      await ctrl?.dispose();
    } catch (_) {}

    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  void dispose() {
    _isExiting = true;
    _ttsService.stop();
    _flashController.dispose();
    _controller?.dispose();
    _controller = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final screenWidth = MediaQuery.of(context).size.width;
    final detectedHeight = _calculateHeight();

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _handleBack();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: [
            // Preview: either live camera or loaded & edited gallery image
            if (_isUsingGalleryImage && _selectedImagePath != null)
              _buildGalleryImagePreview()
            else if (_isInitialized && _controller != null)
              _buildCameraPreview()
            else
              const Center(
                child: CircularProgressIndicator(color: _kMeasurementYellow),
              ),

            // Measurement overlay (when enabled)
            if (_showRuler && (_isInitialized || _isUsingGalleryImage)) ...[
              _buildMeasurementFrame(screenWidth, screenHeight),
              // Connecting vertical measurement line between TOP and BASE
              _buildVerticalMeasurementConnectingLine(screenWidth, screenHeight),
              _buildHorizontalCaliper(isTop: true, screenHeight: screenHeight, screenWidth: screenWidth),
              _buildHorizontalCaliper(isTop: false, screenHeight: screenHeight, screenWidth: screenWidth),
              _buildVerticalRulerScale(screenHeight, screenWidth),
              _buildHeightBadge(screenWidth, screenHeight, detectedHeight),
              _buildDistanceGuide(),
            ],

            _buildTopBar(),
            _buildBottomBar(),

            // Flash overlay
            AnimatedBuilder(
              animation: _flashOpacity,
              builder: (context, child) {
                if (_flashOpacity.value == 0) return const SizedBox.shrink();
                return Opacity(
                  opacity: _flashOpacity.value,
                  child: Container(color: Colors.white),
                );
              },
            ),
            // Captured overlay
            if (_showCapturedOverlay) _buildCapturedOverlay(),
            // Processing overlay
            if (_showProcessing) _buildProcessingOverlay(),
          ],
        ),
      ),
    );
  }

  Widget _buildCameraPreview() {
    final controller = _controller!;
    return Center(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: controller.value.previewSize!.height,
          height: controller.value.previewSize!.width,
          child: CameraPreview(controller),
        ),
      ),
    );
  }

  Widget _buildGalleryImagePreview() {
    return Center(
      child: Image.file(
        File(_selectedImagePath!),
        fit: BoxFit.contain,
        width: double.infinity,
        height: double.infinity,
      ),
    );
  }

  static const double _rulerTopFraction = 0.14;
  static const double _rulerBottomFraction = 0.74;
  static const double _frameWidthFraction = 0.82;
  static const double _rulerWidth = 52.0;

  /// Vertical measurement connecting line with yellow glow and endpoint indicators
  Widget _buildVerticalMeasurementConnectingLine(double screenWidth, double screenHeight) {
    final frameWidth = screenWidth * _frameWidthFraction;
    final frameLeft = (screenWidth - frameWidth) / 2;
    final lineX = frameLeft + ((frameWidth - _rulerWidth) * 0.5);

    final topY = screenHeight * _topLineY;
    final bottomY = screenHeight * _bottomLineY;
    final lineH = (bottomY - topY).abs();

    return Positioned(
      top: topY,
      left: lineX - 1.5,
      width: 3.0,
      height: lineH,
      child: IgnorePointer(
        child: Container(
          decoration: BoxDecoration(
            color: _kMeasurementYellow,
            boxShadow: [
              BoxShadow(
                color: _kMeasurementYellow.withValues(alpha: 0.65),
                blurRadius: 6,
                spreadRadius: 1,
              ),
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.5),
                blurRadius: 2,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildVerticalRulerScale(double screenHeight, double screenWidth) {
    final frameWidth = screenWidth * _frameWidthFraction;
    final frameLeft = (screenWidth - frameWidth) / 2;
    final rulerTop = screenHeight * _rulerTopFraction;
    final rulerHeight = screenHeight * (_rulerBottomFraction - _rulerTopFraction);
    final topRatio = ((screenHeight * _topLineY) - rulerTop) / rulerHeight;
    final bottomRatio = ((screenHeight * _bottomLineY) - rulerTop) / rulerHeight;

    return Positioned(
      top: rulerTop,
      left: frameLeft + frameWidth - _rulerWidth,
      width: _rulerWidth,
      height: rulerHeight,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Dark translucent rounded container
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                color: _kDarkControl.withValues(alpha: 0.70),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.12),
                  width: 0.8,
                ),
              ),
            ),
          ),
          // Scale Painter (graduations, numbers, active range highlight)
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: CustomPaint(
                painter: VerticalRulerPainter(
                  topRatio: topRatio.clamp(0.0, 1.0),
                  bottomRatio: bottomRatio.clamp(0.0, 1.0),
                  maxCm: 30.0,
                ),
              ),
            ),
          ),
          // Top Slider Handle (Draggable directly on ruler)
          Positioned(
            top: (topRatio * rulerHeight) - 16,
            left: -22,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onVerticalDragUpdate: (details) {
                setState(() {
                  final deltaY = details.delta.dy / screenHeight;
                  _topLineY = (_topLineY + deltaY).clamp(_rulerTopFraction, _bottomLineY - 0.04);
                });
              },
              child: _buildScaleThumb(isTop: true),
            ),
          ),
          // Bottom Slider Handle (Draggable directly on ruler)
          Positioned(
            top: (bottomRatio * rulerHeight) - 16,
            left: -22,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onVerticalDragUpdate: (details) {
                setState(() {
                  final deltaY = details.delta.dy / screenHeight;
                  _bottomLineY = (_bottomLineY + deltaY).clamp(_topLineY + 0.04, _rulerBottomFraction);
                });
              },
              child: _buildScaleThumb(isTop: false),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScaleThumb({required bool isTop}) {
    return SizedBox(
      width: 36,
      height: 32,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.arrow_right_rounded,
            color: _kMeasurementYellow,
            size: 20,
          ),
          Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _kMeasurementYellow,
              border: Border.all(color: Colors.white, width: 2.2),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.6),
                  blurRadius: 4,
                  offset: const Offset(0, 1),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHorizontalCaliper({required bool isTop, required double screenHeight, required double screenWidth}) {
    final currentY = isTop ? _topLineY : _bottomLineY;
    final frameWidth = screenWidth * _frameWidthFraction;
    final frameLeft = (screenWidth - frameWidth) / 2;
    final caliperWidth = frameWidth - _rulerWidth;

    return Positioned(
      top: (screenHeight * currentY) - 1.5,
      left: frameLeft,
      width: caliperWidth,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onVerticalDragUpdate: (details) {
          setState(() {
            final deltaY = details.delta.dy / screenHeight;
            if (isTop) {
              _topLineY = (_topLineY + deltaY).clamp(_rulerTopFraction, _bottomLineY - 0.04);
            } else {
              _bottomLineY = (_bottomLineY + deltaY).clamp(_topLineY + 0.04, _rulerBottomFraction);
            }
          });
        },
        child: SizedBox(
          height: 14,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.centerLeft,
            children: [
              // Bright yellow measurement line across frame
              Positioned(
                left: 0,
                right: 0,
                top: 5.5,
                child: Container(
                  height: 2.5,
                  decoration: BoxDecoration(
                    color: _kMeasurementYellow,
                    boxShadow: [
                      BoxShadow(
                        color: _kMeasurementYellow.withValues(alpha: 0.6),
                        blurRadius: 4,
                      ),
                    ],
                  ),
                ),
              ),

              // Left Pill Label: Yellow background with dark text
              Positioned(
                left: 0,
                top: -9,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
                  decoration: BoxDecoration(
                    color: _kMeasurementYellow,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.white, width: 1.2),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.5),
                        blurRadius: 5,
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                  child: Text(
                    isTop ? 'TOP' : 'BASE',
                    style: const TextStyle(
                      color: _kDarkControl,
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.9,
                    ),
                  ),
                ),
              ),

              // Center intersection marker: yellow circle with white outer border
              Positioned(
                left: (caliperWidth * 0.5) - 6.5,
                top: 0.5,
                child: Container(
                  width: 13,
                  height: 13,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _kMeasurementYellow,
                    border: Border.all(color: Colors.white, width: 2.0),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.5),
                        blurRadius: 4,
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

  /// Prominent measurement value card positioned near top-center
  Widget _buildHeightBadge(double screenWidth, double screenHeight, double detectedHeight) {
    final frameTop = screenHeight * _rulerTopFraction;

    return Positioned(
      top: math.max(68.0, frameTop - 48.0),
      left: 0,
      right: 0,
      child: Center(
        child: IgnorePointer(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
            decoration: BoxDecoration(
              color: _kDarkControl.withValues(alpha: 0.75),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: _kMeasurementYellow,
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.4),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.straighten_rounded, color: _kMeasurementYellow, size: 20),
                const SizedBox(width: 8),
                Text(
                  detectedHeight.toStringAsFixed(1),
                  style: const TextStyle(
                    color: _kPrimaryWhite,
                    fontWeight: FontWeight.bold,
                    fontSize: 22,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(width: 4),
                const Padding(
                  padding: EdgeInsets.only(top: 4),
                  child: Text(
                    'cm',
                    style: TextStyle(
                      color: _kPrimaryWhite,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMeasurementFrame(double screenWidth, double screenHeight) {
    final frameWidth = screenWidth * _frameWidthFraction;
    final frameLeft = (screenWidth - frameWidth) / 2;
    final frameTop = screenHeight * _rulerTopFraction;
    final frameBottom = screenHeight * _rulerBottomFraction;
    final frameHeight = frameBottom - frameTop;

    return Positioned(
      left: frameLeft,
      top: frameTop,
      width: frameWidth,
      height: frameHeight,
      child: IgnorePointer(
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.18),
              width: 1.5,
            ),
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
    );
  }

  Widget _buildDistanceGuide() {
    return Positioned(
      bottom: 140,
      left: 0,
      right: 0,
      child: IgnorePointer(
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            decoration: BoxDecoration(
              color: _kDarkControl.withValues(alpha: 0.70),
              borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.15),
                width: 1,
              ),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.straighten,
                  color: _kMeasurementYellow,
                  size: 15,
                ),
                SizedBox(width: 7),
                Text(
                  'Hold phone ~30cm from craft',
                  style: TextStyle(
                    color: _kPrimaryWhite,
                    fontWeight: FontWeight.w500,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCapturedOverlay() {
    final lang = LanguageProvider.of(context);
    return Container(
      color: Colors.black.withValues(alpha: 0.65),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 90,
              height: 90,
              decoration: const BoxDecoration(
                color: Color(0xFF2E7D32),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.check_rounded, color: Colors.white, size: 50),
            ),
            const SizedBox(height: 20),
            Text(
              lang.t('photoCaptured'),
              style: AppTextStyles.headlineMedium.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              lang.t('enhancingWithAI'),
              style: AppTextStyles.bodyMedium.copyWith(
                color: Colors.white.withValues(alpha: 0.8),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProcessingOverlay() {
    final lang = LanguageProvider.of(context);
    return Container(
      color: Colors.black.withValues(alpha: 0.75),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: _kCaptureRed.withValues(alpha: 0.2),
                shape: BoxShape.circle,
              ),
              child: const SizedBox(
                width: 40,
                height: 40,
                child: CircularProgressIndicator(
                  strokeWidth: 3,
                  valueColor: AlwaysStoppedAnimation(_kCaptureRed),
                ),
              ),
            ),
            const SizedBox(height: 22),
            Text(
              lang.t('processingImage'),
              style: AppTextStyles.headlineMedium.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              lang.t('aiEnhancingPhoto'),
              style: AppTextStyles.bodyMedium.copyWith(
                color: Colors.white.withValues(alpha: 0.8),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    final lang = LanguageProvider.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppDimensions.md, vertical: AppDimensions.sm),
        child: Row(
          children: [
            // Close / Back button: Immediate clean return to previous screen
            _buildCircularButton(
              icon: Icons.close_rounded,
              onTap: _handleBack,
            ),
            const Spacer(),

            if (_isUsingGalleryImage)
              GestureDetector(
                onTap: () {
                  setState(() {
                    _isUsingGalleryImage = false;
                    _selectedImagePath = null;
                  });
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: _kDarkControl.withValues(alpha: 0.70),
                    borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
                    border: Border.all(color: _kMeasurementYellow, width: 1),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.videocam_rounded, color: _kMeasurementYellow, size: 16),
                      SizedBox(width: 5),
                      Text(
                        'Live Camera',
                        style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              )
            else
              Text(
                lang.t('takePhoto'),
                style: AppTextStyles.titleMedium.copyWith(
                  color: _kPrimaryWhite,
                  fontWeight: FontWeight.bold,
                ),
              ),

            const Spacer(),

            // Voice Sound toggle button
            _buildCircularButton(
              icon: _isMuted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
              onTap: _toggleMute,
              iconColor: _isMuted ? Colors.white60 : Colors.white,
            ),
            const SizedBox(width: 8),

            // Camera switch button
            if (!_isUsingGalleryImage && _cameras.length > 1)
              _buildCircularButton(
                icon: Icons.cameraswitch_outlined,
                onTap: _switchCamera,
              )
            else
              const SizedBox(width: 44),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomBar() {
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: Container(
        padding: const EdgeInsets.only(bottom: 34, top: 18),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.transparent,
              Colors.black.withValues(alpha: 0.85),
            ],
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Gallery button: Dark translucent with white icon
                _buildCircularButton(
                  icon: Icons.photo_library_outlined,
                  size: 50,
                  iconSize: 24,
                  onTap: _openGallery,
                ),

                // Main Camera Capture Button: Bright RED (#FF2D35) with white camera icon and clean white outer ring
                GestureDetector(
                  onTap: _isCapturing ? null : _capturePhoto,
                  child: Container(
                    width: 76,
                    height: 76,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 3.5),
                      boxShadow: [
                        BoxShadow(
                          color: _kCaptureRed.withValues(alpha: 0.4),
                          blurRadius: 16,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: Container(
                      margin: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _isCapturing ? _kCaptureRed.withValues(alpha: 0.6) : _kCaptureRed,
                      ),
                      child: Center(
                        child: _isCapturing
                            ? const SizedBox(
                                width: 26,
                                height: 26,
                                child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                              )
                            : const Icon(
                                Icons.camera_alt_rounded,
                                color: Colors.white,
                                size: 30,
                              ),
                      ),
                    ),
                  ),
                ),

                // If gallery image is used: Re-crop button. Otherwise Ruler scale toggle button
                if (_isUsingGalleryImage)
                  _buildCircularButton(
                    icon: Icons.crop_rotate_rounded,
                    size: 50,
                    iconSize: 24,
                    onTap: _reopenImageEditor,
                    borderColor: _kMeasurementYellow,
                  )
                else
                  _buildCircularButton(
                    icon: Icons.straighten,
                    size: 50,
                    iconSize: 24,
                    onTap: () => setState(() => _showRuler = !_showRuler),
                    borderColor: _showRuler ? _kMeasurementYellow : null,
                    iconColor: _showRuler ? _kMeasurementYellow : Colors.white,
                  ),
              ],
            ),
            const SizedBox(height: 14),

            // Auto-detect Height pill toggle: Dark translucent with yellow check icon and yellow border
            GestureDetector(
              onTap: () {
                setState(() => _showRuler = !_showRuler);
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
                decoration: BoxDecoration(
                  color: _kDarkControl.withValues(alpha: 0.75),
                  borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
                  border: Border.all(
                    color: _showRuler ? _kMeasurementYellow.withValues(alpha: 0.7) : Colors.white.withValues(alpha: 0.2),
                    width: 1.2,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _showRuler ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                      color: _showRuler ? _kMeasurementYellow : Colors.white60,
                      size: 16,
                    ),
                    const SizedBox(width: 8),
                    RichText(
                      text: TextSpan(
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                        children: [
                          const TextSpan(
                            text: 'Auto-detect Height: ',
                            style: TextStyle(color: Colors.white),
                          ),
                          TextSpan(
                            text: _showRuler ? 'ON' : 'OFF',
                            style: TextStyle(
                              color: _showRuler ? _kMeasurementYellow : Colors.white60,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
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

  Widget _buildCircularButton({
    required IconData icon,
    required VoidCallback onTap,
    double size = 44,
    double iconSize = 22,
    Color? iconColor,
    Color? borderColor,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: _kDarkControl.withValues(alpha: 0.70),
          shape: BoxShape.circle,
          border: Border.all(
            color: borderColor ?? Colors.white.withValues(alpha: 0.15),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.35),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Icon(
          icon,
          color: iconColor ?? Colors.white,
          size: iconSize,
        ),
      ),
    );
  }
}

/// Precision vertical measurement ruler painter with cm graduations and active span indicator
class VerticalRulerPainter extends CustomPainter {
  final double topRatio;
  final double bottomRatio;
  final double maxCm;

  const VerticalRulerPainter({
    required this.topRatio,
    required this.bottomRatio,
    this.maxCm = 30.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // 1. Active measurement span highlight
    final topY = (topRatio * size.height).clamp(0.0, size.height);
    final bottomY = (bottomRatio * size.height).clamp(0.0, size.height);
    if (bottomY > topY) {
      final activePaint = Paint()
        ..color = _kMeasurementYellow.withValues(alpha: 0.22)
        ..style = PaintingStyle.fill;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(2, topY, size.width - 2, bottomY),
          const Radius.circular(5),
        ),
        activePaint,
      );

      // Left active indicator strip
      final activeBarPaint = Paint()
        ..color = _kMeasurementYellow
        ..strokeWidth = 2.8
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
        Offset(3, topY),
        Offset(3, bottomY),
        activeBarPaint,
      );
    }

    // 2. Graduations (0 cm at bottom, 30 cm at top)
    const double paddingY = 12.0;
    final usableHeight = size.height - (paddingY * 2);

    final tickPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.60)
      ..strokeWidth = 1.0;
    final majorTickPaint = Paint()
      ..color = _kMeasurementYellow
      ..strokeWidth = 1.8;

    final textPainter = TextPainter(
      textDirection: TextDirection.ltr,
    );

    const int totalSteps = 30; // 0 to 30 cm
    for (int cm = 0; cm <= totalSteps; cm++) {
      final y = size.height - paddingY - ((cm / totalSteps) * usableHeight);
      final isMajor = (cm % 5 == 0);

      if (isMajor) {
        // Major tick in bright yellow
        canvas.drawLine(
          Offset(size.width - 13, y),
          Offset(size.width - 2, y),
          majorTickPaint,
        );

        // Number label in yellow/white
        textPainter.text = TextSpan(
          text: '$cm',
          style: const TextStyle(
            color: _kMeasurementYellow,
            fontSize: 10,
            fontWeight: FontWeight.bold,
          ),
        );
        textPainter.layout();
        textPainter.paint(
          canvas,
          Offset(size.width - 16 - textPainter.width, y - (textPainter.height / 2)),
        );
      } else {
        // Minor tick
        canvas.drawLine(
          Offset(size.width - 6, y),
          Offset(size.width - 2, y),
          tickPaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant VerticalRulerPainter oldDelegate) {
    return oldDelegate.topRatio != topRatio ||
        oldDelegate.bottomRatio != bottomRatio ||
        oldDelegate.maxCm != maxCm;
  }
}
