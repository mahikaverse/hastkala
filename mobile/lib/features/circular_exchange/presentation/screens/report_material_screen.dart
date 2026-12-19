import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import '../../../../app/router.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/localization/language_provider.dart';
import '../../../../core/services/tts_service.dart';
import '../../../../core/utils/app_notification.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../models/circular_material.dart';
import '../../services/circular_exchange_service.dart';
import '../../services/circular_image_processor.dart';
import '../../services/circular_location_service.dart';
import '../../services/circular_voice_parser.dart';

class ReportMaterialScreen extends StatefulWidget {
  const ReportMaterialScreen({
    super.key,
    this.service,
    this.locationService,
    this.initialLocation,
    this.enableVoiceOnStart = true,
  });

  final CircularExchangeService? service;
  final CircularLocationService? locationService;
  final String? initialLocation;
  final bool enableVoiceOnStart;

  @override
  State<ReportMaterialScreen> createState() => _ReportMaterialScreenState();
}

class _ReportMaterialScreenState extends State<ReportMaterialScreen> {
  final _quantityController = TextEditingController();
  final _locationController = TextEditingController();
  final _pincodeController = TextEditingController();
  final _descriptionController = TextEditingController();
  final ImagePicker _imagePicker = ImagePicker();
  final stt.SpeechToText _speech = stt.SpeechToText();
  final TtsService _tts = TtsService();

  late final CircularExchangeService _service;
  late final CircularLocationService _locationService;

  int _step = 0; // 0:Category, 1:Qty, 2:Condition, 3:Colour, 4:Location, 5:Photos/Notes, 6:Confirm
  String _selectedCategory = CircularMaterial.categories.first;
  String _selectedUnit = CircularMaterial.units.first;
  String _selectedCondition = CircularMaterial.conditions.first;
  String _selectedColourType = CircularMaterial.colourTypes.first;
  final List<String> _selectedColours = [];
  String? _selectedDominantColour;
  String? _selectedBackgroundColour;
  final List<String> _photoSuggestedColours = [];

  final List<File> _selectedImages = [];
  bool _isProcessingImage = false;
  bool _isSubmitting = false;

  // Location state
  CapturedLocation? _capturedLocation;
  bool _isFetchingLocation = false;

  // Voice state
  bool _isHindi = true;
  bool _speechReady = false;
  bool _isListening = false;
  bool _isTtsSpeaking = false;
  bool _isTranslatingDescription = false;
  String _lastTranslatedSource = '';
  int _recordingSeconds = 0;
  Timer? _recordingTimer;
  String _liveCaption = '';
  String? _voiceFeedback;

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? CircularExchangeService();
    _locationService = widget.locationService ?? CircularLocationService();

    if (widget.initialLocation != null &&
        widget.initialLocation!.trim().isNotEmpty) {
      _locationController.text = widget.initialLocation!.trim();
    }

    _tts.initialize();
    _tts.onStateChanged = () {
      if (mounted) {
        setState(() => _isTtsSpeaking = _tts.isSpeaking);
      }
    };

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      try {
        final lang = LanguageProvider.of(context);
        _isHindi = lang.langCode == 'hi';
      } catch (_) {}
      if (widget.enableVoiceOnStart) {
        _speakCurrentStepQuestion();
      }
    });
  }

  @override
  void dispose() {
    _recordingTimer?.cancel();
    _tts.stop();
    _speech.stop();
    _quantityController.dispose();
    _locationController.dispose();
    _pincodeController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  String get _timerText {
    final m = (_recordingSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (_recordingSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  String _questionForStep(int step) {
    if (_isHindi) {
      switch (step) {
        case 0:
          return 'Namaste! Aapke paas kaunsa leftover material hai? Aapka material type batayein.';
        case 1:
          return 'Kitna material available hai? Approximate quantity aur unit batayein, jaise 5 kilogram.';
        case 2:
          return 'Material ki condition kaisi hai? Clean, slightly dirty, mixed ya damaged?';
        case 3:
          return 'Aapke kapde ka colour kaisa hai? Ek hi colour hai ya multiple colours mixed hain?';
        case 4:
          return 'Ab aapki location fetch kar rahe hain. Zarurat ho toh aap locality edit kar sakte hain.';
        case 5:
          return 'Aap material ki photo aur chhota description jod sakte hain, ya aage badhein.';
        case 6:
          return 'Sabhi details check karein aur Submit Material dabayein.';
        default:
          return '';
      }
    }
    switch (step) {
      case 0:
        return 'Hello! Which leftover material do you have? Please tell us the material type.';
      case 1:
        return 'How much material is available? Say the approximate quantity and unit, like 5 kilograms.';
      case 2:
        return 'What is the material condition? Clean, slightly dirty, mixed, or damaged?';
      case 3:
        return 'What is the colour of your fabric? Single colour, or multiple colours mixed?';
      case 4:
        return 'Fetching your current location now. You can edit the locality if needed.';
      case 5:
        return 'You can add photos and an optional description, or proceed to review.';
      case 6:
        return 'Please review all details and tap Submit Material.';
      default:
        return '';
    }
  }

  Future<void> _speakCurrentStepQuestion() async {
    final text = _questionForStep(_step);
    if (text.isEmpty || !mounted) return;
    try {
      await _tts.speak(text, language: _isHindi ? 'hi' : 'en');
    } catch (_) {}
  }

  Future<void> _toggleListening() async {
    if (_isListening) {
      await _stopListening();
      return;
    }

    await _tts.stop();
    final micStatus = await Permission.microphone.request();
    if (!micStatus.isGranted) {
      if (mounted) {
        setState(() {
          _voiceFeedback =
              'Microphone permission denied. You can select or type manually.';
        });
      }
      return;
    }

    if (!_speechReady) {
      _speechReady = await _speech.initialize(
        onStatus: (status) {
          if ((status == 'done' || status == 'notListening') &&
              mounted &&
              _isListening) {
            _stopListening();
          }
        },
        onError: (_) {
          _recordingTimer?.cancel();
          if (mounted) {
            setState(() {
              _isListening = false;
              _voiceFeedback =
                  'Could not hear clearly. Tap mic to retry or enter manually.';
            });
          }
        },
      );
    }

    if (!_speechReady) {
      if (mounted) {
        setState(() {
          _voiceFeedback =
              'Speech recognition unavailable on this device. Please fill manually.';
        });
      }
      return;
    }

    _recordingTimer?.cancel();
    setState(() {
      _isListening = true;
      _recordingSeconds = 0;
      _liveCaption = '';
      _voiceFeedback = null;
    });

    _recordingTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _isListening) {
        setState(() => _recordingSeconds += 1);
      }
    });

    await _speech.listen(
      listenOptions: stt.SpeechListenOptions(
        localeId: _isHindi ? 'hi_IN' : 'en_IN',
        listenFor: const Duration(seconds: 10),
        pauseFor: const Duration(seconds: 3),
      ),
      onResult: (result) {
        if (!mounted) return;
        final words = result.recognizedWords.trim();
        setState(() => _liveCaption = words);
        if (result.finalResult && words.isNotEmpty) {
          _applyVoiceTranscript(words);
        }
      },
    );
  }

  Future<void> _stopListening() async {
    _recordingTimer?.cancel();
    try {
      await _speech.stop();
    } catch (_) {}
    if (!mounted) return;
    setState(() => _isListening = false);
    if (_liveCaption.isNotEmpty) {
      _applyVoiceTranscript(_liveCaption);
    }
  }

  void _applyVoiceTranscript(String transcript) {
    _recordingTimer?.cancel();
    setState(() => _isListening = false);

    switch (_step) {
      case 0:
        final cat = CircularVoiceParser.parseCategory(transcript);
        if (cat != null) {
          setState(() {
            _selectedCategory = cat;
            _voiceFeedback = 'Recognised: $cat';
          });
        } else {
          setState(() {
            _voiceFeedback =
                'Could not match "$transcript". Tap mic to retry or pick from dropdown.';
          });
        }
        break;
      case 1:
        final parsed = CircularVoiceParser.parseQuantityAndUnit(transcript);
        if (parsed.quantity != null) {
          _quantityController.text =
              CircularMaterial.formatNumber(parsed.quantity!);
        }
        if (parsed.unit != null) {
          _selectedUnit = parsed.unit!;
        }
        setState(() {
          if (parsed.quantity != null || parsed.unit != null) {
            _voiceFeedback =
                'Recognised: ${_quantityController.text} $_selectedUnit';
          } else {
            _voiceFeedback =
                'Could not recognise quantity from "$transcript". Retry or enter manually.';
          }
        });
        break;
      case 2:
        final cond = CircularVoiceParser.parseCondition(transcript);
        if (cond != null) {
          setState(() {
            _selectedCondition = cond;
            _voiceFeedback = 'Recognised: $cond';
          });
        } else {
          setState(() {
            _voiceFeedback =
                'Could not match "$transcript". Tap mic to retry or choose a chip.';
          });
        }
        break;
      case 3:
        final parsedType = CircularVoiceParser.parseColourType(transcript);
        final parsedColours = CircularVoiceParser.parseColours(transcript);
        setState(() {
          if (parsedType != null) {
            _selectedColourType = parsedType;
            if (parsedType == 'Pure White') {
              _selectedDominantColour = 'Pure White';
              _selectedColours
                ..clear()
                ..add('Pure White');
              _selectedBackgroundColour = null;
            } else if (parsedType == 'Natural / Unbleached' ||
                parsedType == 'Not Sure') {
              _selectedColours.clear();
              _selectedDominantColour = null;
              _selectedBackgroundColour = null;
            }
          }
          if (parsedColours.isNotEmpty) {
            if (_selectedColourType == 'Single Colour') {
              _selectedDominantColour = parsedColours.first;
              _selectedColours
                ..clear()
                ..add(parsedColours.first);
            } else if (_selectedColourType == 'Printed / Patterned') {
              _selectedBackgroundColour ??= parsedColours.first;
              for (final c in parsedColours) {
                if (!_selectedColours.contains(c)) _selectedColours.add(c);
              }
            } else {
              for (final c in parsedColours) {
                if (!_selectedColours.contains(c)) _selectedColours.add(c);
              }
            }
          }
          if (parsedType != null || parsedColours.isNotEmpty) {
            final parts = <String>[_selectedColourType];
            if (_selectedColours.isNotEmpty) {
              parts.add(_selectedColours.join(', '));
            }
            _voiceFeedback = 'Recognised: ${parts.join(' • ')}';
          } else {
            _voiceFeedback =
                'Could not match "$transcript". Tap mic to retry or select below.';
          }
        });
        if (parsedType != null &&
            parsedColours.isEmpty &&
            (parsedType == 'Single Colour' ||
                parsedType == 'Multiple Colours / Mixed' ||
                parsedType == 'Printed / Patterned')) {
          final followUp = _isHindi
              ? 'Kaun-kaun se colours hain?'
              : 'Which colours are in the fabric?';
          _tts.speak(followUp, language: _isHindi ? 'hi' : 'en');
        }
        break;
      case 4:
        _locationController.text = transcript;
        setState(() => _voiceFeedback = 'Location updated from voice.');
        break;
      case 5:
        _translateAndSetDescription(transcript);
        break;
    }
  }

  Future<void> _translateAndSetDescription(String transcript) async {
    final cleaned = transcript.trim();
    if (cleaned.isEmpty || _isTranslatingDescription || cleaned == _lastTranslatedSource) {
      return;
    }
    _descriptionController.text = cleaned;
    setState(() {
      _isTranslatingDescription = true;
      _voiceFeedback = 'Converting to English...';
    });
    final english = await _service.translateDescriptionToEnglish(cleaned);
    if (!mounted) return;
    _lastTranslatedSource = english;
    setState(() {
      _isTranslatingDescription = false;
      _descriptionController.text = english;
      _voiceFeedback = 'English Description: $english';
    });
  }

  Future<void> _captureGpsLocation() async {
    if (_isFetchingLocation) return;
    setState(() => _isFetchingLocation = true);
    final result = await _locationService.captureCurrentLocation();
    if (!mounted) return;
    setState(() {
      _capturedLocation = result;
      _isFetchingLocation = false;
      if (result.hasCoordinates) {
        final locText = result.locality.isNotEmpty
            ? result.locality
            : (result.subLocality.isNotEmpty
                ? result.subLocality
                : result.city);
        if (locText.isNotEmpty) {
          _locationController.text = result.displayAddress.isNotEmpty
              ? result.displayAddress
              : locText;
        }
        if (result.pincode != null && result.pincode!.isNotEmpty) {
          _pincodeController.text = result.pincode!;
        }
      }
    });
  }

  Future<void> _addPhoto(ImageSource source) async {
    try {
      if (source == ImageSource.gallery) {
        final pickedList = await _imagePicker.pickMultiImage(
          maxWidth: 1600,
          imageQuality: 90,
        );
        if (pickedList.isEmpty || !mounted) return;
        setState(() => _isProcessingImage = true);
        for (final xfile in pickedList.take(5 - _selectedImages.length)) {
          final enhanced =
              await CircularImageProcessor.enhanceAndCompress(File(xfile.path));
          final suggested =
              await CircularImageProcessor.suggestColours(enhanced);
          if (mounted) {
            setState(() {
              _selectedImages.add(enhanced);
              for (final c in suggested) {
                if (!_photoSuggestedColours.contains(c)) {
                  _photoSuggestedColours.add(c);
                }
              }
            });
          }
        }
      } else {
        final picked = await _imagePicker.pickImage(
          source: ImageSource.camera,
          maxWidth: 1600,
          imageQuality: 90,
        );
        if (picked == null || !mounted) return;
        setState(() => _isProcessingImage = true);
        final enhanced =
            await CircularImageProcessor.enhanceAndCompress(File(picked.path));
        final suggested =
            await CircularImageProcessor.suggestColours(enhanced);
        if (mounted) {
          setState(() {
            _selectedImages.add(enhanced);
            for (final c in suggested) {
              if (!_photoSuggestedColours.contains(c)) {
                _photoSuggestedColours.add(c);
              }
            }
          });
        }
      }
    } catch (_) {
      if (mounted) {
        AppNotification.showError(context, 'Could not process image.');
      }
    } finally {
      if (mounted) setState(() => _isProcessingImage = false);
    }
  }

  Future<void> _nextStep() async {
    if (_isListening) {
      await _stopListening();
      if (!mounted) return;
    }
    if (_step == 1) {
      final qty = double.tryParse(_quantityController.text.trim());
      if (qty == null || qty <= 0) {
        AppNotification.showError(context, 'Please enter a positive quantity.');
        return;
      }
    }
    if (_step == 4 && _locationController.text.trim().isEmpty) {
      AppNotification.showError(
        context,
        'Please detect GPS or enter your locality.',
      );
      return;
    }
    if (_step == 5) {
      final rawDesc = _descriptionController.text.trim();
      if (rawDesc.isNotEmpty && rawDesc != _lastTranslatedSource) {
        await _translateAndSetDescription(rawDesc);
      }
    }

    if (!mounted) return;
    if (_step < 6) {
      setState(() {
        _step += 1;
        _voiceFeedback = null;
        _liveCaption = '';
      });
      if (_step == 4 && _capturedLocation == null) {
        _captureGpsLocation();
      }
      if (widget.enableVoiceOnStart) {
        _speakCurrentStepQuestion();
      }
    }
  }

  void _previousStep() {
    if (_isListening) {
      _stopListening();
    }
    if (_step > 0) {
      setState(() {
        _step -= 1;
        _voiceFeedback = null;
        _liveCaption = '';
      });
    } else {
      Navigator.of(context).pop();
    }
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;

    final quantity = double.tryParse(_quantityController.text.trim());
    if (quantity == null || quantity <= 0) {
      AppNotification.showError(context, 'Please enter a valid positive quantity.');
      return;
    }
    if (_locationController.text.trim().isEmpty) {
      AppNotification.showError(context, 'Please enter your location.');
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final cap = _capturedLocation;
      final pin = _pincodeController.text.trim();
      await _service.reportMaterial(
        materialCategory: _selectedCategory,
        quantity: quantity,
        unit: _selectedUnit,
        condition: _selectedCondition,
        location: _locationController.text.trim(),
        description: _descriptionController.text.trim(),
        imageFiles: _selectedImages,
        latitude: cap?.latitude,
        longitude: cap?.longitude,
        pincode: pin.isNotEmpty ? pin : cap?.pincode,
        locality: cap?.locality.isNotEmpty == true
            ? cap!.locality
            : _locationController.text.trim(),
        subLocality: cap?.subLocality,
        city: cap?.city,
        state: cap?.state,
        colourType: _selectedColourType,
        colours: _selectedColourType == 'Pure White'
            ? const ['Pure White']
            : List<String>.from(_selectedColours),
        dominantColour: _selectedColourType == 'Pure White'
            ? 'Pure White'
            : _selectedDominantColour,
        backgroundColour: _selectedColourType == 'Printed / Patterned'
            ? _selectedBackgroundColour
            : null,
      );

      if (!mounted) return;
      AppNotification.showSuccess(
        context,
        'Leftover material reported successfully.',
      );
      Navigator.pushReplacementNamed(
        context,
        AppRoutes.circularExchangeInventory,
      );
    } on CircularExchangeException catch (e) {
      if (mounted) AppNotification.showError(context, e.message);
    } catch (_) {
      if (mounted) {
        AppNotification.showError(
          context,
          'Could not submit material report. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          _buildCatalogueStyleHeader(),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppDimensions.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_step < 6) ...[
                    _buildGuidingQuestionCard(),
                    const SizedBox(height: AppDimensions.lg),
                  ],
                  _buildCurrentStepContent(),
                  if (_step < 4 || _step == 5) ...[
                    const SizedBox(height: AppDimensions.xl),
                    Center(
                      child: _isListening
                          ? _buildLiveListeningCard()
                          : _buildCircularMicButton(),
                    ),
                  ],
                ],
              ),
            ),
          ),
          _buildBottomBar(),
        ],
      ),
    );
  }

  /// HastKala brown header bar matching CatalogueStepHeader from VoiceStep1DetailsScreen.
  Widget _buildCatalogueStyleHeader() {
    const stepNames = [
      'Category',
      'Quantity',
      'Condition',
      'Colour',
      'Location',
      'Photos',
      'Confirm',
    ];

    return Container(
      color: AppColors.brown,
      child: SafeArea(
        bottom: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(
                      Icons.arrow_back_ios_new_rounded,
                      color: AppColors.cream,
                      size: 20,
                    ),
                    onPressed: _previousStep,
                  ),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Report Leftover Material',
                          style: AppTextStyles.titleMedium.copyWith(
                            color: AppColors.cream,
                            fontWeight: FontWeight.bold,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Container(
                          margin: const EdgeInsets.only(top: 3),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.terracotta.withValues(alpha: 0.28),
                            borderRadius:
                                BorderRadius.circular(AppDimensions.radiusFull),
                          ),
                          child: Text(
                            'Step ${_step + 1} of 7 • ${stepNames[_step]}',
                            style: AppTextStyles.caption.copyWith(
                              color: AppColors.cream,
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  InkWell(
                    onTap: () {
                      setState(() => _isHindi = !_isHindi);
                      _speakCurrentStepQuestion();
                    },
                    borderRadius:
                        BorderRadius.circular(AppDimensions.radiusFull),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.cream.withValues(alpha: 0.15),
                        borderRadius:
                            BorderRadius.circular(AppDimensions.radiusFull),
                        border: Border.all(
                          color: AppColors.cream.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.record_voice_over_rounded,
                            color: AppColors.cream,
                            size: 14,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _isHindi ? 'हिन्दी' : 'English',
                            style: AppTextStyles.labelSmall.copyWith(
                              color: AppColors.cream,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Step progress bar
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Row(
                children: List.generate(
                  6,
                  (i) => Expanded(
                    child: Container(
                      height: 4,
                      margin: EdgeInsets.only(right: i < 5 ? 6 : 0),
                      decoration: BoxDecoration(
                        color: i <= _step
                            ? AppColors.mustardGold
                            : AppColors.cream.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGuidingQuestionCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppDimensions.md),
      decoration: BoxDecoration(
        color: AppColors.warmBeige.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
        border: Border.all(
          color: AppColors.terracotta.withValues(alpha: 0.2),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(
              Icons.auto_awesome,
              size: 18,
              color: AppColors.terracotta,
            ),
          ),
          const SizedBox(width: AppDimensions.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _questionForStep(_step),
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: AppColors.charcoal,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (_voiceFeedback != null) ...[
                  const SizedBox(height: AppDimensions.xs),
                  Text(
                    _voiceFeedback!,
                    style: AppTextStyles.bodySmall.copyWith(
                      color: AppColors.oliveGreen,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            tooltip: _isTtsSpeaking ? 'Stop' : 'Repeat Question',
            onPressed: _isTtsSpeaking ? _tts.stop : _speakCurrentStepQuestion,
            icon: Icon(
              _isTtsSpeaking ? Icons.stop_rounded : Icons.volume_up_rounded,
              color: AppColors.terracotta,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCircularMicButton() {
    return Column(
      children: [
        GestureDetector(
          onTap: _isSubmitting ? null : _toggleListening,
          child: Container(
            width: 96,
            height: 96,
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
                width: 70,
                height: 70,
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
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.mic_rounded,
                  color: Colors.white,
                  size: 34,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppDimensions.sm),
        Text(
          _isHindi ? 'Bolne ke liye mic dabayein' : 'Tap mic to speak',
          style: AppTextStyles.labelLarge.copyWith(color: AppColors.charcoal),
        ),
      ],
    );
  }

  Widget _buildLiveListeningCard() {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: const BoxDecoration(
                color: AppColors.error,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: AppDimensions.sm),
            Text(
              'LISTENING  $_timerText',
              style: AppTextStyles.titleSmall.copyWith(
                color: AppColors.error,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppDimensions.sm),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppDimensions.md),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
            border: Border.all(color: AppColors.terracotta, width: 1.5),
          ),
          child: Text(
            _liveCaption.isNotEmpty
                ? _liveCaption
                : 'Listening... speak in Hindi or English',
            style: AppTextStyles.bodyMedium.copyWith(
              color: _liveCaption.isNotEmpty
                  ? AppColors.charcoal
                  : AppColors.textSecondary,
            ),
          ),
        ),
        const SizedBox(height: AppDimensions.sm),
        AppButton(
          label: 'Stop Listening',
          width: 180,
          height: AppDimensions.buttonHeightSM,
          onPressed: _stopListening,
        ),
      ],
    );
  }

  Widget _buildCurrentStepContent() {
    switch (_step) {
      case 0:
        return _stepCard(
          title: 'Material Category',
          child: DropdownButtonFormField<String>(
            initialValue: _selectedCategory,
            decoration: const InputDecoration(fillColor: AppColors.background),
            items: CircularMaterial.categories
                .map((cat) => DropdownMenuItem(value: cat, child: Text(cat)))
                .toList(),
            onChanged: (val) {
              if (val != null) setState(() => _selectedCategory = val);
            },
          ),
        );
      case 1:
        return _stepCard(
          title: 'Approximate Quantity',
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 3,
                child: AppTextField(
                  controller: _quantityController,
                  label: 'Quantity',
                  hint: 'e.g. 5',
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                ),
              ),
              const SizedBox(width: AppDimensions.md),
              Expanded(
                flex: 2,
                child: DropdownButtonFormField<String>(
                  initialValue: _selectedUnit,
                  decoration:
                      const InputDecoration(fillColor: AppColors.background),
                  items: CircularMaterial.units
                      .map((u) => DropdownMenuItem(value: u, child: Text(u)))
                      .toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _selectedUnit = val);
                  },
                ),
              ),
            ],
          ),
        );
      case 2:
        return _stepCard(
          title: 'Material Condition',
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(child: _conditionGridTile('Clean')),
                  const SizedBox(width: AppDimensions.sm),
                  Expanded(child: _conditionGridTile('Slightly Dirty')),
                ],
              ),
              const SizedBox(height: AppDimensions.sm),
              Row(
                children: [
                  Expanded(child: _conditionGridTile('Mixed')),
                  const SizedBox(width: AppDimensions.sm),
                  Expanded(child: _conditionGridTile('Damaged')),
                ],
              ),
            ],
          ),
        );
      case 3:
        return _buildColourStepCard();
      case 4:
        return _buildLocationStepCard();
      case 5:
        return _buildPhotosAndDescStepCard();
      case 6:
        return _buildConfirmationCard();
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _conditionGridTile(String cond) {
    final isSelected = _selectedCondition == cond;
    return InkWell(
      onTap: () => setState(() => _selectedCondition = cond),
      borderRadius: BorderRadius.circular(AppDimensions.radiusSM),
      child: Container(
        padding: const EdgeInsets.symmetric(
          vertical: AppDimensions.md,
          horizontal: AppDimensions.sm,
        ),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isSelected ? AppColors.terracotta : AppColors.background,
          borderRadius: BorderRadius.circular(AppDimensions.radiusSM),
          border: Border.all(
            color: isSelected ? AppColors.terracotta : AppColors.border,
          ),
        ),
        child: Text(
          cond,
          style: AppTextStyles.labelMedium.copyWith(
            color: isSelected ? AppColors.textOnPrimary : AppColors.charcoal,
            fontWeight: FontWeight.w600,
          ),
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }

  Color _colourSwatch(String name) {
    switch (name) {
      case 'White':
      case 'Pure White':
        return Colors.white;
      case 'Black':
        return const Color(0xFF222222);
      case 'Red':
        return const Color(0xFFD32F2F);
      case 'Blue':
        return const Color(0xFF1976D2);
      case 'Green':
        return const Color(0xFF388E3C);
      case 'Yellow':
        return const Color(0xFFFBC02D);
      case 'Pink':
        return const Color(0xFFE91E63);
      case 'Orange':
        return const Color(0xFFF57C00);
      case 'Purple':
        return const Color(0xFF7B1FA2);
      case 'Brown':
        return const Color(0xFF6D4C41);
      case 'Grey':
        return const Color(0xFF757575);
      case 'Beige':
        return const Color(0xFFD7CCC8);
      default:
        return AppColors.warmBeige;
    }
  }

  Widget _buildColourStepCard() {
    final needsSingleColour = _selectedColourType == 'Single Colour';
    final needsMultiColours = _selectedColourType == 'Multiple Colours / Mixed';
    final needsPrinted = _selectedColourType == 'Printed / Patterned';

    return _stepCard(
      title: 'Fabric Colour & Pattern',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '1. Colour Type',
            style: AppTextStyles.labelLarge.copyWith(
              color: AppColors.brown,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppDimensions.sm),
          Wrap(
            spacing: AppDimensions.sm,
            runSpacing: AppDimensions.sm,
            children: CircularMaterial.colourTypes.map((type) {
              final selected = _selectedColourType == type;
              return ChoiceChip(
                label: Text(type),
                selected: selected,
                onSelected: (_) {
                  setState(() {
                    _selectedColourType = type;
                    if (type == 'Pure White') {
                      _selectedDominantColour = 'Pure White';
                      _selectedColours
                        ..clear()
                        ..add('Pure White');
                      _selectedBackgroundColour = null;
                    } else if (type == 'Natural / Unbleached' ||
                        type == 'Not Sure') {
                      _selectedColours.clear();
                      _selectedDominantColour = null;
                      _selectedBackgroundColour = null;
                    } else if (type == 'Single Colour') {
                      _selectedBackgroundColour = null;
                      if (_selectedColours.length > 1) {
                        final first = _selectedColours.first;
                        _selectedColours
                          ..clear()
                          ..add(first);
                        _selectedDominantColour = first;
                      }
                    }
                  });
                },
                selectedColor: AppColors.terracotta,
                backgroundColor: AppColors.background,
                side: BorderSide(
                  color: selected ? AppColors.terracotta : AppColors.border,
                ),
                labelStyle: AppTextStyles.labelSmall.copyWith(
                  color: selected ? AppColors.textOnPrimary : AppColors.charcoal,
                  fontWeight: FontWeight.w600,
                ),
              );
            }).toList(),
          ),
          if (_selectedColourType == 'Pure White') ...[
            const SizedBox(height: AppDimensions.md),
            Container(
              padding: const EdgeInsets.all(AppDimensions.sm),
              decoration: BoxDecoration(
                color: AppColors.oliveGreen.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(AppDimensions.radiusSM),
                border: Border.all(
                  color: AppColors.oliveGreen.withValues(alpha: 0.25),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.check_circle_outline,
                    size: 18,
                    color: AppColors.oliveGreen,
                  ),
                  const SizedBox(width: AppDimensions.sm),
                  Expanded(
                    child: Text(
                      'Saved as distinct Pure White classification.',
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.oliveGreen,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (needsPrinted) ...[
            const SizedBox(height: AppDimensions.lg),
            Text(
              '2. Background Colour (Dominant)',
              style: AppTextStyles.labelLarge.copyWith(
                color: AppColors.brown,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppDimensions.sm),
            _buildColourChipGrid(
              multiSelect: false,
              selectedSingle: _selectedBackgroundColour,
              onSelectSingle: (c) {
                setState(() {
                  _selectedBackgroundColour = c;
                  if (!_selectedColours.contains(c)) {
                    _selectedColours.insert(0, c);
                  }
                });
              },
            ),
          ],
          if (needsSingleColour || needsMultiColours || needsPrinted) ...[
            const SizedBox(height: AppDimensions.lg),
            Text(
              needsSingleColour
                  ? '2. Select Dominant Colour'
                  : (needsPrinted
                      ? '3. Additional Visible Colours'
                      : '2. Select All Visible Colours'),
              style: AppTextStyles.labelLarge.copyWith(
                color: AppColors.brown,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppDimensions.sm),
            _buildColourChipGrid(
              multiSelect: !needsSingleColour,
              selectedSingle: _selectedDominantColour,
              onSelectSingle: (c) {
                setState(() {
                  _selectedDominantColour = c;
                  _selectedColours
                    ..clear()
                    ..add(c);
                });
              },
              onToggleMulti: (c) {
                setState(() {
                  if (_selectedColours.contains(c)) {
                    _selectedColours.remove(c);
                  } else {
                    _selectedColours.add(c);
                  }
                });
              },
            ),
          ],
          if (_photoSuggestedColours.isNotEmpty) ...[
            const SizedBox(height: AppDimensions.md),
            Text(
              'Photo suggestion (tap to apply):',
              style: AppTextStyles.caption.copyWith(
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppDimensions.xs),
            Wrap(
              spacing: AppDimensions.xs,
              children: _photoSuggestedColours.map((c) {
                return ActionChip(
                  avatar: CircleAvatar(
                    backgroundColor: _colourSwatch(c),
                    radius: 7,
                  ),
                  label: Text(c),
                  onPressed: () {
                    setState(() {
                      if (_selectedColourType == 'Single Colour') {
                        _selectedDominantColour = c;
                        _selectedColours
                          ..clear()
                          ..add(c);
                      } else if (!_selectedColours.contains(c)) {
                        _selectedColours.add(c);
                      }
                    });
                  },
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildColourChipGrid({
    required bool multiSelect,
    String? selectedSingle,
    ValueChanged<String>? onSelectSingle,
    ValueChanged<String>? onToggleMulti,
  }) {
    return Wrap(
      spacing: AppDimensions.sm,
      runSpacing: AppDimensions.sm,
      children: CircularMaterial.colourOptions.map((c) {
        final selected = multiSelect
            ? _selectedColours.contains(c)
            : selectedSingle == c;
        return FilterChip(
          avatar: Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(
              color: _colourSwatch(c),
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.border),
            ),
          ),
          label: Text(c),
          selected: selected,
          onSelected: (_) {
            if (multiSelect) {
              onToggleMulti?.call(c);
            } else {
              onSelectSingle?.call(c);
            }
          },
          selectedColor: AppColors.terracotta.withValues(alpha: 0.16),
          backgroundColor: AppColors.background,
          side: BorderSide(
            color: selected ? AppColors.terracotta : AppColors.border,
          ),
          labelStyle: AppTextStyles.labelSmall.copyWith(
            color: selected ? AppColors.terracotta : AppColors.charcoal,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        );
      }).toList(),
    );
  }

  Widget _buildLocationStepCard() {
    final cap = _capturedLocation;
    return _stepCard(
      title: 'Location (Real-Time GPS)',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(
              horizontal: AppDimensions.md,
              vertical: AppDimensions.sm,
            ),
            decoration: BoxDecoration(
              color: cap?.hasError == true
                  ? AppColors.error.withValues(alpha: 0.08)
                  : (cap?.hasCoordinates == true
                      ? AppColors.oliveGreen.withValues(alpha: 0.1)
                      : AppColors.background),
              borderRadius: BorderRadius.circular(AppDimensions.radiusSM),
              border: Border.all(
                color: cap?.hasError == true
                    ? AppColors.error.withValues(alpha: 0.3)
                    : (cap?.hasCoordinates == true
                        ? AppColors.oliveGreen.withValues(alpha: 0.35)
                        : AppColors.borderLight),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  _isFetchingLocation
                      ? Icons.gps_fixed_rounded
                      : (cap?.hasError == true
                          ? Icons.location_off_outlined
                          : Icons.my_location_rounded),
                  size: 20,
                  color: cap?.hasError == true
                      ? AppColors.error
                      : AppColors.oliveGreen,
                ),
                const SizedBox(width: AppDimensions.sm),
                Expanded(
                  child: _isFetchingLocation
                      ? Text(
                          'Detecting current GPS location...',
                          style: AppTextStyles.bodySmall
                              .copyWith(color: AppColors.charcoal),
                        )
                      : Text(
                          cap?.hasCoordinates == true
                              ? 'GPS: ${cap!.formattedLocalityAndPin}'
                              : (cap?.hasError == true
                                  ? cap!.error!
                                  : 'Tap Detect to fetch your current GPS location'),
                          style: AppTextStyles.bodySmall.copyWith(
                            color: cap?.hasError == true
                                ? AppColors.error
                                : (cap?.hasCoordinates == true
                                    ? AppColors.oliveGreen
                                    : AppColors.textSecondary),
                            fontWeight: cap?.hasCoordinates == true
                                ? FontWeight.w600
                                : FontWeight.w400,
                          ),
                        ),
                ),
                TextButton(
                  onPressed:
                      _isFetchingLocation ? null : _captureGpsLocation,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                  child: Text(
                    _isFetchingLocation
                        ? '...'
                        : (cap?.hasCoordinates == true ? 'Refresh' : 'Detect'),
                    style: const TextStyle(
                      color: AppColors.terracotta,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_photoSuggestedColours.isNotEmpty) ...[
            const SizedBox(height: AppDimensions.sm),
            Text(
              'Detected colours from photo: ${_photoSuggestedColours.join(', ')} (review on Colour step if needed)',
              style: AppTextStyles.caption.copyWith(
                color: AppColors.oliveGreen,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: AppDimensions.md),
          AppTextField(
            controller: _locationController,
            label: 'Locality / Area (Editable)',
            hint: 'Enter locality, city, state',
            prefixIcon: Icons.location_on_outlined,
          ),
          if (_photoSuggestedColours.isNotEmpty) ...[
            const SizedBox(height: AppDimensions.sm),
            Text(
              'Detected colours from photo: ${_photoSuggestedColours.join(', ')} (review on Colour step if needed)',
              style: AppTextStyles.caption.copyWith(
                color: AppColors.oliveGreen,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: AppDimensions.md),
          AppTextField(
            controller: _pincodeController,
            label: 'PIN Code (Optional)',
            hint: 'e.g. 400069',
            prefixIcon: Icons.pin_drop_outlined,
            keyboardType: TextInputType.number,
          ),
        ],
      ),
    );
  }

  Widget _buildPhotosAndDescStepCard() {
    return _stepCard(
      title: 'Photos & Notes (Optional)',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: 'Camera',
                  variant: AppButtonVariant.outlined,
                  icon: Icons.camera_alt_outlined,
                  isEnabled: !_isProcessingImage && _selectedImages.length < 5,
                  onPressed: () => _addPhoto(ImageSource.camera),
                ),
              ),
              const SizedBox(width: AppDimensions.sm),
              Expanded(
                child: AppButton(
                  label: 'Gallery',
                  variant: AppButtonVariant.outlined,
                  icon: Icons.photo_library_outlined,
                  isEnabled: !_isProcessingImage && _selectedImages.length < 5,
                  onPressed: () => _addPhoto(ImageSource.gallery),
                ),
              ),
            ],
          ),
          if (_selectedImages.isNotEmpty) ...[
            const SizedBox(height: AppDimensions.md),
            SizedBox(
              height: 88,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _selectedImages.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(width: AppDimensions.sm),
                itemBuilder: (_, idx) => Stack(
                  children: [
                    ClipRRect(
                      borderRadius:
                          BorderRadius.circular(AppDimensions.radiusSM),
                      child: Image.file(
                        _selectedImages[idx],
                        width: 88,
                        height: 88,
                        fit: BoxFit.cover,
                      ),
                    ),
                    Positioned(
                      top: 4,
                      right: 4,
                      child: GestureDetector(
                        onTap: () =>
                            setState(() => _selectedImages.removeAt(idx)),
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: AppColors.charcoal.withValues(alpha: 0.75),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.close,
                            size: 14,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (_photoSuggestedColours.isNotEmpty) ...[
            const SizedBox(height: AppDimensions.sm),
            Text(
              'Detected colours from photo: ${_photoSuggestedColours.join(', ')} (review on Colour step if needed)',
              style: AppTextStyles.caption.copyWith(
                color: AppColors.oliveGreen,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: AppDimensions.md),
          AppTextField(
            controller: _descriptionController,
            label: 'Description (Optional)',
            hint: 'Colour, fabric weave, or extra notes...',
            maxLines: 3,
            minLines: 2,
            maxLength: 500,
          ),
        ],
      ),
    );
  }

  Widget _buildConfirmationCard() {
    final pin = _pincodeController.text.trim();
    final pinLabel = pin.isNotEmpty ? 'PIN $pin' : 'PIN code unavailable';
    return _stepCard(
      title: 'Review & Confirm Details',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _confirmRow('Material Category', _selectedCategory),
          _confirmRow(
            'Approximate Quantity',
            '${_quantityController.text.trim()} $_selectedUnit',
          ),
          _confirmRow('Condition', _selectedCondition),
          _confirmRow('Colour Type', _selectedColourType),
          if (_selectedColourType == 'Printed / Patterned' &&
              _selectedBackgroundColour != null)
            _confirmRow('Background Colour', _selectedBackgroundColour!),
          if (_selectedColours.isNotEmpty &&
              _selectedColourType != 'Pure White')
            _confirmRow('Colours', _selectedColours.join(', ')),
          _confirmRow(
            'Location',
            '${_locationController.text.trim()} ($pinLabel)',
          ),
          _confirmRow('Photos', '${_selectedImages.length} attached'),
          if (_descriptionController.text.trim().isNotEmpty)
            _confirmRow('Description', _descriptionController.text.trim()),
        ],
      ),
    );
  }

  Widget _confirmRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(
              label,
              style: AppTextStyles.bodySmall
                  .copyWith(color: AppColors.textSecondary),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.charcoal,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _stepCard({required String title, required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppDimensions.lg),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: AppTextStyles.titleMedium.copyWith(
              fontWeight: FontWeight.w700,
              color: AppColors.charcoal,
            ),
          ),
          const SizedBox(height: AppDimensions.md),
          child,
        ],
      ),
    );
  }

  Widget _buildBottomBar() {
    return Container(
      padding: const EdgeInsets.all(AppDimensions.lg),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.borderLight)),
      ),
      child: _step == 6
          ? Row(
              children: [
                Expanded(
                  child: AppButton(
                    label: 'Edit Details',
                    variant: AppButtonVariant.outlined,
                    isEnabled: !_isSubmitting,
                    onPressed: () => setState(() => _step = 0),
                  ),
                ),
                const SizedBox(width: AppDimensions.md),
                Expanded(
                  child: AppButton(
                    label: 'Submit Material',
                    isLoading: _isSubmitting,
                    onPressed: _submit,
                  ),
                ),
              ],
            )
          : Row(
              children: [
                if (_step > 0) ...[
                  Expanded(
                    child: AppButton(
                      label: 'Back',
                      variant: AppButtonVariant.outlined,
                      onPressed: _previousStep,
                    ),
                  ),
                  const SizedBox(width: AppDimensions.md),
                ],
                Expanded(
                  flex: 2,
                  child: AppButton(
                    label: _step == 5 ? 'Review Details' : 'Next',
                    onPressed: _nextStep,
                  ),
                ),
              ],
            ),
    );
  }
}
