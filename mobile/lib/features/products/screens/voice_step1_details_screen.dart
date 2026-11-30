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
import '../../../core/services/fast_catalog_extractor.dart';
import '../../../core/services/tts_service.dart';
import '../../../core/widgets/catalogue_step_header.dart';
import '../../../core/widgets/pulsing_mic_button.dart';
import '../../../core/widgets/voice_mute_button.dart';
import '../models/product_draft.dart';
import '../../../../core/localization/language_provider.dart';
import 'voice_step2_quantity_screen.dart';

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

  // Product category first selection
  String? _selectedCategory;

  // Product type selection ('Handmade', 'Ready-made', 'Imported/Trading')
  late String _selectedProductType;

  // Deepgram streaming STT
  final DeepgramStreamService _sttService = DeepgramStreamService();
  late String _selectedLanguage;
  late String _selectedLocaleId;

  // Extracted Form Controllers
  late final TextEditingController _productNameCtrl;
  late final TextEditingController _categoryCtrl;
  late final TextEditingController _materialCtrl;
  late final TextEditingController _craftCtrl;
  late final TextEditingController _colorCtrl;
  late final TextEditingController _sizeCtrl;
  late final TextEditingController _weightCtrl;
  late final TextEditingController _descriptionCtrl;

  // Additional dynamic type-specific controllers
  late final TextEditingController _brandCtrl;
  late final TextEditingController _supplierDetailsCtrl;
  late final TextEditingController _countryOfOriginCtrl;
  late final TextEditingController _sourcingLocationCtrl;
  late final TextEditingController _productGradeCtrl;
  late final TextEditingController _warehouseLocationCtrl;
  late final TextEditingController _makingTimeCtrl;
  late final TextEditingController _productionCapacityCtrl;
  late final TextEditingController _quantityCtrl;
  bool _customizationAvailable = false;
  bool _bulkOrderAvailable = true;

  // Manual text input toggle in voice mode
  bool _showManualInput = false;
  final TextEditingController _manualInputCtrl = TextEditingController();

  // TTS
  final TtsService _ttsService = TtsService();
  bool _isTtsSpeaking = false;
  bool _isTtsPaused = false;
  bool _ttsAutoPlayed = false;
  Timer? _ttsAutoPlayTimer;

  static const List<Map<String, dynamic>> productCategories = [
    {'name': 'Apparel & Fashion', 'icon': Icons.checkroom_rounded, 'hint': 'Clothing, Sarees, Kurtas, Fabrics'},
    {'name': 'Jewelry & Accessories', 'icon': Icons.diamond_outlined, 'hint': 'Necklaces, Earrings, Rings, Bags'},
    {'name': 'Footwear & Leather', 'icon': Icons.ice_skating_outlined, 'hint': 'Shoes, Juttis, Sandals, Belts'},
    {'name': 'Pottery & Ceramics', 'icon': Icons.coffee_rounded, 'hint': 'Vases, Pots, Bowls, Planters'},
    {'name': 'Home & Living', 'icon': Icons.chair_rounded, 'hint': 'Decor, Cushions, Rugs, Lighting'},
    {'name': 'Wood & Bamboo Craft', 'icon': Icons.forest_outlined, 'hint': 'Carvings, Furniture, Utensils'},
    {'name': 'Art & Paintings', 'icon': Icons.palette_outlined, 'hint': 'Canvas, Folk Art, Portraits, Murals'},
    {'name': 'Beauty & Personal Care', 'icon': Icons.spa_outlined, 'hint': 'Soaps, Oils, Cosmetics, Wellness'},
    {'name': 'Electronics & Gadgets', 'icon': Icons.devices_rounded, 'hint': 'Accessories, Smart gear, Devices'},
    {'name': 'Other Products & Crafts', 'icon': Icons.category_outlined, 'hint': 'Stationery, Toys, Metalware'},
  ];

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
    _selectedCategory = (d.category != null && d.category!.trim().isNotEmpty)
        ? d.category!.trim()
        : null;
    _selectedProductType = d.productType ?? 'Handmade';
    _selectedLocaleId = d.voiceLanguage;
    final matchedLang = LanguageProvider.supportedLanguages.firstWhere(
      (l) => l.speechLocale == _selectedLocaleId,
      orElse: () => LanguageProvider.supportedLanguages.first,
    );
    _selectedLanguage = matchedLang.name;
    _productNameCtrl = TextEditingController(text: d.productName ?? '');
    _categoryCtrl = TextEditingController(text: _selectedCategory ?? '');
    _materialCtrl = TextEditingController(text: d.material ?? '');
    _craftCtrl = TextEditingController(text: d.craft ?? '');
    _colorCtrl = TextEditingController(text: d.color ?? '');
    _sizeCtrl = TextEditingController(text: d.size ?? '');
    _weightCtrl = TextEditingController(text: d.weight ?? '');
    _descriptionCtrl = TextEditingController(text: d.description ?? '');

    _brandCtrl = TextEditingController(text: d.brand ?? '');
    _supplierDetailsCtrl = TextEditingController(text: d.supplierDetails ?? '');
    _countryOfOriginCtrl = TextEditingController(text: d.countryOfOrigin ?? '');
    _sourcingLocationCtrl = TextEditingController(text: d.sourcingLocation ?? '');
    _productGradeCtrl = TextEditingController(text: d.productGrade ?? '');
    _warehouseLocationCtrl = TextEditingController(text: d.warehouseLocation ?? '');
    _makingTimeCtrl = TextEditingController(text: d.makingTime ?? '');
    _productionCapacityCtrl = TextEditingController(text: d.productionCapacity ?? '');
    _quantityCtrl = TextEditingController(text: d.quantity?.toString() ?? '');
    _customizationAvailable = d.customizationAvailable ?? false;
    _bulkOrderAvailable = d.bulkOrderAvailable ?? true;

    if (d.productName != null && d.productName!.isNotEmpty) {
      _showExtractedForm = true;
      _extractionHadData = true;
    }

    if (!_showExtractedForm && !_ttsAutoPlayed) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _autoPlayGuidance());
    }
  }

  String _getTtsGuidanceText(LanguageProvider lang) {
    final catPrefix = (_selectedCategory != null && _selectedCategory!.isNotEmpty)
        ? 'For $_selectedCategory: '
        : '';
    if (_selectedProductType == 'Ready-made') {
      return catPrefix + lang.getTtsGuidance('step1TtsGuidanceReadyMade');
    } else if (_selectedProductType == 'Imported/Trading' || _selectedProductType == 'Imported') {
      return catPrefix + lang.getTtsGuidance('step1TtsGuidanceImported');
    } else {
      return catPrefix + lang.getTtsGuidance('step1TtsGuidance');
    }
  }

  void _autoPlayGuidance() {
    if (!mounted || _ttsAutoPlayed) return;
    _ttsAutoPlayed = true;
    final lang = LanguageProvider.of(context);
    final voiceCode = lang.aiVoiceLangCode;
    final text = _getTtsGuidanceText(lang);
    _ttsService.speak(text, language: voiceCode);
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
    _supplierDetailsCtrl.dispose();
    _countryOfOriginCtrl.dispose();
    _sourcingLocationCtrl.dispose();
    _productGradeCtrl.dispose();
    _warehouseLocationCtrl.dispose();
    _makingTimeCtrl.dispose();
    _productionCapacityCtrl.dispose();
    _quantityCtrl.dispose();
    _manualInputCtrl.dispose();
    _sttService.dispose();
    super.dispose();
  }

  Future<void> _speakGuidance() async {
    final lang = LanguageProvider.of(context);
    final voiceCode = lang.aiVoiceLangCode;
    final text = _getTtsGuidanceText(lang);
    await _ttsService.speak(text, language: voiceCode);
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

    debugPrint('[Extract] Processing transcript: "${text.substring(0, text.length.clamp(0, 80))}..."');

    // Step A: Fast on-device extraction fallback / prefill
    final localData = FastCatalogExtractor.extract(text);
    final hasLocal = _hasAnyData(localData);
    if (hasLocal) {
      _populateControllersFromServer(localData);
      if (localData['quantity'] is int) {
        widget.draft.quantity = localData['quantity'] as int;
      }
      if (localData['production_capacity'] is String) {
        widget.draft.productionCapacity = localData['production_capacity'] as String;
      }
      if (localData['making_time'] is String) {
        widget.draft.makingTime = localData['making_time'] as String;
      }
    }

    try {
      final uri = Uri.parse('${ApiConfig.baseUrl}/api/ai/extract-step1');
      debugPrint('[Extract] POST $uri');

      final request = http.MultipartRequest('POST', uri);
      request.fields['transcript'] = text;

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
              _extractionHadData = _hasAnyData(extracted) || hasLocal;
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

    // Backend failed — show form with local extraction or whatever we have
    _saveTowardsDraft(text);
    if (mounted) {
      final lang = LanguageProvider.of(context);
      setState(() {
        _isExtracting = false;
        _showExtractedForm = true;
        _extractionHadData = hasLocal;
        _errorMessage = hasLocal ? null : lang.t('couldNotReachAI');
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
    final color = _str(data['color']);
    final size = _str(data['size']);
    final weight = _str(data['weight']);
    final desc = _str(data['description']);

    // Use setState to trigger rebuild after controller text changes
    if (mounted) {
      setState(() {
        if (name != null) _productNameCtrl.text = name;
        if (cat != null) _categoryCtrl.text = cat;
        if (mat != null) _materialCtrl.text = mat;
        if (craft != null) _craftCtrl.text = craft;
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
    return ['product_name', 'category', 'material', 'craft', 'color', 'size', 'weight', 'description']
        .any((k) => _str(data[k]) != null);
  }

  String? _str(dynamic v) {
    if (v == null) return null;
    final s = v.toString().trim();
    if (s.isEmpty || s.toLowerCase() == 'null') return null;
    return s;
  }

  void _saveAndProceedToStep2() {
    final d = widget.draft;
    d.productType = _selectedProductType;
    d.productName = _productNameCtrl.text.trim().isNotEmpty ? _productNameCtrl.text.trim() : d.productName;
    d.category = _categoryCtrl.text.trim().isNotEmpty ? _categoryCtrl.text.trim() : d.category;
    d.material = _materialCtrl.text.trim().isNotEmpty ? _materialCtrl.text.trim() : d.material;
    d.color = _colorCtrl.text.trim().isNotEmpty ? _colorCtrl.text.trim() : d.color;
    d.size = _sizeCtrl.text.trim().isNotEmpty ? _sizeCtrl.text.trim() : d.size;
    d.weight = _weightCtrl.text.trim().isNotEmpty ? _weightCtrl.text.trim() : d.weight;
    d.description = _descriptionCtrl.text.trim().isNotEmpty ? _descriptionCtrl.text.trim() : d.description;

    if (d.isHandmade) {
      d.craft = _craftCtrl.text.trim().isNotEmpty ? _craftCtrl.text.trim() : d.craft;
      d.makingTime = _makingTimeCtrl.text.trim().isNotEmpty ? _makingTimeCtrl.text.trim() : d.makingTime;
      d.productionCapacity = _productionCapacityCtrl.text.trim().isNotEmpty ? _productionCapacityCtrl.text.trim() : d.productionCapacity;
      if (_quantityCtrl.text.trim().isNotEmpty) {
        d.quantity = int.tryParse(_quantityCtrl.text.trim()) ?? d.quantity;
      }
      d.customizationAvailable = _customizationAvailable;
      d.bulkOrderAvailable = _bulkOrderAvailable;
    } else if (d.isReadyMade) {
      d.brand = _brandCtrl.text.trim().isNotEmpty ? _brandCtrl.text.trim() : d.brand;
      d.supplierDetails = _supplierDetailsCtrl.text.trim().isNotEmpty ? _supplierDetailsCtrl.text.trim() : d.supplierDetails;
    } else if (d.isImported) {
      d.countryOfOrigin = _countryOfOriginCtrl.text.trim().isNotEmpty ? _countryOfOriginCtrl.text.trim() : d.countryOfOrigin;
      d.sourcingLocation = _sourcingLocationCtrl.text.trim().isNotEmpty ? _sourcingLocationCtrl.text.trim() : d.sourcingLocation;
      d.productGrade = _productGradeCtrl.text.trim().isNotEmpty ? _productGradeCtrl.text.trim() : d.productGrade;
      d.warehouseLocation = _warehouseLocationCtrl.text.trim().isNotEmpty ? _warehouseLocationCtrl.text.trim() : d.warehouseLocation;
      d.supplierDetails = _supplierDetailsCtrl.text.trim().isNotEmpty ? _supplierDetailsCtrl.text.trim() : d.supplierDetails;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => VoiceStep2QuantityScreen(draft: widget.draft),
      ),
    );
  }

  void _showLanguageSheet() {
    final lang = LanguageProvider.of(context);

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppDimensions.radiusLG)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: AppDimensions.md),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: AppColors.divider, borderRadius: BorderRadius.circular(2)),
              ),
              const SizedBox(height: AppDimensions.md),
              Text(lang.t('selectVoiceLanguage'), style: AppTextStyles.titleMedium),
              const SizedBox(height: AppDimensions.sm),
              ...LanguageProvider.supportedLanguages.map((l) {
                final isSelected = _selectedLocaleId == l.speechLocale;
                return ListTile(
                  title: Text(
                    '${l.nativeName} (${l.name})',
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: isSelected ? AppColors.terracotta : AppColors.charcoal,
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                  trailing: isSelected ? const Icon(Icons.check, color: AppColors.terracotta) : null,
                  onTap: () async {
                    await _stopSpeaking();
                    _ttsAutoPlayTimer?.cancel();
                    if (!ctx.mounted) return;
                    setState(() {
                      _selectedLanguage = l.name;
                      _selectedLocaleId = l.speechLocale;
                      widget.draft.voiceLanguage = l.speechLocale;
                    });
                    Navigator.pop(ctx);
                  },
                );
              }),
              const SizedBox(height: AppDimensions.md),
            ],
          ),
        );
      },
    );
  }

  String get _timerText {
    final m = (_recordingSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (_recordingSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragEnd: (details) {
          if (details.primaryVelocity != null) {
            if (details.primaryVelocity! > 250) {
              if (Navigator.canPop(context)) Navigator.pop(context);
            } else if (details.primaryVelocity! < -250) {
              _saveAndProceedToStep2();
            }
          }
        },
        child: Column(
          children: [
            CatalogueStepHeader(
              currentStep: 1,
              productType: _selectedProductType,
              onBack: () => Navigator.pop(context),
              onStepTapped: (step) {
                if (step == 2) {
                  _saveAndProceedToStep2();
                }
              },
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
              color: isCurrent ? AppColors.terracotta : (isActive ? AppColors.success : AppColors.borderLight),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: isCurrent
                  ? Text(
                      '$step',
                      style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                    )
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
      color: isDone ? AppColors.success : AppColors.borderLight,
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

  Widget _buildProductTypeSelector() {
    final lang = LanguageProvider.of(context);
    final types = [
      {'key': 'Handmade', 'label': lang.t('productTypeHandmade'), 'icon': Icons.handyman_outlined},
      {'key': 'Ready-made', 'label': lang.t('productTypeReadyMade'), 'icon': Icons.storefront_outlined},
      {'key': 'Imported/Trading', 'label': lang.t('productTypeImported'), 'icon': Icons.local_shipping_outlined},
    ];

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: AppDimensions.md),
      padding: const EdgeInsets.all(AppDimensions.md),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
        border: Border.all(color: AppColors.borderLight),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.tune_rounded, size: 16, color: AppColors.terracotta),
              const SizedBox(width: 6),
              Text(
                lang.t('selectProductType'),
                style: AppTextStyles.labelMedium.copyWith(fontWeight: FontWeight.bold, color: AppColors.charcoal),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: types.map((t) {
              final isSelected = _selectedProductType == t['key'];
              return Expanded(
                child: GestureDetector(
                  onTap: () {
                    if (_selectedProductType != t['key']) {
                      setState(() {
                        _selectedProductType = t['key'] as String;
                        widget.draft.setProductType(_selectedProductType);
                      });
                      _speakGuidance();
                    }
                  },
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                    decoration: BoxDecoration(
                      color: isSelected ? AppColors.terracotta.withValues(alpha: 0.12) : AppColors.surface,
                      borderRadius: BorderRadius.circular(AppDimensions.radiusSM),
                      border: Border.all(
                        color: isSelected ? AppColors.terracotta : AppColors.borderLight,
                        width: isSelected ? 1.5 : 1,
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          t['icon'] as IconData,
                          size: 18,
                          color: isSelected ? AppColors.terracotta : AppColors.textSecondary,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          t['label'] as String,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                            color: isSelected ? AppColors.terracotta : AppColors.charcoal,
                          ),
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  void _onCategorySelected(String category) {
    setState(() {
      _selectedCategory = category;
      _categoryCtrl.text = category;
      widget.draft.category = category;
    });
    _speakGuidance();
  }

  Widget _buildCategorySelector() {
    final isCategoryChosen = _selectedCategory != null && _selectedCategory!.isNotEmpty;

    if (isCategoryChosen) {
      final matched = productCategories.firstWhere(
        (c) => c['name'] == _selectedCategory,
        orElse: () => {'name': _selectedCategory!, 'icon': Icons.category_outlined, 'hint': ''},
      );
      final icon = matched['icon'] as IconData;

      return Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: AppDimensions.md),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
          border: Border.all(color: const Color(0xFFBAC8E0), width: 1.2),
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
                color: const Color(0xFF2563EB).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, color: const Color(0xFF2563EB), size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Step 1: Product Category',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    _selectedCategory!,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1F1F1F),
                    ),
                  ),
                ],
              ),
            ),
            OutlinedButton(
              onPressed: () {
                setState(() {
                  _selectedCategory = null;
                });
              },
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF1F1F1F),
                side: const BorderSide(color: Color(0xFFBAC8E0)),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppDimensions.radiusSM)),
              ),
              child: const Text('Change', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      );
    }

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
            color: Colors.black.withValues(alpha: 0.04),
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
                  color: const Color(0xFF2563EB).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Icon(Icons.grid_view_rounded, size: 16, color: Color(0xFF2563EB)),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Step 1: Choose Product Category First',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1F1F1F),
                      ),
                    ),
                    Text(
                      'Select category to unlock dynamic workflow & questions',
                      style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: productCategories.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
              childAspectRatio: 2.6,
            ),
            itemBuilder: (context, index) {
              final cat = productCategories[index];
              final name = cat['name'] as String;
              final icon = cat['icon'] as IconData;
              final isSel = _selectedCategory == name;

              return InkWell(
                onTap: () => _onCategorySelected(name),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: isSel ? const Color(0xFFEBDBD3) : const Color(0xFFF5F4F7),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isSel ? const Color(0xFF2563EB) : const Color(0xFFBAC8E0).withValues(alpha: 0.6),
                      width: isSel ? 1.5 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        icon,
                        size: 20,
                        color: isSel ? const Color(0xFF2563EB) : const Color(0xFF1F1F1F),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          name,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: isSel ? FontWeight.bold : FontWeight.w500,
                            color: const Color(0xFF1F1F1F),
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
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // VOICE INPUT VIEW
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _buildVoiceInputView() {
    final isCategoryChosen = _selectedCategory != null && _selectedCategory!.isNotEmpty;

    return Column(
      children: [
        _buildCategorySelector(),
        if (isCategoryChosen) ...[
          _buildProductTypeSelector(),
          _buildGuidingQuestionsCard(),
          const SizedBox(height: AppDimensions.lg),
          _buildLanguageChip(),
          const SizedBox(height: AppDimensions.xl),
          if (_isExtracting) ...[
            _buildExtractingIndicator(),
          ] else if (_isRecording) ...[
            _buildLiveCaptionActiveView(),
          ] else ...[
            _buildMicButton(),
            const SizedBox(height: AppDimensions.xl),
            if (_liveCaption.isNotEmpty) _buildCaptionPreview(),
            const SizedBox(height: AppDimensions.md),
            _buildManualToggle(),
            if (_showManualInput) ...[
              const SizedBox(height: AppDimensions.md),
              _buildManualInputSection(),
            ],
          ],
        ],
      ],
    );
  }

  List<String> _getDynamicQuestions(LanguageProvider lang) {
    final cat = _selectedCategory ?? '';
    final type = _selectedProductType;

    if (cat == 'Apparel & Fashion') {
      if (type == 'Handmade') {
        return [
          'What fabric is used? (Pure Cotton, Chanderi Silk, Khadi)',
          'What embroidery or weaving technique was used? (Ajrakh, Zardozi)',
          'What sizes and color variants are available?',
          'What care instructions or handmade qualities should buyers know?',
        ];
      } else if (type == 'Ready-made') {
        return [
          'What is the brand name and fabric composition?',
          'What sizes (S/M/L/XL) and fits are in stock?',
          'Is retail packaging or labeling included?',
          'What are the wash care and return guidelines?',
        ];
      } else {
        return [
          'Which country was it imported from?',
          'What is the garment brand / classification?',
          'What international size charts apply?',
          'What are the minimum wholesale order quantities?',
        ];
      }
    } else if (cat == 'Footwear & Leather') {
      if (type == 'Handmade') {
        return [
          'What upper and sole materials are crafted? (Genuine Leather, Jute)',
          'What handcrafted stitching or jutti style was used?',
          'What shoe sizes are readily available?',
          'How long does crafting each pair take?',
        ];
      } else if (type == 'Ready-made') {
        return [
          'What is the footwear brand and model name?',
          'What sole and cushioning type (EVA, Rubber, Memory Foam)?',
          'What shoe size run (UK 6-11) is in stock?',
          'Is standard retail box packaging included?',
        ];
      } else {
        return [
          'Which country was the footwear imported from?',
          'What are the grade and customs certification specifications?',
          'What are the bulk carton packaging and MOQ terms?',
          'What is the restock lead time for high-volume orders?',
        ];
      }
    } else if (cat == 'Jewelry & Accessories') {
      if (type == 'Handmade') {
        return [
          'What metal, stones, or beads were hand-assembled?',
          'What traditional jewelry technique was used (Meenakari, Kundan)?',
          'What are the dimensions or weight specifications?',
          'Is custom sizing or design modification available?',
        ];
      } else {
        return [
          'What is the brand / metal plating specification?',
          'What gemstones or materials are featured?',
          'Is gift or velvet box packaging provided?',
          'What are the minimum order quantities and hallmark details?',
        ];
      }
    }

    if (type == 'Ready-made') {
      return [
        lang.t('step1ReadyMadeQ1'),
        lang.t('step1ReadyMadeQ2'),
        lang.t('step1ReadyMadeQ3'),
        lang.t('step1ReadyMadeQ4'),
      ];
    } else if (type == 'Imported/Trading' || type == 'Imported') {
      return [
        lang.t('step1ImportedQ1'),
        lang.t('step1ImportedQ2'),
        lang.t('step1ImportedQ3'),
        lang.t('step1ImportedQ4'),
      ];
    } else {
      return [
        lang.t('step1HandmadeQ1'),
        lang.t('step1HandmadeQ2'),
        lang.t('step1HandmadeQ3'),
        lang.t('step1HandmadeQ4'),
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
    final questions = _getDynamicQuestions(lang);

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
          ...questions.map((q) => Padding(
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
    return PulsingMicButton(
      isRecording: false,
      onTap: _startRecording,
      idleLabel: lang.t('tapToSpeakDetails'),
    );
  }

  Widget _buildLiveCaptionActiveView() {
    final lang = LanguageProvider.of(context);
    return Column(
      children: [
        PulsingMicButton(
          isRecording: true,
          onTap: _stopRecording,
          timerText: _timerText,
          listeningLabel: lang.t('liveListening'),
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
            border: Border.all(color: const Color(0xFF2563EB), width: 1.5),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF2563EB).withValues(alpha: 0.1),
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
                  const Icon(Icons.record_voice_over_rounded, size: 16, color: Color(0xFF2563EB)),
                  const SizedBox(width: 6),
                  Text(
                    lang.t('liveCaptions'),
                    style: AppTextStyles.labelSmall.copyWith(color: const Color(0xFF2563EB), fontWeight: FontWeight.bold),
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
              backgroundColor: const Color(0xFF2563EB),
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

        const SizedBox(height: AppDimensions.md),
        _buildProductTypeSelector(),
        const SizedBox(height: AppDimensions.sm),

        // Product Title (Common to all)
        _buildFormField(lang.t('productTitle'), _productNameCtrl, Icons.shopping_bag_outlined, lang.t('hintProductTitle')),
        const SizedBox(height: AppDimensions.md),

        // Type-specific details
        if (_selectedProductType == 'Handmade') ...[
          _buildFormField(lang.t('craftTechnique'), _craftCtrl, Icons.handyman_outlined, lang.t('hintCraft')),
          const SizedBox(height: AppDimensions.md),
          _buildFormField(lang.t('material'), _materialCtrl, Icons.texture_outlined, lang.t('hintMaterial')),
          const SizedBox(height: AppDimensions.md),
          Row(
            children: [
              Expanded(child: _buildFormField(lang.t('makingTimeLabel'), _makingTimeCtrl, Icons.timer_outlined, 'e.g. 3 days')),
              const SizedBox(width: AppDimensions.md),
              Expanded(child: _buildFormField(lang.t('productionCapacityLabel'), _productionCapacityCtrl, Icons.factory_outlined, 'e.g. 50 pcs/mo')),
            ],
          ),
          const SizedBox(height: AppDimensions.md),
          _buildFormField(lang.t('availableStock'), _quantityCtrl, Icons.inventory_2_outlined, 'e.g. 15'),
          const SizedBox(height: AppDimensions.md),
          // Customization & Bulk Order Toggles
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppDimensions.md, vertical: AppDimensions.xs),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(AppDimensions.radiusSM),
              border: Border.all(color: AppColors.borderLight),
            ),
            child: Column(
              children: [
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  activeColor: AppColors.terracotta,
                  title: Text(lang.t('customizationAvailable'), style: AppTextStyles.bodyMedium),
                  value: _customizationAvailable,
                  onChanged: (val) => setState(() => _customizationAvailable = val),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  activeColor: AppColors.terracotta,
                  title: Text(lang.t('bulkOrderAvailable'), style: AppTextStyles.bodyMedium),
                  value: _bulkOrderAvailable,
                  onChanged: (val) => setState(() => _bulkOrderAvailable = val),
                ),
              ],
            ),
          ),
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
        ] else if (_selectedProductType == 'Ready-made') ...[
          _buildFormField(lang.t('category'), _categoryCtrl, Icons.category_outlined, lang.t('hintCategory')),
          const SizedBox(height: AppDimensions.md),
          _buildFormField(lang.t('brand'), _brandCtrl, Icons.branding_watermark_outlined, 'e.g. Zara, Raymond, Local'),
          const SizedBox(height: AppDimensions.md),
          _buildFormField(lang.t('material'), _materialCtrl, Icons.texture_outlined, 'Fabric / material specifications'),
          const SizedBox(height: AppDimensions.md),
          _buildFormField(lang.t('colors'), _colorCtrl, Icons.palette_outlined, 'Available colors (Red, Blue, Green)'),
          const SizedBox(height: AppDimensions.md),
          _buildFormField(lang.t('sizeDimensions'), _sizeCtrl, Icons.straighten_outlined, 'Available sizes (S, M, L, XL, XXL)'),
          const SizedBox(height: AppDimensions.md),
          _buildFormField(lang.t('supplierDetails'), _supplierDetailsCtrl, Icons.business_outlined, 'Vendor / wholesale distributor'),
          const SizedBox(height: AppDimensions.md),
          _buildFormField(lang.t('description'), _descriptionCtrl, Icons.description_outlined, 'Brand or product description (optional)', maxLines: 6, minLines: 2),
        ] else ...[
          // Imported / Trading
          _buildFormField(lang.t('filterCategory'), _categoryCtrl, Icons.category_outlined, 'Commercial category'),
          const SizedBox(height: AppDimensions.md),
          _buildFormField(lang.t('countryOfOrigin'), _countryOfOriginCtrl, Icons.public_outlined, 'Country of origin (e.g. Vietnam, Germany)'),
          const SizedBox(height: AppDimensions.md),
          _buildFormField(lang.t('sourcingLocation'), _sourcingLocationCtrl, Icons.location_on_outlined, 'Sourcing hub / port location'),
          const SizedBox(height: AppDimensions.md),
          _buildFormField(lang.t('productGrade'), _productGradeCtrl, Icons.verified_outlined, 'Grade A, Premium, OEM spec'),
          const SizedBox(height: AppDimensions.md),
          _buildFormField(lang.t('warehouseLocation'), _warehouseLocationCtrl, Icons.warehouse_outlined, 'Depot or warehouse location'),
          const SizedBox(height: AppDimensions.md),
          _buildFormField(lang.t('supplierDetails'), _supplierDetailsCtrl, Icons.storefront_outlined, 'Supplier / importer details'),
          const SizedBox(height: AppDimensions.md),
          _buildFormField(lang.t('description'), _descriptionCtrl, Icons.description_outlined, 'Commercial specifications (optional)', maxLines: 6, minLines: 2),
        ],

        const SizedBox(height: AppDimensions.xxl),
        SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton(
            onPressed: _saveAndProceedToStep2,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.terracotta,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppDimensions.radiusFull)),
              elevation: 4,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  lang.t('saveAndContinueStep2'),
                  style: AppTextStyles.buttonLarge.copyWith(color: Colors.white),
                ),
              ],
            ),
          ),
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
        color: AppColors.success.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
        border: Border.all(color: AppColors.success.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.check_circle, color: AppColors.success, size: 20),
          const SizedBox(width: AppDimensions.sm),
          Expanded(
            child: Text(
              lang.t('detailsExtracted'),
              style: AppTextStyles.bodySmall.copyWith(color: AppColors.success, fontWeight: FontWeight.bold),
            ),
          ),
          TextButton(
            onPressed: () => setState(() {
              _showExtractedForm = false;
              _errorMessage = null;
            }),
            child: Text(lang.t('speakAgain'), style: const TextStyle(color: AppColors.success, fontSize: 12)),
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
