import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/services/api_config.dart';
import '../../../core/services/deepgram_stream_service.dart';
import '../../../core/services/tts_service.dart';
import '../../../core/widgets/catalogue_step_header.dart';
import '../../../core/widgets/dual_language_selector_sheet.dart';
import '../models/product_draft.dart';
import '../../../../core/localization/language_provider.dart';
import 'ready_to_publish_screen.dart';
import 'set_price_screen.dart';
import 'voice_step2_quantity_screen.dart';
import 'voice_step3_story_screen.dart';

class VoiceStep1DetailsScreen extends StatefulWidget {
  final ProductDraft draft;

  const VoiceStep1DetailsScreen({super.key, required this.draft});

  @override
  State<VoiceStep1DetailsScreen> createState() => _VoiceStep1DetailsScreenState();
}

class _VoiceStep1DetailsScreenState extends State<VoiceStep1DetailsScreen>
    with SingleTickerProviderStateMixin {
  // Mode: true = showing extracted form, false = voice recording mode
  bool _showExtractedForm = false;
  bool _extractionHadData = false; // track whether extraction returned anything useful

  // Recording & Live Caption state
  bool _isRecording = false;
  bool _isExtracting = false;
  int _recordingSeconds = 0;
  Timer? _recordingTimer;
  late AnimationController _waveController;
  String _liveCaption = '';
  String? _audioPath;
  String? _errorMessage;
  String? _lastSpokenTranscript;

  // Deepgram streaming STT
  final DeepgramStreamService _sttService = DeepgramStreamService();
  late String _selectedLanguage;
  late String _selectedLocaleId;

  // Category & Product Type Selection (Handmade vs Ready-made ONLY)
  String? _selectedCategory;
  String _selectedProductType = 'Handmade';
  bool _categorySelected = false;
  bool _productTypeSelected = false;

  static const List<Map<String, dynamic>> productCategories = [
    {'id': 'Jewellery', 'icon': Icons.diamond_outlined, 'key': 'catJewellery'},
    {'id': 'Clothing', 'icon': Icons.checkroom_rounded, 'key': 'catClothing'},
    {'id': 'Footwear', 'icon': Icons.hiking_rounded, 'key': 'catFootwear'},
    {'id': 'Electronics', 'icon': Icons.devices_rounded, 'key': 'catElectronics'},
    {'id': 'Home Decor', 'icon': Icons.weekend_rounded, 'key': 'catHomeDecor'},
    {'id': 'Accessories', 'icon': Icons.shopping_bag_outlined, 'key': 'catAccessories'},
    {'id': 'Pottery & Ceramics', 'icon': Icons.emoji_nature_rounded, 'key': 'catPotteryCeramics'},
    {'id': 'Art & Paintings', 'icon': Icons.palette_rounded, 'key': 'catArtPaintings'},
    {'id': 'Wood & Bamboo Craft', 'icon': Icons.park_rounded, 'key': 'catWoodBamboo'},
    {'id': 'Other Products', 'icon': Icons.category_rounded, 'key': 'catOtherProducts'},
  ];

  // Extracted Form Controllers
  late final TextEditingController _productNameCtrl;
  late final TextEditingController _categoryCtrl;
  late final TextEditingController _materialCtrl;
  late final TextEditingController _craftCtrl;
  late final TextEditingController _colorCtrl;
  late final TextEditingController _sizeCtrl;
  late final TextEditingController _weightCtrl;
  late final TextEditingController _descriptionCtrl;
  late final TextEditingController _brandCtrl;
  late final TextEditingController _supplierCtrl;

  // Category-specific dynamic spec controllers
  late final TextEditingController _jewelleryTypeCtrl;
  late final TextEditingController _purityCtrl;
  late final TextEditingController _designCtrl;
  late final TextEditingController _garmentTypeCtrl;
  late final TextEditingController _fitCtrl;
  late final TextEditingController _shoeTypeCtrl;
  late final TextEditingController _soleTypeCtrl;
  late final TextEditingController _modelCtrl;
  late final TextEditingController _specsCtrl;
  late final TextEditingController _compatibilityCtrl;

  // Handmade switches
  bool _customizationAvailable = false;
  bool _bulkOrderAvailable = false;

  // Manual text input toggle in voice mode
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
    _selectedProductType = d.isReadyMade ? 'Ready-made' : 'Handmade';
    if (d.category != null && d.category!.isNotEmpty) {
      _selectedCategory = d.category;
      _categorySelected = true;
    }
    if (d.productName != null && d.productName!.isNotEmpty) {
      _productTypeSelected = true;
    }

    _selectedLocaleId = d.voiceLanguage;
    final matchedLang = LanguageProvider.supportedLanguages.firstWhere(
      (l) => l.speechLocale == _selectedLocaleId,
      orElse: () => LanguageProvider.supportedLanguages.first,
    );
    _selectedLanguage = matchedLang.name;
    _productNameCtrl = TextEditingController(text: d.productName ?? '');
    _categoryCtrl = TextEditingController(text: d.category ?? '');
    _materialCtrl = TextEditingController(text: d.material ?? '');
    _craftCtrl = TextEditingController(text: d.craft ?? '');
    _colorCtrl = TextEditingController(text: d.color ?? '');
    _sizeCtrl = TextEditingController(text: d.size ?? '');
    _weightCtrl = TextEditingController(text: d.weight ?? '');
    _descriptionCtrl = TextEditingController(text: d.description ?? '');
    _brandCtrl = TextEditingController(text: d.brand ?? '');
    _supplierCtrl = TextEditingController(text: d.supplierDetails ?? '');

    _jewelleryTypeCtrl = TextEditingController(text: d.categorySpecs['jewellery_type'] ?? '');
    _purityCtrl = TextEditingController(text: d.categorySpecs['purity'] ?? '');
    _designCtrl = TextEditingController(text: d.categorySpecs['design'] ?? '');
    _garmentTypeCtrl = TextEditingController(text: d.categorySpecs['garment_type'] ?? '');
    _fitCtrl = TextEditingController(text: d.categorySpecs['fit'] ?? '');
    _shoeTypeCtrl = TextEditingController(text: d.categorySpecs['shoe_type'] ?? '');
    _soleTypeCtrl = TextEditingController(text: d.categorySpecs['sole_type'] ?? '');
    _modelCtrl = TextEditingController(text: d.categorySpecs['model'] ?? '');
    _specsCtrl = TextEditingController(text: d.categorySpecs['specifications'] ?? '');
    _compatibilityCtrl = TextEditingController(text: d.categorySpecs['compatibility'] ?? '');

    _customizationAvailable = d.customizationAvailable ?? false;
    _bulkOrderAvailable = d.bulkOrderAvailable ?? false;

    if (d.productName != null && d.productName!.isNotEmpty) {
      _showExtractedForm = true;
      _extractionHadData = true;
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
    final key = !_categorySelected
        ? 'selectCategoryTts'
        : (!_productTypeSelected
            ? 'selectProductType'
            : (_selectedProductType == 'Ready-made' ? 'step1ReadyMadeTts' : 'step1TtsGuidance'));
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
    _productNameCtrl.dispose();
    _categoryCtrl.dispose();
    _materialCtrl.dispose();
    _craftCtrl.dispose();
    _colorCtrl.dispose();
    _sizeCtrl.dispose();
    _weightCtrl.dispose();
    _descriptionCtrl.dispose();
    _brandCtrl.dispose();
    _supplierCtrl.dispose();
    _jewelleryTypeCtrl.dispose();
    _purityCtrl.dispose();
    _designCtrl.dispose();
    _garmentTypeCtrl.dispose();
    _fitCtrl.dispose();
    _shoeTypeCtrl.dispose();
    _soleTypeCtrl.dispose();
    _modelCtrl.dispose();
    _specsCtrl.dispose();
    _compatibilityCtrl.dispose();
    _manualInputCtrl.dispose();
    _sttService.dispose();
    super.dispose();
  }

  Future<void> _speakGuidance() async {
    final lang = LanguageProvider.of(context);
    final voiceLang = lang.aiVoiceLangCode;
    final key = !_categorySelected
        ? 'selectCategoryTts'
        : (!_productTypeSelected
            ? 'selectProductType'
            : (_selectedProductType == 'Ready-made' ? 'step1ReadyMadeTts' : 'step1TtsGuidance'));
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
      _errorMessage = null;
    });

    _waveController.repeat(reverse: true);
    _recordingTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (mounted) setState(() => _recordingSeconds++);
    });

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
    if (spoken.isNotEmpty) _lastSpokenTranscript = spoken;
    _processExtraction();
  }

  Future<void> _processExtraction() async {
    final spokenText = _liveCaption.trim();
    if (spokenText.isNotEmpty) {
      debugPrint('[Process] Using transcript: "$spokenText"');
      await _extractDetailsFromText(spokenText);
      return;
    }

    // Try audio fallback from DeepgramStreamService
    final audioPath = _audioPath ?? _sttService.lastCompletedChunkPath;
    if (audioPath != null) {
      final file = File(audioPath);
      final exists = await file.exists();
      final size = exists ? await file.length() : 0;
      debugPrint('[Process] Audio file: $audioPath, exists=$exists, size=$size bytes');

      if (exists && size > 1000) {
        await _extractFromAudioFile();
        return;
      }
    }

    if (mounted) {
      final lang = LanguageProvider.of(context);
      setState(() {
        _errorMessage = lang.t('noSpeechDetected');
        _isExtracting = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(lang.t('speakClearly')),
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }

  Future<void> _extractAgain() async {
    final saved = _lastSpokenTranscript;
    if (saved != null && saved.isNotEmpty) {
      debugPrint('[Extract] Re-extracting from saved transcript');
      await _extractDetailsFromText(saved);
      return;
    }
    final audioPath = _audioPath ?? _sttService.lastCompletedChunkPath;
    if (audioPath != null && await File(audioPath).exists()) {
      debugPrint('[Extract] Re-extracting from saved audio: $audioPath');
      await _extractFromAudioFile();
      return;
    }
    if (mounted) {
      setState(() => _errorMessage = LanguageProvider.of(context).t('noSpeechDetected'));
    }
  }

  Future<void> _extractDetailsFromText(String text) async {
    if (text.trim().isNotEmpty) _lastSpokenTranscript = text.trim();
    if (mounted) setState(() => _isExtracting = true);

    debugPrint('[Extract] Sending to backend extract-step1: "${text.substring(0, text.length.clamp(0, 80))}..."');

    try {
      final uri = Uri.parse('${ApiConfig.baseUrl}/api/ai/extract-step1');
      debugPrint('[Extract] POST $uri');

      final request = http.MultipartRequest('POST', uri);
      request.fields['transcript'] = text;
      request.fields['product_type'] = _selectedProductType;
      if (_selectedCategory != null && _selectedCategory!.isNotEmpty) {
        request.fields['category'] = _selectedCategory!;
      }

      final imageBytes = await _loadDraftImageBytes();
      if (imageBytes != null) {
        request.files.add(http.MultipartFile.fromBytes(
          'image',
          imageBytes,
          filename: 'product.jpg',
          contentType: MediaType('image', 'jpeg'),
        ));
        debugPrint('[Extract] Attaching product photo (${imageBytes.length} bytes)');
      }

      final streamed = await request.send().timeout(const Duration(seconds: 30));
      final resp = await http.Response.fromStream(streamed);

      debugPrint('[Extract] HTTP status: ${resp.statusCode}');
      debugPrint('[Extract] Response body: ${resp.body.substring(0, resp.body.length.clamp(0, 500))}');

      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        if (data['success'] == true && data['data'] is Map) {
          final extracted = data['data'] as Map<String, dynamic>;
          debugPrint('[Extract] Extracted data: $extracted');
          _populateControllersFromServer(extracted);
          _saveTowardsDraft(text);
          if (mounted) {
            final lang = LanguageProvider.of(context);
            setState(() {
              _isExtracting = false;
              _showExtractedForm = true;
              _extractionHadData = _hasAnyData(extracted);
              _errorMessage = _extractionHadData ? null : lang.t('extractionNoData');
            });
          }
          return;
        } else {
          debugPrint('[Extract] Backend returned success=false or no data: $data');
        }
      }
    } catch (e) {
      debugPrint('[Extract] Backend call failed: $e');
    }

    // Backend failed — show form with whatever we have
    _saveTowardsDraft(text);
    if (mounted) {
      final lang = LanguageProvider.of(context);
      setState(() {
        _isExtracting = false;
        _showExtractedForm = true;
        _extractionHadData = false;
        _errorMessage = lang.t('couldNotReachAI');
      });
    }
  }

  Future<List<int>?> _loadDraftImageBytes() async {
    final path = widget.draft.imagePath;
    if (path == null || path.isEmpty) return null;
    try {
      if (path.startsWith('data:')) {
        final comma = path.indexOf(',');
        if (comma < 0) return null;
        return base64Decode(path.substring(comma + 1));
      }
      final file = File(path);
      if (await file.exists()) return await file.readAsBytes();
    } catch (e) {
      debugPrint('[Extract] Could not read draft image: $e');
    }
    return null;
  }

  Future<void> _extractFromAudioFile() async {
    final audioPath = _audioPath ?? _sttService.lastCompletedChunkPath;
    if (audioPath == null) return;
    if (mounted) setState(() => _isExtracting = true);

    final langCode = _selectedLocaleId.split('_').first;

    try {
      final file = File(audioPath);
      final bytes = await file.readAsBytes();
      debugPrint('[AudioUpload] File size: ${bytes.length} bytes');

      for (final host in ApiConfig.candidateUrls) {
        try {
          final uri = Uri.parse('$host/api/ai/voice-to-catalog?step=1&language=$langCode');
          debugPrint('[AudioUpload] Trying: $uri');

          final req = http.MultipartRequest('POST', uri);
          req.files.add(http.MultipartFile.fromBytes(
            'file',
            bytes,
            filename: 'step1_voice.wav',
            contentType: MediaType('audio', 'wav'),
          ));
          final imageBytes = await _loadDraftImageBytes();
          if (imageBytes != null) {
            req.files.add(http.MultipartFile.fromBytes(
              'image',
              imageBytes,
              filename: 'product.jpg',
              contentType: MediaType('image', 'jpeg'),
            ));
          }

          final streamed = await req.send().timeout(const Duration(seconds: 30));
          debugPrint('[AudioUpload] HTTP status: ${streamed.statusCode}');

          if (streamed.statusCode == 200) {
            final body = await streamed.stream.bytesToString();
            debugPrint('[AudioUpload] Response: ${body.substring(0, body.length.clamp(0, 600))}');

            final data = jsonDecode(body) as Map<String, dynamic>;
            final success = data['success'] as bool? ?? false;
            final transcript = data['transcript'] as String? ?? '';
            final extracted = data['data'] as Map<String, dynamic>?;

            debugPrint('[AudioUpload] success=$success, transcript="${transcript.substring(0, transcript.length.clamp(0, 100))}"');
            debugPrint('[AudioUpload] extracted=$extracted');

            if (!success) {
              if (mounted) {
                final errorMsg = data['error'] as String? ?? LanguageProvider.of(context).t('transcriptionFailed');
                setState(() {
                  _isExtracting = false;
                  _errorMessage = errorMsg;
                  _showExtractedForm = true;
                  _extractionHadData = false;
                });
              }
              return;
            }

            if (transcript.isNotEmpty) {
              _liveCaption = transcript;
            }

            if (extracted != null) {
              _populateControllersFromServer(extracted);
              _saveTowardsDraft(transcript);
              final hadData = _hasAnyData(extracted);
              if (mounted) {
                final lang = LanguageProvider.of(context);
                setState(() {
                  _isExtracting = false;
                  _showExtractedForm = true;
                  _extractionHadData = hadData;
                  _errorMessage = hadData ? null : lang.t('speechHeardButNoExtract');
                });
              }
            } else {
              _saveTowardsDraft(transcript);
              if (mounted) {
                final lang = LanguageProvider.of(context);
                setState(() {
                  _isExtracting = false;
                  _showExtractedForm = true;
                  _extractionHadData = false;
                  _errorMessage = lang.t('noDetailsExtracted');
                });
              }
            }
            return;
          }
        } catch (e) {
          debugPrint('[AudioUpload] Host $host failed: $e');
          continue;
        }
      }
    } catch (e) {
      debugPrint('[AudioUpload] Fatal error: $e');
    }

    // All hosts failed
    if (mounted) {
      final lang = LanguageProvider.of(context);
      setState(() {
        _isExtracting = false;
        _showExtractedForm = true;
        _extractionHadData = false;
        _errorMessage = lang.t('couldNotConnectAI');
      });
    }
  }

  /// Populate controllers from server data.
  /// Server data always wins — overwrite whatever was there before.
  void _populateControllersFromServer(Map<String, dynamic> data) {
    debugPrint('[Populate] Populating controllers from: $data');

    final name = _str(data['product_name']);
    final cat = _str(data['category']);
    final mat = _str(data['material']);
    final craft = _str(data['craft']);
    final brand = _str(data['brand']);
    final supplier = _str(data['supplier_details']);
    final color = _str(data['color']);
    final size = _str(data['size']);
    final weight = _str(data['weight']);
    final desc = _str(data['description']);

    // Use setState to trigger rebuild after controller text changes
    if (mounted) {
      setState(() {
        if (name != null) _productNameCtrl.text = name;
        if (_selectedCategory != null && _selectedCategory!.isNotEmpty) {
          _categoryCtrl.text = _selectedCategory!;
        } else if (cat != null) {
          _categoryCtrl.text = cat;
        }
        if (mat != null) _materialCtrl.text = mat;
        if (craft != null && _selectedProductType == 'Handmade') _craftCtrl.text = craft;
        if (brand != null && _selectedProductType == 'Ready-made') _brandCtrl.text = brand;
        if (supplier != null && _selectedProductType == 'Ready-made') _supplierCtrl.text = supplier;
        if (color != null) _colorCtrl.text = color;
        // Keep the size already detected from the product photo, only fill empty
        if (size != null && _sizeCtrl.text.trim().isEmpty) _sizeCtrl.text = size;
        if (weight != null) _weightCtrl.text = weight;
        if (desc != null) _descriptionCtrl.text = desc;
      });
    }

    debugPrint('[Populate] product_name="${_productNameCtrl.text}" category="${_categoryCtrl.text}" material="${_materialCtrl.text}"');
  }

  void _saveTowardsDraft(String transcript) {
    widget.draft.voiceTranscript = transcript;
  }

  bool _hasAnyData(Map<String, dynamic> data) {
    return [
      'product_name',
      'category',
      'material',
      'craft',
      'brand',
      'supplier_details',
      'color',
      'size',
      'weight',
      'description',
    ].any((k) => _str(data[k]) != null);
  }

  String? _str(dynamic v) {
    if (v == null) return null;
    final s = v.toString().trim();
    if (s.isEmpty || s.toLowerCase() == 'null') return null;
    return s;
  }

  void _saveDraftFields() {
    final d = widget.draft;
    d.setProductType(_selectedProductType);
    d.productName = _productNameCtrl.text.trim().isNotEmpty ? _productNameCtrl.text.trim() : d.productName;
    final cat = _categoryCtrl.text.trim().isNotEmpty ? _categoryCtrl.text.trim() : _selectedCategory;
    d.category = (cat != null && cat.isNotEmpty) ? cat : d.category;
    d.material = _materialCtrl.text.trim().isNotEmpty ? _materialCtrl.text.trim() : d.material;
    d.color = _colorCtrl.text.trim().isNotEmpty ? _colorCtrl.text.trim() : d.color;
    d.size = _sizeCtrl.text.trim().isNotEmpty ? _sizeCtrl.text.trim() : d.size;
    d.weight = _weightCtrl.text.trim().isNotEmpty ? _weightCtrl.text.trim() : d.weight;
    d.description = _descriptionCtrl.text.trim().isNotEmpty ? _descriptionCtrl.text.trim() : d.description;

    if (_selectedProductType == 'Handmade') {
      d.craft = _craftCtrl.text.trim().isNotEmpty ? _craftCtrl.text.trim() : d.craft;
      d.customizationAvailable = _customizationAvailable;
      d.bulkOrderAvailable = _bulkOrderAvailable;
    } else {
      d.brand = _brandCtrl.text.trim().isNotEmpty ? _brandCtrl.text.trim() : d.brand;
      d.supplierDetails = _supplierCtrl.text.trim().isNotEmpty ? _supplierCtrl.text.trim() : d.supplierDetails;
    }

    // Save category-specific specs
    void putSpec(String key, TextEditingController ctrl) {
      final val = ctrl.text.trim();
      if (val.isNotEmpty) {
        d.categorySpecs[key] = val;
      } else {
        d.categorySpecs.remove(key);
      }
    }

    if (_selectedCategory == 'Jewellery') {
      putSpec('jewellery_type', _jewelleryTypeCtrl);
      putSpec('purity', _purityCtrl);
      putSpec('design', _designCtrl);
    } else if (_selectedCategory == 'Clothing') {
      putSpec('garment_type', _garmentTypeCtrl);
      putSpec('fit', _fitCtrl);
    } else if (_selectedCategory == 'Footwear') {
      putSpec('shoe_type', _shoeTypeCtrl);
      putSpec('sole_type', _soleTypeCtrl);
    } else if (_selectedCategory == 'Electronics') {
      putSpec('model', _modelCtrl);
      putSpec('specifications', _specsCtrl);
      putSpec('compatibility', _compatibilityCtrl);
    }
  }

  void _saveAndProceedToStep2() {
    _saveDraftFields();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => VoiceStep2QuantityScreen(draft: widget.draft),
      ),
    );
  }

  void _onStepTapped(int targetStep) {
    if (targetStep == 1) return;
    _saveDraftFields();
    if (targetStep == 2) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => VoiceStep2QuantityScreen(draft: widget.draft)),
      );
    } else if (targetStep == 3) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => VoiceStep3StoryScreen(draft: widget.draft)),
      );
    } else if (targetStep == 4) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => SetPriceScreen(draft: widget.draft)),
      );
    } else if (targetStep == 5) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ReadyToPublishScreen(draft: widget.draft)),
      );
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
      setState(() {
        _isRecording = false;
      });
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
    if (_productTypeSelected) {
      setState(() => _productTypeSelected = false);
      return;
    }
    if (_categorySelected) {
      setState(() => _categorySelected = false);
      return;
    }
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
    return PopScope(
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
            } else if (velocity < -250 && _categorySelected && _productTypeSelected) {
              _saveAndProceedToStep2();
            }
          },
          child: Column(
            children: [
              CatalogueStepHeader(
                currentStep: 1,
                productType: _selectedProductType,
                onBack: _handleBackStep,
                onStepTapped: _onStepTapped,
                onReplayGuidance: _speakGuidance,
              ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppDimensions.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (widget.draft.imagePath != null) ...[
                      Row(
                        children: [
                          _buildProductThumbnail(),
                          const SizedBox(width: AppDimensions.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _showExtractedForm
                                      ? lang.t('reviewProductDetails')
                                      : lang.t('tellAboutYourProduct'),
                                  style: AppTextStyles.titleSmall.copyWith(fontWeight: FontWeight.bold),
                                ),
                                Text(
                                  _showExtractedForm
                                      ? lang.t('aiExtractedDetails')
                                      : lang.t('speakNaturally'),
                                  style: AppTextStyles.bodySmall.copyWith(
                                    color: AppColors.textSecondary,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppDimensions.md),
                    ],
                    _showExtractedForm ? _buildExtractedFormView() : _buildVoiceInputView(),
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

  Widget _buildStepProgressHeader() {
    final lang = LanguageProvider.of(context);
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: AppDimensions.lg, vertical: AppDimensions.md),
      child: Column(
        children: [
          Row(
            children: [
              _buildStepDot(1, lang.t('details'), true, true),
              _buildStepLine(false),
              _buildStepDot(2, lang.t('quantity'), false, false),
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
                      _showExtractedForm ? lang.t('reviewProductDetails') : lang.t('tellAboutYourProduct'),
                      style: AppTextStyles.titleSmall.copyWith(fontWeight: FontWeight.bold),
                    ),
                    Text(
                      _showExtractedForm
                          ? lang.t('aiExtractedDetails')
                          : lang.t('speakNaturally'),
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
              child: Text(
                '$step',
                style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
              ),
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

    Widget img;
    if (widget.draft.isBase64Image) {
      final b64 = path.contains(',') ? path.split(',').last : path;
      img = Image.memory(base64Decode(b64), fit: BoxFit.cover);
    } else {
      img = Image.file(File(path), fit: BoxFit.cover);
    }

    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppDimensions.radiusSM),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppDimensions.radiusSM),
        child: img,
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // VOICE INPUT VIEW
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _buildVoiceInputView() {
    final lang = LanguageProvider.of(context);
    return Column(
      children: [
        _buildCategorySelector(lang),
        const SizedBox(height: AppDimensions.md),
        if (_categorySelected) ...[
          _buildProductTypeSelector(lang),
          const SizedBox(height: AppDimensions.md),
        ],
        if (_categorySelected && _productTypeSelected) ...[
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
                            _showManualInput ? lang.t('hideTypingInput') : lang.t('orTypeDetails'),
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
      ],
    );
  }

  Widget _buildCategorySelector(LanguageProvider lang) {
    if (_categorySelected && _selectedCategory != null) {
      final matched = productCategories.firstWhere(
        (c) => c['id'] == _selectedCategory,
        orElse: () => {'id': _selectedCategory, 'icon': Icons.category_rounded, 'key': ''},
      );
      final label = (matched['key'] as String).isNotEmpty
          ? lang.t(matched['key'] as String)
          : _selectedCategory!;
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
          border: Border.all(color: AppColors.terracotta.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            Icon(matched['icon'] as IconData, color: AppColors.terracotta, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    lang.t('selectedCategory'),
                    style: AppTextStyles.caption.copyWith(color: AppColors.textSecondary),
                  ),
                  Text(
                    label,
                    style: AppTextStyles.titleSmall.copyWith(
                      fontWeight: FontWeight.bold,
                      color: AppColors.charcoal,
                    ),
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: () => setState(() => _categorySelected = false),
              child: Text(lang.t('change'), style: const TextStyle(color: AppColors.terracotta)),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          lang.t('selectProductCategory'),
          style: AppTextStyles.titleMedium.copyWith(
            fontWeight: FontWeight.bold,
            color: AppColors.charcoal,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          lang.t('selectProductCategoryDesc'),
          style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(height: AppDimensions.md),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: productCategories.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 2.5,
          ),
          itemBuilder: (ctx, i) {
            final cat = productCategories[i];
            final id = cat['id'] as String;
            final isSelected = _selectedCategory == id;
            return InkWell(
              onTap: () {
                setState(() {
                  _selectedCategory = id;
                  _categoryCtrl.text = id;
                  widget.draft.category = id;
                  _categorySelected = true;
                  _ttsAutoPlayed = false;
                });
                _autoPlayGuidance();
              },
              borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppColors.terracotta.withValues(alpha: 0.1)
                      : AppColors.surface,
                  borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
                  border: Border.all(
                    color: isSelected ? AppColors.terracotta : AppColors.borderLight,
                    width: isSelected ? 1.5 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(cat['icon'] as IconData, color: AppColors.terracotta, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        lang.t(cat['key'] as String),
                        style: AppTextStyles.bodySmall.copyWith(
                          fontWeight: FontWeight.w600,
                          color: AppColors.charcoal,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildProductTypeSelector(LanguageProvider lang) {
    if (_productTypeSelected) {
      final isReadyMade = _selectedProductType == 'Ready-made';
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.terracotta.withValues(alpha: 0.35)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.terracotta.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                isReadyMade ? Icons.storefront_rounded : Icons.handyman_rounded,
                color: AppColors.terracotta,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    lang.t('selectProductType'),
                    style: AppTextStyles.caption.copyWith(color: AppColors.textSecondary),
                  ),
                  Text(
                    isReadyMade ? lang.t('readyMadeReselling') : lang.t('handmadeSelfMade'),
                    style: AppTextStyles.titleSmall.copyWith(
                      fontWeight: FontWeight.bold,
                      color: AppColors.charcoal,
                    ),
                  ),
                ],
              ),
            ),
            TextButton.icon(
              onPressed: () => setState(() => _productTypeSelected = false),
              icon: const Icon(Icons.swap_horiz_rounded, size: 16, color: AppColors.terracotta),
              label: Text(
                lang.t('change'),
                style: const TextStyle(color: AppColors.terracotta, fontWeight: FontWeight.w600),
              ),
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          lang.t('selectProductType'),
          style: AppTextStyles.titleMedium.copyWith(
            fontWeight: FontWeight.bold,
            color: AppColors.charcoal,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          lang.t('selectProductCategoryDesc'),
          style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(height: 12),
        _buildTypeChip(
          value: 'Handmade',
          label: lang.t('handmadeSelfMade'),
          subtitle: lang.t('productTypeHandmadeDesc'),
          icon: Icons.handyman_rounded,
          accentColor: AppColors.terracotta,
        ),
        const SizedBox(height: 10),
        _buildTypeChip(
          value: 'Ready-made',
          label: lang.t('readyMadeReselling'),
          subtitle: lang.t('productTypeReadyMadeDesc'),
          icon: Icons.storefront_rounded,
          accentColor: AppColors.oliveGreen,
        ),
      ],
    );
  }

  Widget _buildTypeChip({
    required String value,
    required String label,
    required String subtitle,
    required IconData icon,
    required Color accentColor,
  }) {
    final isSelected = _productTypeSelected && _selectedProductType == value;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          setState(() {
            _selectedProductType = value;
            _productTypeSelected = true;
            widget.draft.setProductType(value);
            _ttsAutoPlayed = false;
          });
          _autoPlayGuidance();
        },
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isSelected ? accentColor.withValues(alpha: 0.08) : AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected ? accentColor : AppColors.borderLight,
              width: isSelected ? 1.8 : 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, size: 24, color: accentColor),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: AppTextStyles.titleSmall.copyWith(
                        color: AppColors.charcoal,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                isSelected ? Icons.check_circle_rounded : Icons.arrow_forward_ios_rounded,
                size: isSelected ? 22 : 16,
                color: isSelected ? accentColor : AppColors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<String> _getDynamicQuestions(LanguageProvider lang) {
    final isReadyMade = _selectedProductType == 'Ready-made';
    switch (_selectedCategory) {
      case 'Jewellery':
        return isReadyMade
            ? [
                lang.t('qJewelleryType'),
                lang.t('qBrandSupplier'),
                lang.t('qPurityWeight'),
                lang.t('qDesignColor'),
              ]
            : [
                lang.t('qJewelleryType'),
                lang.t('qCraftMaterial'),
                lang.t('qPurityWeight'),
                lang.t('qDesignColor'),
              ];
      case 'Clothing':
        return isReadyMade
            ? [
                lang.t('qGarmentType'),
                lang.t('qBrandSupplier'),
                lang.t('qFabricSizes'),
                lang.t('qColorsFit'),
              ]
            : [
                lang.t('qGarmentType'),
                lang.t('qCraftFabric'),
                lang.t('qSizesFit'),
                lang.t('qColorsDesign'),
              ];
      case 'Footwear':
        return isReadyMade
            ? [
                lang.t('qShoeType'),
                lang.t('qBrandSupplier'),
                lang.t('qMaterialSole'),
                lang.t('qSizesColors'),
              ]
            : [
                lang.t('qShoeType'),
                lang.t('qCraftMaterial'),
                lang.t('qSoleType'),
                lang.t('qSizesColors'),
              ];
      case 'Electronics':
        return [
          lang.t('qBrandModel'),
          lang.t('qSpecifications'),
          lang.t('qCompatibility'),
          lang.t('qSupplierWarranty'),
        ];
      default:
        return isReadyMade
            ? [
                lang.t('qProductNameBrand'),
                lang.t('qMaterialColor'),
                lang.t('qSizeWeight'),
                lang.t('qSupplierSpecs'),
              ]
            : [
                lang.t('step1GuidingQ1'),
                lang.t('step1GuidingQ2'),
                lang.t('step1GuidingQ3'),
                lang.t('step1GuidingQ4'),
              ];
    }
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
              const Icon(Icons.help_outline_rounded, size: 18, color: AppColors.terracotta),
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
          ..._getDynamicQuestions(lang).map((q) => Padding(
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
            Text(
              '${lang.t('voiceLanguage')}: $_selectedLanguage',
              style: AppTextStyles.labelMedium.copyWith(color: AppColors.terracotta),
            ),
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
          lang.t('tapToSpeakDetails'),
          style: AppTextStyles.titleMedium.copyWith(
            color: AppColors.charcoal,
            fontWeight: FontWeight.bold,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 4),
        Text(
          lang.t('bolnaShuru'),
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
            Container(
              width: 10,
              height: 10,
              decoration: const BoxDecoration(color: AppColors.error, shape: BoxShape.circle),
            ),
            const SizedBox(width: AppDimensions.sm),
            Text(
              '${lang.t('liveListening')}  $_timerText',
              style: AppTextStyles.titleSmall.copyWith(
                color: AppColors.error,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.8,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppDimensions.md),
        _buildWaveform(),
        const SizedBox(height: AppDimensions.lg),
        Container(
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 140),
          padding: const EdgeInsets.all(AppDimensions.lg),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(AppDimensions.radiusLG),
            border: Border.all(color: AppColors.terracotta, width: 1.5),
            boxShadow: [
              BoxShadow(
                color: AppColors.terracotta.withValues(alpha: 0.1),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.record_voice_over_rounded, size: 16, color: AppColors.terracotta),
                  const SizedBox(width: 6),
                  Text(
                    lang.t('liveCaptions'),
                    style: AppTextStyles.labelSmall.copyWith(color: AppColors.terracotta, fontWeight: FontWeight.bold),
                  ),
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
                Text(
                  lang.t('doneSpeakingExtract'),
                  style: AppTextStyles.buttonMedium.copyWith(color: Colors.white, fontWeight: FontWeight.bold),
                ),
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
          Text(
            lang.t('aiExtracting'),
            style: AppTextStyles.titleMedium.copyWith(color: AppColors.charcoal, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: AppDimensions.xs),
          Text(
            lang.t('identifyingProduct'),
            style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
            textAlign: TextAlign.center,
          ),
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

  Widget _buildManualToggle() {
    final lang = LanguageProvider.of(context);
    return GestureDetector(
      onTap: () => setState(() => _showManualInput = !_showManualInput),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppDimensions.sm),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              _showManualInput ? Icons.keyboard_hide : Icons.keyboard,
              size: 18,
              color: AppColors.terracotta,
            ),
            const SizedBox(width: 6),
            Text(
              _showManualInput ? lang.t('hideTypingInput') : lang.t('orTypeDetails'),
              style: AppTextStyles.labelMedium.copyWith(color: AppColors.terracotta, fontWeight: FontWeight.bold),
            ),
          ],
        ),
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
            hintText: 'e.g. Main bamboo ki tokri banata hoon. Brown rang ki hai. Size 12 inch hai.',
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
              if (text.isNotEmpty) {
                _extractDetailsFromText(text);
              }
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
  // EXTRACTED FORM VIEW
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _buildExtractedFormView() {
    final lang = LanguageProvider.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Status banner
        if (_errorMessage != null)
          _buildErrorBanner()
        else if (_extractionHadData)
          _buildSuccessBanner()
        else
          _buildWarningBanner(),

        const SizedBox(height: AppDimensions.lg),

        _buildCategorySelector(lang),
        const SizedBox(height: AppDimensions.sm),
        _buildProductTypeSelector(lang),
        const SizedBox(height: AppDimensions.md),

        _buildFormField(lang.t('productTitle'), _productNameCtrl, Icons.shopping_bag_outlined, lang.t('hintProductTitle')),
        const SizedBox(height: AppDimensions.md),
        _buildFormField(lang.t('category'), _categoryCtrl, Icons.category_outlined, lang.t('hintCategory')),
        const SizedBox(height: AppDimensions.md),

        // Product-Type Specific Primary Fields
        if (_selectedProductType == 'Ready-made') ...[
          _buildFormField(lang.t('brandName'), _brandCtrl, Icons.verified_outlined, lang.t('hintBrandName')),
          const SizedBox(height: AppDimensions.md),
          _buildFormField(lang.t('supplierDetails'), _supplierCtrl, Icons.local_shipping_outlined, lang.t('hintSupplierDetails')),
          const SizedBox(height: AppDimensions.md),
        ] else ...[
          _buildFormField(lang.t('craftTechnique'), _craftCtrl, Icons.handyman_outlined, lang.t('hintCraft')),
          const SizedBox(height: AppDimensions.md),
        ],

        // Category-Specific Dynamic Fields
        if (_selectedCategory == 'Jewellery') ...[
          _buildFormField(lang.t('jewelleryType'), _jewelleryTypeCtrl, Icons.diamond_outlined, lang.t('hintJewelleryType')),
          const SizedBox(height: AppDimensions.md),
          Row(
            children: [
              Expanded(child: _buildFormField(lang.t('purityCarat'), _purityCtrl, Icons.workspace_premium_outlined, lang.t('hintPurity'))),
              const SizedBox(width: AppDimensions.md),
              Expanded(child: _buildFormField(lang.t('designStyle'), _designCtrl, Icons.auto_awesome_outlined, lang.t('hintDesign'))),
            ],
          ),
          const SizedBox(height: AppDimensions.md),
        ] else if (_selectedCategory == 'Clothing') ...[
          Row(
            children: [
              Expanded(child: _buildFormField(lang.t('garmentType'), _garmentTypeCtrl, Icons.checkroom_rounded, lang.t('hintGarmentType'))),
              const SizedBox(width: AppDimensions.md),
              Expanded(child: _buildFormField(lang.t('fitStyle'), _fitCtrl, Icons.straighten_rounded, lang.t('hintFit'))),
            ],
          ),
          const SizedBox(height: AppDimensions.md),
        ] else if (_selectedCategory == 'Footwear') ...[
          Row(
            children: [
              Expanded(child: _buildFormField(lang.t('shoeType'), _shoeTypeCtrl, Icons.hiking_rounded, lang.t('hintShoeType'))),
              const SizedBox(width: AppDimensions.md),
              Expanded(child: _buildFormField(lang.t('soleType'), _soleTypeCtrl, Icons.layers_outlined, lang.t('hintSoleType'))),
            ],
          ),
          const SizedBox(height: AppDimensions.md),
        ] else if (_selectedCategory == 'Electronics') ...[
          _buildFormField(lang.t('modelNumber'), _modelCtrl, Icons.devices_outlined, lang.t('hintModel')),
          const SizedBox(height: AppDimensions.md),
          _buildFormField(lang.t('specifications'), _specsCtrl, Icons.tune_rounded, lang.t('hintSpecifications'), maxLines: 3, minLines: 1),
          const SizedBox(height: AppDimensions.md),
          _buildFormField(lang.t('compatibility'), _compatibilityCtrl, Icons.usb_rounded, lang.t('hintCompatibility')),
          const SizedBox(height: AppDimensions.md),
        ],

        _buildFormField(lang.t('material'), _materialCtrl, Icons.texture_outlined, lang.t('hintMaterial')),
        const SizedBox(height: AppDimensions.md),
        _buildFormField(lang.t('colors'), _colorCtrl, Icons.palette_outlined, lang.t('hintColors')),
        const SizedBox(height: AppDimensions.md),
        Row(
          children: [
            Expanded(child: _buildFormField(lang.t('sizeDimensions'), _sizeCtrl, Icons.straighten_outlined, lang.t('hintSize'))),
            const SizedBox(width: AppDimensions.md),
            Expanded(child: _buildFormField(lang.t('weight'), _weightCtrl, Icons.scale_outlined, lang.t('hintWeight'))),
          ],
        ),
        const SizedBox(height: AppDimensions.md),
        _buildFormField(lang.t('description'), _descriptionCtrl, Icons.description_outlined, lang.t('hintDescription'), maxLines: 6, minLines: 2),

        if (_selectedProductType == 'Handmade') ...[
          const SizedBox(height: AppDimensions.md),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(lang.t('customizationAvailable'), style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600)),
            activeThumbColor: AppColors.terracotta,
            value: _customizationAvailable,
            onChanged: (v) => setState(() => _customizationAvailable = v),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(lang.t('bulkOrderAvailable'), style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600)),
            activeThumbColor: AppColors.terracotta,
            value: _bulkOrderAvailable,
            onChanged: (v) => setState(() => _bulkOrderAvailable = v),
          ),
        ],
        const SizedBox(height: AppDimensions.xl),

        Row(
          children: [
            OutlinedButton.icon(
              onPressed: () => Navigator.pop(context),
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
                  onPressed: _saveAndProceedToStep2,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.terracotta,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppDimensions.radiusFull)),
                    elevation: 4,
                  ),
                  child: Text(
                    lang.t('saveAndContinueStep2'),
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

  Widget _buildSuccessBanner() {
    final lang = LanguageProvider.of(context);
    return Container(
      padding: const EdgeInsets.all(AppDimensions.md),
      decoration: BoxDecoration(
        color: AppColors.oliveGreen.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
        border: Border.all(color: AppColors.oliveGreen.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.check_circle, color: AppColors.oliveGreen, size: 20),
          const SizedBox(width: AppDimensions.sm),
          Expanded(
            child: Text(
              lang.t('detailsExtracted'),
              style: AppTextStyles.bodySmall.copyWith(color: AppColors.oliveGreen, fontWeight: FontWeight.bold),
            ),
          ),
          TextButton(
            onPressed: () => setState(() {
              _showExtractedForm = false;
              _errorMessage = null;
            }),
            child: Text(lang.t('speakAgain'), style: const TextStyle(color: AppColors.terracotta, fontSize: 12)),
          ),
        ],
      ),
    );
  }

  Widget _buildWarningBanner() {
    final lang = LanguageProvider.of(context);
    return Container(
      padding: const EdgeInsets.all(AppDimensions.md),
      decoration: BoxDecoration(
        color: Colors.orange.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
        border: Border.all(color: Colors.orange.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.warning_amber_rounded, color: Colors.orange, size: 20),
          const SizedBox(width: AppDimensions.sm),
          Expanded(
            child: Text(
              lang.t('speechHeardNoDetails'),
              style: AppTextStyles.bodySmall.copyWith(color: Colors.orange.shade800, fontWeight: FontWeight.bold),
            ),
          ),
          TextButton(
            onPressed: _extractAgain,
            child: Text(lang.t('extractAgain'), style: const TextStyle(color: AppColors.terracotta, fontSize: 12)),
          ),
          TextButton(
            onPressed: () => setState(() {
              _showExtractedForm = false;
              _errorMessage = null;
            }),
            child: Text(lang.t('speakAgain'), style: const TextStyle(color: AppColors.terracotta, fontSize: 12)),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorBanner() {
    final lang = LanguageProvider.of(context);
    return Container(
      padding: const EdgeInsets.all(AppDimensions.md),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: AppColors.error, size: 20),
          const SizedBox(width: AppDimensions.sm),
          Expanded(
            child: Text(
              _errorMessage ?? 'Something went wrong.',
              style: AppTextStyles.bodySmall.copyWith(color: AppColors.error, fontWeight: FontWeight.bold),
            ),
          ),
          TextButton(
            onPressed: _extractAgain,
            child: Text(lang.t('extractAgain'), style: const TextStyle(color: AppColors.terracotta, fontSize: 12)),
          ),
          TextButton(
            onPressed: () => setState(() {
              _showExtractedForm = false;
              _errorMessage = null;
            }),
            child: Text(lang.t('speakAgain'), style: const TextStyle(color: AppColors.terracotta, fontSize: 12)),
          ),
        ],
      ),
    );
  }

  Widget _buildFormField(
    String label,
    TextEditingController controller,
    IconData icon,
    String hint, {
    int maxLines = 1,
    int? minLines,
  }) {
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
