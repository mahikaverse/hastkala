import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/guidance/guidance.dart';
import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/services/api_config.dart';
import '../../../core/services/deepgram_stream_service.dart';
import '../../../core/services/tts_service.dart';
import '../../../core/widgets/catalogue_step_header.dart';
import '../../../core/widgets/dual_language_selector_sheet.dart';
import '../models/product_draft.dart';
import '../widgets/draft_image_widget.dart';
import '../../../../core/localization/language_provider.dart';
import 'ready_to_publish_screen.dart';
import 'set_price_screen.dart';
import 'voice_step3_story_screen.dart';

class VoiceStep2QuantityScreen extends StatefulWidget {
  final ProductDraft draft;

  const VoiceStep2QuantityScreen({super.key, required this.draft});

  @override
  State<VoiceStep2QuantityScreen> createState() => _VoiceStep2QuantityScreenState();
}

class _VoiceStep2QuantityScreenState extends State<VoiceStep2QuantityScreen>
    with SingleTickerProviderStateMixin {
  // Mode: true = showing extracted form, false = voice recording mode
  bool _showExtractedForm = false;

  // Recording & Live Caption state
  bool _isRecording = false;
  bool _isExtracting = false;
  int _recordingSeconds = 0;
  Timer? _recordingTimer;
  late AnimationController _waveController;
  String _liveCaption = '';
  String? _audioPath;
  String? _lastSpokenTranscript;
  bool _extractionFailed = false;

  // Deepgram streaming STT
  final DeepgramStreamService _sttService = DeepgramStreamService();
  late String _selectedLanguage;
  late String _selectedLocaleId;

  // Extracted Form Controllers (Handmade & Ready-made)
  late final TextEditingController _quantityCtrl;
  late final TextEditingController _capacityCtrl;
  late final TextEditingController _makingTimeCtrl;
  late final TextEditingController _makingProcessCtrl;
  late final TextEditingController _moqCtrl;
  late final TextEditingController _restockingTimeCtrl;
  bool _reorderAvailable = true;

  // Manual input toggle
  bool _showManualInput = false;
  final TextEditingController _manualInputCtrl = TextEditingController();

  // TTS
  final TtsService _ttsService = TtsService();
  bool _isTtsSpeaking = false;
  bool _isTtsPaused = false;
  bool _ttsAutoPlayed = false;
  Timer? _ttsAutoPlayTimer;

  @override
  void initState() {
    super.initState();
    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _ttsService.initialize();
    _ttsService.onStateChanged = () {
      if (mounted) {
        setState(() {
          _isTtsSpeaking = _ttsService.isSpeaking;
          _isTtsPaused = _ttsService.isPaused;
        });
      }
    };

    final d = widget.draft;
    _selectedLocaleId = d.voiceLanguage;
    final matchedLang = LanguageProvider.supportedLanguages.firstWhere(
      (l) => l.speechLocale == _selectedLocaleId,
      orElse: () => LanguageProvider.supportedLanguages.first,
    );
    _selectedLanguage = matchedLang.name;
    _quantityCtrl = TextEditingController(text: d.quantity?.toString() ?? '');
    _capacityCtrl = TextEditingController(text: d.productionCapacity ?? '');
    _makingTimeCtrl = TextEditingController(text: d.makingTime ?? '');
    _makingProcessCtrl = TextEditingController(text: d.makingProcess ?? '');
    _moqCtrl = TextEditingController(text: d.minOrderQuantity?.toString() ?? '');
    _restockingTimeCtrl = TextEditingController(text: d.restockingTime ?? '');
    _reorderAvailable = d.reorderAvailable ?? true;

    if (d.quantity != null || d.makingTime != null || d.minOrderQuantity != null || d.restockingTime != null) {
      _showExtractedForm = true;
    }

    if (!_showExtractedForm && !_ttsAutoPlayed) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _autoPlayGuidance());
    }
  }

  void _autoPlayGuidance() {
    if (!mounted || _ttsAutoPlayed) return;
    _ttsAutoPlayed = true;
    final lang = LanguageProvider.of(context);
    final voiceLang = lang.aiVoiceLangCode;
    final key = widget.draft.isReadyMade ? 'step2ReadyMadeTts' : 'step2TtsGuidance';
    final text = lang.getTtsGuidance(key);
    _ttsService.speak(text, language: voiceLang);
  }

  @override
  void dispose() {
    _ttsAutoPlayTimer?.cancel();
    _ttsService.stop();
    _recordingTimer?.cancel();
    _waveController.dispose();
    _ttsService.dispose();
    _quantityCtrl.dispose();
    _capacityCtrl.dispose();
    _makingTimeCtrl.dispose();
    _makingProcessCtrl.dispose();
    _moqCtrl.dispose();
    _restockingTimeCtrl.dispose();
    _manualInputCtrl.dispose();
    _sttService.dispose();
    super.dispose();
  }

  Future<void> _speakGuidance() async {
    final lang = LanguageProvider.of(context);
    final voiceLang = lang.aiVoiceLangCode;
    final key = widget.draft.isReadyMade ? 'step2ReadyMadeTts' : 'step2TtsGuidance';
    final text = lang.getTtsGuidance(key);
    await _ttsService.speak(text, language: voiceLang);
  }

  Future<void> _pauseGuidance() async {
    await _ttsService.pause();
  }

  Future<void> _resumeGuidance() async {
    await _ttsService.resume();
  }

  Future<void> _replayGuidance() async {
    await _ttsService.replay();
  }

  Future<void> _stopSpeaking() async {
    await _ttsService.stop();
    if (mounted) setState(() { _isTtsSpeaking = false; _isTtsPaused = false; });
  }

  Future<void> _startRecording() async {
    if (_isExtracting) return;

    // Stop TTS before starting mic
    await _stopSpeaking();
    _ttsAutoPlayTimer?.cancel();

    setState(() {
      _isRecording = true;
      _recordingSeconds = 0;
      _liveCaption = '';
      _audioPath = null;
    });

    _waveController.repeat(reverse: true);
    _recordingTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (mounted) setState(() => _recordingSeconds++);
    });

    // Start Deepgram streaming for live captions (also saves WAV for extraction)
    _sttService.onTranscript = (text, isFinal) {
      if (mounted) setState(() => _liveCaption = text);
    };
    _sttService.onError = (error) {
      debugPrint('[LIVE STT ERROR] $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error), duration: const Duration(seconds: 4), backgroundColor: AppColors.error),
        );
      }
    };
    final langCode = _selectedLocaleId.split('_').first;
    final started = await _sttService.start(language: langCode);
    if (!started && mounted) {
      _recordingTimer?.cancel();
      _waveController.stop();
      setState(() => _isRecording = false);
    }
  }

  Future<void> _stopRecording() async {
    _recordingTimer?.cancel();
    _waveController.stop();

    final sttTranscript = await _sttService.stop();
    if (sttTranscript.isNotEmpty && _liveCaption.isEmpty) {
      _liveCaption = sttTranscript;
    }

    if (mounted) setState(() => _isRecording = false);
    final spoken = _liveCaption.trim();
    if (spoken.isNotEmpty && !spoken.startsWith('[Audio recording')) {
      _lastSpokenTranscript = spoken;
    }
    _processExtraction();
  }

  Future<void> _processExtraction() async {
    final spokenText = _liveCaption.trim();
    if (spokenText.isNotEmpty && !spokenText.startsWith('[Audio recording')) {
      debugPrint('[Step2] Using transcript: "$spokenText"');
      await _extractDetails(spokenText);
      return;
    }

    final audioPath = _audioPath ?? _sttService.lastCompletedChunkPath;
    if (audioPath != null) {
      final file = File(audioPath);
      final exists = await file.exists();
      final size = exists ? await file.length() : 0;
      debugPrint('[Step2] Audio file: $audioPath, exists=$exists, size=$size bytes');

      if (exists && size > 1000) {
        await _extractFromAudioFile();
        return;
      }
    }

    if (mounted) {
      final lang = LanguageProvider.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(lang.t('speakClearlyQty'))),
      );
    }
  }

  Future<void> _extractAgain() async {
    final saved = _lastSpokenTranscript;
    if (saved != null && saved.isNotEmpty) {
      debugPrint('[Step2] Re-extracting from saved transcript');
      await _extractDetails(saved);
      return;
    }
    final audioPath = _audioPath ?? _sttService.lastCompletedChunkPath;
    if (audioPath != null && await File(audioPath).exists()) {
      debugPrint('[Step2] Re-extracting from saved audio: $audioPath');
      await _extractFromAudioFile();
      return;
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(LanguageProvider.of(context).t('speakClearlyQty'))),
      );
    }
  }

  Future<void> _extractDetails(String text) async {
    if (text.trim().isNotEmpty) _lastSpokenTranscript = text.trim();
    setState(() => _isExtracting = true);
    debugPrint('[Step2] Sending to /api/ai/extract-step2: "${text.substring(0, text.length.clamp(0, 80))}..."');

    try {
      final uri = Uri.parse('${ApiConfig.baseUrl}/api/ai/extract-step2');
      final resp = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'transcript': text,
          'product_type': widget.draft.productType ?? 'Handmade',
        }),
      ).timeout(const Duration(seconds: 20));

      debugPrint('[Step2] HTTP status: ${resp.statusCode}');
      debugPrint('[Step2] Response: ${resp.body.substring(0, resp.body.length.clamp(0, 400))}');

      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        if (data['success'] == true && data['data'] is Map) {
          final serverData = data['data'] as Map<String, dynamic>;
          debugPrint('[Step2] Extracted: $serverData');
          final hadData = _populateControllers(serverData);
          if (mounted) setState(() => _extractionFailed = !hadData);
        } else {
          if (mounted) setState(() => _extractionFailed = true);
        }
      } else {
        if (mounted) setState(() => _extractionFailed = true);
      }
    } catch (e) {
      debugPrint('[Step2] Backend call failed: $e');
      if (mounted) setState(() => _extractionFailed = true);
    }

    if (mounted) {
      setState(() {
        _isExtracting = false;
        _showExtractedForm = true;
      });
    }
  }

  Future<void> _extractFromAudioFile() async {
    final audioPath = _audioPath ?? _sttService.lastCompletedChunkPath;
    if (audioPath == null) return;
    setState(() => _isExtracting = true);

    final langCode = _selectedLocaleId.split('_').first;

    try {
      final file = File(audioPath);
      final bytes = await file.readAsBytes();
      debugPrint('[Step2 Audio] Uploading ${bytes.length} bytes');

      for (final host in ApiConfig.candidateUrls) {
        try {
          final uri = Uri.parse('$host/api/ai/voice-to-catalog?step=2&language=$langCode');
          debugPrint('[Step2 Audio] Trying: $uri');

          final req = http.MultipartRequest('POST', uri);
          req.files.add(http.MultipartFile.fromBytes(
            'file',
            bytes,
            filename: 'step2_voice.wav',
            contentType: MediaType('audio', 'wav'),
          ));
          final streamed = await req.send().timeout(const Duration(seconds: 30));
          debugPrint('[Step2 Audio] HTTP status: ${streamed.statusCode}');

          if (streamed.statusCode == 200) {
            final body = await streamed.stream.bytesToString();
            debugPrint('[Step2 Audio] Response: ${body.substring(0, body.length.clamp(0, 500))}');

            final data = jsonDecode(body) as Map<String, dynamic>;
            final success = data['success'] as bool? ?? false;
            final transcript = data['transcript'] as String? ?? '';
            final extracted = data['data'] as Map<String, dynamic>?;

            debugPrint('[Step2 Audio] success=$success, transcript="${transcript.substring(0, transcript.length.clamp(0, 100))}"');

            if (transcript.isNotEmpty) _liveCaption = transcript;

            bool hadData = false;
            if (extracted != null) {
              debugPrint('[Step2 Audio] Extracted: $extracted');
              hadData = _populateControllers(extracted);
            }
            if (mounted) {
              setState(() {
                _isExtracting = false;
                _showExtractedForm = true;
                _extractionFailed = !hadData;
              });
            }
            return;
          }
        } catch (e) {
          debugPrint('[Step2 Audio] Host $host failed: $e');
          continue;
        }
      }
    } catch (e) {
      debugPrint('[Step2 Audio] Fatal error: $e');
    }

    if (mounted) {
      setState(() {
        _isExtracting = false;
        _showExtractedForm = true;
        _extractionFailed = true;
      });
    }
  }

  bool _populateControllers(Map<String, dynamic> data) {
    bool any = false;
    if (data['quantity'] != null && data['quantity'].toString().trim().isNotEmpty) {
      _quantityCtrl.text = data['quantity'].toString().trim();
      any = true;
    }
    if (data['production_capacity'] != null && data['production_capacity'].toString().trim().isNotEmpty) {
      _capacityCtrl.text = data['production_capacity'].toString().trim();
      any = true;
    }
    if (data['making_time'] != null && data['making_time'].toString().trim().isNotEmpty) {
      _makingTimeCtrl.text = data['making_time'].toString().trim();
      any = true;
    }
    if (data['making_process'] != null && data['making_process'].toString().trim().isNotEmpty) {
      _makingProcessCtrl.text = data['making_process'].toString().trim();
      any = true;
    }
    if (data['min_order_quantity'] != null && data['min_order_quantity'].toString().trim().isNotEmpty) {
      _moqCtrl.text = data['min_order_quantity'].toString().trim();
      any = true;
    }
    if (data['restocking_time'] != null && data['restocking_time'].toString().trim().isNotEmpty) {
      _restockingTimeCtrl.text = data['restocking_time'].toString().trim();
      any = true;
    }
    return any;
  }

  void _saveDraftFields() {
    final d = widget.draft;
    d.quantity = int.tryParse(_quantityCtrl.text.trim()) ?? d.quantity;
    if (d.isReadyMade) {
      d.minOrderQuantity = int.tryParse(_moqCtrl.text.trim()) ?? d.minOrderQuantity;
      d.restockingTime = _restockingTimeCtrl.text.trim().isNotEmpty ? _restockingTimeCtrl.text.trim() : d.restockingTime;
      d.reorderAvailable = _reorderAvailable;
    } else {
      d.productionCapacity = _capacityCtrl.text.trim().isNotEmpty ? _capacityCtrl.text.trim() : d.productionCapacity;
      d.makingTime = _makingTimeCtrl.text.trim().isNotEmpty ? _makingTimeCtrl.text.trim() : d.makingTime;
      d.makingProcess = _makingProcessCtrl.text.trim().isNotEmpty ? _makingProcessCtrl.text.trim() : d.makingProcess;
    }
  }

  void _saveAndProceedToStep3() {
    _saveDraftFields();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => VoiceStep3StoryScreen(draft: widget.draft),
      ),
    );
  }

  void _onStepTapped(int targetStep) {
    if (targetStep == 2) return;
    _saveDraftFields();
    if (targetStep < 2) {
      Navigator.pop(context);
    } else if (targetStep == 3) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => VoiceStep3StoryScreen(draft: widget.draft)));
    } else if (targetStep == 4) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => SetPriceScreen(draft: widget.draft)));
    } else if (targetStep == 5) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => ReadyToPublishScreen(draft: widget.draft)));
    }
  }

  Future<void> _showLanguageSheet() async {
    await _stopSpeaking();
    _ttsAutoPlayTimer?.cancel();
    if (!mounted) return;
    await DualLanguageSelectorSheet.show(context);
  }

  String get _timerText {
    final m = (_recordingSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (_recordingSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Future<void> _cancelRecording() async {
    _recordingTimer?.cancel();
    _waveController.stop();
    try {
      await _sttService.stop();
    } catch (_) {}
    if (mounted) {
      setState(() => _isRecording = false);
    }
  }

  Future<void> _handleBackStep() async {
    if (_isRecording) {
      await _cancelRecording();
      return;
    }
    if (_isExtracting) return;
    if (_showExtractedForm) {
      setState(() => _showExtractedForm = false);
      return;
    }
    if (_showManualInput) {
      setState(() => _showManualInput = false);
      return;
    }
    _saveDraftFields();
    await _stopSpeaking();
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final lang = LanguageProvider.of(context);
    final activeVoice = lang.currentAiVoiceLanguage;
    _selectedLocaleId = activeVoice.speechLocale;
    _selectedLanguage = activeVoice.name;
    widget.draft.voiceLanguage = activeVoice.speechLocale;
    return ScreenGuidanceScope(
      speakOnEnter: false,
      contextData: ScreenContextData(
        route: AppRoutes.voiceStep2Quantity,
        screenId: 'voice_step2_quantity',
        title: 'Step 2: Quantity & Variants',
        purpose: 'Record or enter stock quantity, price, and product variants.',
        currentStep: 'Step 2 of ${widget.draft.isReadyMade ? 4 : 5}',
        formState: {'showExtractedForm': _showExtractedForm, 'isRecording': _isRecording},
      ),
      child: PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBackStep();
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: GestureDetector(
          onHorizontalDragEnd: (details) {
            if (_isRecording || _isExtracting) return;
            final velocity = details.primaryVelocity ?? 0;
            if (velocity > 250) {
              _handleBackStep();
            } else if (velocity < -250) {
              _saveAndProceedToStep3();
            }
          },
          child: Column(
            children: [
              CatalogueStepHeader(
                currentStep: 2,
                productType: widget.draft.productType,
                onBack: _handleBackStep,
                onStepTapped: _onStepTapped,
                onReplayGuidance: _speakGuidance,
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(AppDimensions.lg),
                  child: _showExtractedForm ? _buildExtractedFormView() : _buildVoiceInputView(),
                ),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }

  Widget _buildStepProgressHeader() {
    final lang = LanguageProvider.of(context);
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: AppDimensions.lg, vertical: AppDimensions.md),
      child: Column(
        children: [
          Row(
            children: [
              _buildStepDot(1, lang.t('details'), true, false),
              _buildStepLine(true),
              _buildStepDot(2, lang.t('quantity'), true, true),
              _buildStepLine(false),
              _buildStepDot(3, lang.t('originStory'), false, false),
            ],
          ),
          const SizedBox(height: AppDimensions.sm),
          Row(
            children: [
              _buildProductThumbnail(),
              const SizedBox(width: AppDimensions.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.draft.productName ?? lang.t('productFallback'),
                      style: AppTextStyles.titleSmall.copyWith(fontWeight: FontWeight.bold),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      _showExtractedForm
                          ? lang.t('reviewQuantity')
                          : lang.t('batayeinKitna'),
                      style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary, fontSize: 11),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStepDot(int step, String label, bool isActive, bool isCurrent) {
    return Expanded(
      child: Column(
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: isCurrent ? AppColors.terracotta : (isActive ? AppColors.oliveGreen : AppColors.borderLight),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: isCurrent
                  ? Text('$step', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold))
                  : (isActive
                      ? const Icon(Icons.check, color: Colors.white, size: 14)
                      : Text('$step', style: const TextStyle(color: Colors.white, fontSize: 11))),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: isCurrent ? FontWeight.bold : FontWeight.normal,
              color: isCurrent ? AppColors.terracotta : AppColors.charcoal,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStepLine(bool isDone) {
    return Container(
      width: 30,
      height: 2,
      color: isDone ? AppColors.oliveGreen : AppColors.borderLight,
      margin: const EdgeInsets.only(bottom: 14),
    );
  }

  Widget _buildProductThumbnail() {
    final path = widget.draft.imagePath;
    if (path == null) return const SizedBox.shrink();

    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppDimensions.radiusSM),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppDimensions.radiusSM),
        child: DraftImageWidget(
          imagePath: path,
          allImages: widget.draft.allImages,
          fit: BoxFit.cover,
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // VOICE INPUT VIEW (GPT Live Caption)
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _buildVoiceInputView() {
    final lang = LanguageProvider.of(context);
    return Column(
      children: [
        _buildGuidingQuestionsCard(),
        const SizedBox(height: AppDimensions.lg),
        if (_isExtracting) ...[
          _buildExtractingIndicator(),
        ] else if (_isRecording) ...[
          _buildLanguageChip(),
          const SizedBox(height: AppDimensions.lg),
          _buildLiveCaptionActiveView(),
        ] else ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.borderLight),
              boxShadow: [
                BoxShadow(
                  color: AppColors.brown.withValues(alpha: 0.05),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _buildLanguageChip(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: AppColors.oliveGreen.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.auto_awesome, size: 13, color: AppColors.oliveGreen),
                          const SizedBox(width: 4),
                          Text(
                            'AI Voice',
                            style: AppTextStyles.caption.copyWith(
                              color: AppColors.oliveGreen,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppDimensions.xl),
                _buildMicButton(),
                if (_liveCaption.isNotEmpty) ...[
                  const SizedBox(height: AppDimensions.lg),
                  _buildCaptionPreview(),
                ],
                const SizedBox(height: AppDimensions.lg),
                const Divider(height: 1),
                const SizedBox(height: AppDimensions.md),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => setState(() => _showManualInput = !_showManualInput),
                        icon: Icon(
                          _showManualInput ? Icons.keyboard_hide_rounded : Icons.keyboard_rounded,
                          size: 17,
                        ),
                        label: Text(
                          _showManualInput ? lang.t('hideTypingInput') : lang.t('orTypeQuantity'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.brown,
                          side: const BorderSide(color: AppColors.borderLight),
                          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => setState(() => _showExtractedForm = true),
                        icon: const Icon(Icons.edit_note_rounded, size: 18),
                        label: Text(
                          lang.t('fillManuallyInstead'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.terracotta,
                          side: BorderSide(color: AppColors.terracotta.withValues(alpha: 0.4)),
                          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                if (_showManualInput) ...[
                  const SizedBox(height: AppDimensions.md),
                  _buildManualInputSection(),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildGuidingQuestionsCard() {
    final lang = LanguageProvider.of(context);

    String mainLabel;
    IconData mainIcon;
    VoidCallback? mainOnTap;

    if (_isTtsSpeaking) {
      mainLabel = lang.t('pause');
      mainIcon = Icons.pause_rounded;
      mainOnTap = _pauseGuidance;
    } else if (_isTtsPaused) {
      mainLabel = lang.t('resume');
      mainIcon = Icons.play_arrow_rounded;
      mainOnTap = _resumeGuidance;
    } else {
      mainLabel = lang.t('listen');
      mainIcon = Icons.volume_up_rounded;
      mainOnTap = _speakGuidance;
    }

    final replayLabel = lang.t('again');

    final guidingQuestions = [
      lang.t('step2GuidingQ1'),
      lang.t('step2GuidingQ2'),
      lang.t('step2GuidingQ3'),
      lang.t('step2GuidingQ4'),
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppDimensions.lg),
      decoration: BoxDecoration(
        color: AppColors.warmBeige.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
        border: Border.all(color: AppColors.terracotta.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.production_quantity_limits_rounded, size: 18, color: AppColors.terracotta),
              const SizedBox(width: AppDimensions.sm),
              Expanded(
                child: Text(
                  lang.t('youCanSpeak'),
                  style: AppTextStyles.titleSmall.copyWith(color: AppColors.terracotta, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              GestureDetector(
                onTap: mainOnTap,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: (_isTtsSpeaking || _isTtsPaused)
                        ? AppColors.terracotta.withValues(alpha: 0.15)
                        : AppColors.terracotta,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        mainIcon,
                        size: 16,
                        color: (_isTtsSpeaking || _isTtsPaused) ? AppColors.terracotta : Colors.white,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        mainLabel,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: (_isTtsSpeaking || _isTtsPaused) ? AppColors.terracotta : Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (_isTtsSpeaking || _isTtsPaused) ...[
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: _replayGuidance,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.brown.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.replay_rounded, size: 14, color: AppColors.brown),
                        const SizedBox(width: 3),
                        Text(
                          replayLabel,
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.brown),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: AppDimensions.sm),
          ...guidingQuestions.map((q) => Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('• ', style: TextStyle(color: AppColors.terracotta, fontWeight: FontWeight.bold)),
                    Expanded(
                      child: Text(q, style: AppTextStyles.bodyMedium.copyWith(color: AppColors.charcoal, fontSize: 13)),
                    ),
                  ],
                ),
              )),
        ],
      ),
    );
  }

  Widget _buildLanguageChip() {
    final lang = LanguageProvider.of(context);
    return GestureDetector(
      onTap: _showLanguageSheet,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppDimensions.md, vertical: AppDimensions.xs),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
          border: Border.all(color: AppColors.terracotta.withValues(alpha: 0.3)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.language, size: 16, color: AppColors.terracotta),
            const SizedBox(width: 6),
            Text('${lang.t('voiceLanguage')}: $_selectedLanguage', style: AppTextStyles.labelMedium.copyWith(color: AppColors.terracotta)),
            const SizedBox(width: 4),
            const Icon(Icons.arrow_drop_down, size: 18, color: AppColors.terracotta),
          ],
        ),
      ),
    );
  }

  Widget _buildMicButton() {
    final lang = LanguageProvider.of(context);
    return Column(
      children: [
        GestureDetector(
          onTap: _startRecording,
          child: Container(
            width: 104,
            height: 104,
            decoration: BoxDecoration(
              color: AppColors.terracotta.withValues(alpha: 0.1),
              shape: BoxShape.circle,
              border: Border.all(
                color: AppColors.terracotta.withValues(alpha: 0.25),
                width: 2,
              ),
            ),
            child: Center(
              child: Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [AppColors.terracotta, Color(0xFF9E3D22)],
                  ),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.terracotta.withValues(alpha: 0.35),
                      blurRadius: 14,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: const Icon(Icons.mic_rounded, color: Colors.white, size: 38),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppDimensions.md),
        Text(
          lang.t('tapToSpeakQuantity'),
          style: AppTextStyles.titleMedium.copyWith(
            color: AppColors.charcoal,
            fontWeight: FontWeight.bold,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 4),
        Text(
          lang.t('stockCapacity'),
          style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildLiveCaptionActiveView() {
    final lang = LanguageProvider.of(context);
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(width: 10, height: 10, decoration: const BoxDecoration(color: AppColors.error, shape: BoxShape.circle)),
            const SizedBox(width: AppDimensions.sm),
            Text(
              '${lang.t('liveListening')}  $_timerText',
              style: AppTextStyles.titleSmall.copyWith(color: AppColors.error, fontWeight: FontWeight.bold, letterSpacing: 0.8),
            ),
          ],
        ),
        const SizedBox(height: AppDimensions.md),
        _buildWaveform(),
        const SizedBox(height: AppDimensions.lg),

        // Live Caption Bubble
        Container(
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 140),
          padding: const EdgeInsets.all(AppDimensions.lg),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(AppDimensions.radiusLG),
            border: Border.all(color: AppColors.terracotta, width: 1.5),
            boxShadow: [
              BoxShadow(color: AppColors.terracotta.withValues(alpha: 0.1), blurRadius: 16, offset: const Offset(0, 4)),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.record_voice_over_rounded, size: 16, color: AppColors.terracotta),
                  const SizedBox(width: 6),
                  Text(lang.t('liveCaptions'), style: AppTextStyles.labelSmall.copyWith(color: AppColors.terracotta, fontWeight: FontWeight.bold)),
                ],
              ),
              const SizedBox(height: AppDimensions.sm),
              Text(
                _liveCaption.isNotEmpty
                    ? _liveCaption
                    : lang.t('listeningToVoiceDetails'),
                style: AppTextStyles.bodyLarge.copyWith(
                  color: _liveCaption.isNotEmpty ? AppColors.charcoal : AppColors.textSecondary,
                  height: 1.45,
                  fontStyle: _liveCaption.isNotEmpty ? FontStyle.normal : FontStyle.italic,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppDimensions.xl),

        SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton(
            onPressed: _stopRecording,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.terracotta,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppDimensions.radiusFull)),
              elevation: 4,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.auto_awesome, size: 20),
                const SizedBox(width: AppDimensions.sm),
                Text(lang.t('doneSpeakingExtractQty'), style: AppTextStyles.buttonMedium.copyWith(color: Colors.white, fontWeight: FontWeight.bold)),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildWaveform() {
    return AnimatedBuilder(
      animation: _waveController,
      builder: (context, child) {
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(24, (i) {
            final h = (8 + (i % 5) * 8) * (0.4 + _waveController.value * 0.6);
            return Container(
              margin: const EdgeInsets.symmetric(horizontal: 2.2),
              width: 3.5,
              height: h,
              decoration: BoxDecoration(
                color: AppColors.terracotta.withValues(alpha: 0.5 + _waveController.value * 0.5),
                borderRadius: BorderRadius.circular(2),
              ),
            );
          }),
        );
      },
    );
  }

  Widget _buildExtractingIndicator() {
    final lang = LanguageProvider.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppDimensions.xl),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppDimensions.radiusLG),
        boxShadow: [
          BoxShadow(color: AppColors.brown.withValues(alpha: 0.08), blurRadius: 10, offset: const Offset(0, 4)),
        ],
      ),
      child: Column(
        children: [
          const SizedBox(
            width: 44,
            height: 44,
            child: CircularProgressIndicator(strokeWidth: 3, valueColor: AlwaysStoppedAnimation(AppColors.terracotta)),
          ),
          const SizedBox(height: AppDimensions.lg),
          Text(lang.t('aiExtractingQty'), style: AppTextStyles.titleMedium.copyWith(color: AppColors.charcoal, fontWeight: FontWeight.bold)),
          const SizedBox(height: AppDimensions.xs),
          Text(lang.t('identifyingStock'), style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary), textAlign: TextAlign.center),
        ],
      ),
    );
  }

  Widget _buildCaptionPreview() {
    final lang = LanguageProvider.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppDimensions.md),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(lang.t('lastSpoken'), style: AppTextStyles.labelSmall.copyWith(color: AppColors.textSecondary)),
          const SizedBox(height: 4),
          Text(_liveCaption, style: AppTextStyles.bodyMedium.copyWith(color: AppColors.charcoal)),
        ],
      ),
    );
  }

  Widget _buildManualInputSection() {
    final lang = LanguageProvider.of(context);
    return Column(
      children: [
        TextField(
          controller: _manualInputCtrl,
          maxLines: 3,
          decoration: InputDecoration(
            hintText: lang.t('manualHintQty'),
            hintStyle: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
              borderSide: BorderSide(color: AppColors.borderLight),
            ),
          ),
        ),
        const SizedBox(height: AppDimensions.sm),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: () {
              final text = _manualInputCtrl.text.trim();
              if (text.isNotEmpty) _extractDetails(text);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.brown,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppDimensions.radiusMD)),
            ),
            child: Text(lang.t('extractFromTyped')),
          ),
        ),
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // EXTRACTED FORM VIEW (Editable Form for Step 2)
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _buildExtractedFormView() {
    final lang = LanguageProvider.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(AppDimensions.md),
          decoration: BoxDecoration(
            color: (_extractionFailed ? AppColors.error : AppColors.oliveGreen).withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
            border: Border.all(color: (_extractionFailed ? AppColors.error : AppColors.oliveGreen).withValues(alpha: 0.3)),
          ),
          child: Row(
            children: [
              Icon(
                _extractionFailed ? Icons.error_outline : Icons.check_circle,
                color: _extractionFailed ? AppColors.error : AppColors.oliveGreen,
                size: 20,
              ),
              const SizedBox(width: AppDimensions.sm),
              Expanded(
                child: Text(
                  _extractionFailed ? lang.t('couldNotReachAI') : lang.t('quantityExtracted'),
                  style: AppTextStyles.bodySmall.copyWith(
                    color: _extractionFailed ? AppColors.error : AppColors.oliveGreen,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              if (_extractionFailed)
                TextButton(
                  onPressed: _extractAgain,
                  child: Text(lang.t('extractAgain'), style: const TextStyle(color: AppColors.terracotta, fontSize: 12)),
                ),
              TextButton(
                onPressed: () => setState(() => _showExtractedForm = false),
                child: Text(lang.t('speakAgain'), style: const TextStyle(color: AppColors.terracotta, fontSize: 12)),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppDimensions.lg),

        _buildFormField(lang.t('readyStockQty'), _quantityCtrl, Icons.inventory_2_outlined, lang.t('hintReadyStock'), keyboardType: TextInputType.number),
        const SizedBox(height: AppDimensions.md),

        if (widget.draft.isReadyMade) ...[
          _buildFormField(lang.t('minOrderQty'), _moqCtrl, Icons.shopping_cart_checkout_rounded, lang.t('hintMoq'), keyboardType: TextInputType.number),
          const SizedBox(height: AppDimensions.md),
          _buildFormField(lang.t('restockingTime'), _restockingTimeCtrl, Icons.local_shipping_outlined, lang.t('hintRestockingTime')),
          const SizedBox(height: AppDimensions.md),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(lang.t('reorderAvailable'), style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600)),
            activeThumbColor: AppColors.terracotta,
            value: _reorderAvailable,
            onChanged: (v) => setState(() => _reorderAvailable = v),
          ),
        ] else ...[
          _buildFormField(lang.t('productionCapacity'), _capacityCtrl, Icons.precision_manufacturing_outlined, lang.t('hintCapacity')),
          const SizedBox(height: AppDimensions.md),
          _buildFormField(lang.t('makingTime'), _makingTimeCtrl, Icons.timer_outlined, lang.t('hintMakingTime')),
          const SizedBox(height: AppDimensions.md),
          _buildFormField(lang.t('makingProcess'), _makingProcessCtrl, Icons.handyman_outlined, lang.t('hintMakingProcess'), maxLines: 6, minLines: 2),
        ],
        const SizedBox(height: AppDimensions.xxl),

        // Previous & Next Buttons
        Row(
          children: [
            OutlinedButton.icon(
              onPressed: () {
                _saveDraftFields();
                Navigator.pop(context);
              },
              icon: const Icon(Icons.arrow_back_rounded, size: 18),
              label: Text(lang.t('previous')),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.charcoal,
                side: const BorderSide(color: AppColors.border),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppDimensions.radiusFull)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: SizedBox(
                height: 52,
                child: ElevatedButton(
                  onPressed: _saveAndProceedToStep3,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.terracotta,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppDimensions.radiusFull)),
                    elevation: 4,
                  ),
                  child: Text(
                    lang.t('saveAndContinueStep3'),
                    style: AppTextStyles.buttonMedium.copyWith(color: Colors.white, fontWeight: FontWeight.bold),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppDimensions.lg),
      ],
    );
  }

  Widget _buildFormField(String label, TextEditingController controller, IconData icon, String hint, {TextInputType keyboardType = TextInputType.text, int maxLines = 1, int? minLines}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 16, color: AppColors.terracotta),
            const SizedBox(width: 6),
            Text(label, style: AppTextStyles.titleSmall.copyWith(fontWeight: FontWeight.bold, fontSize: 13)),
          ],
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          maxLines: maxLines,
          minLines: minLines,
          style: AppTextStyles.bodyMedium.copyWith(color: AppColors.charcoal),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.symmetric(horizontal: AppDimensions.md, vertical: AppDimensions.sm),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppDimensions.radiusSM),
              borderSide: BorderSide(color: AppColors.borderLight),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppDimensions.radiusSM),
              borderSide: const BorderSide(color: AppColors.terracotta, width: 1.5),
            ),
          ),
        ),
      ],
    );
  }
}
