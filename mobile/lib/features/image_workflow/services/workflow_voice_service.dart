import 'package:shared_preferences/shared_preferences.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import '../../../core/services/tts_service.dart';

enum VoiceStudioCommand {
  takePhoto,
  retake,
  next,
  delete,
  approve,
  openGallery,
  unknown,
}

class WorkflowVoiceService {
  static final WorkflowVoiceService _instance = WorkflowVoiceService._internal();
  factory WorkflowVoiceService() => _instance;
  WorkflowVoiceService._internal();

  static const _prefKey = 'hastkala_studio_voice_lang';
  final TtsService _tts = TtsService();
  final stt.SpeechToText _stt = stt.SpeechToText();

  String _lang = 'hi'; // Default Hindi for artisan voice-first guidance
  String _lastInstruction = '';
  bool _sttAvailable = false;

  String get lang => _lang;
  bool get isHindi => _lang == 'hi';
  bool get isSpeaking => _tts.isSpeaking;
  bool get isPaused => _tts.isPaused;
  bool get sttAvailable => _sttAvailable;

  Future<void> init() async {
    await _tts.initialize();
    final prefs = await SharedPreferences.getInstance();
    _lang = prefs.getString(_prefKey) ?? 'hi';
    await _tts.setVoiceLanguage(_lang);
    try {
      _sttAvailable = await _stt.initialize();
    } catch (_) {
      _sttAvailable = false;
    }
  }

  Future<void> setLanguage(String langCode) async {
    _lang = langCode == 'en' ? 'en' : 'hi';
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefKey, _lang);
    await _tts.setVoiceLanguage(_lang);
  }

  Future<void> speak(String hindiText, String englishText) async {
    final text = _lang == 'hi' ? hindiText : englishText;
    _lastInstruction = text;
    try {
      await _tts.speak(text, language: _lang);
    } catch (_) {}
  }

  Future<void> replay() async {
    if (_lastInstruction.isEmpty) {
      await speakWelcome();
      return;
    }
    try {
      await _tts.speak(_lastInstruction, language: _lang);
    } catch (_) {}
  }

  Future<void> pauseOrResume() async {
    if (_tts.isSpeaking) {
      await _tts.pause();
    } else if (_tts.isPaused) {
      await _tts.resume();
    } else {
      await replay();
    }
  }

  Future<void> stop() => _tts.stop();

  Future<void> speakWelcome() => speak(
        'नमस्ते! चलिए आपके प्रोडक्ट की अच्छी फोटो बनाते हैं। सबसे पहले अपने प्रोडक्ट की श्रेणी चुनिए और फिर कैमरा या गैलरी से फोटो जोड़िए।',
        'Namaste! Let us take great photos of your product. First choose your product category, then tap Camera or Gallery.',
      );

  Future<void> speakStudioReady() => speak(
        'अपना प्रोडक्ट यहाँ रखिए। अब फोटो खींचिए। हम इसका बैकग्राउंड साफ कर देंगे, फोटो को बेहतर बनाएंगे और ऑनलाइन बेचने के लिए तैयार करेंगे।',
        'Place your product here and take a photo. We will clean the background, improve lighting, and prepare it for selling online.',
      );

  String rolePromptText(String role) {
    if (_lang == 'hi') {
      switch (role) {
        case 'main_image':
          return 'अपने पूरे प्रोडक्ट की सामने से फोटो खींचिए। ध्यान रहे, प्रोडक्ट पूरा दिखाई देना चाहिए।';
        case 'alternate_angle':
          return 'अब प्रोडक्ट को थोड़ा घुमाइए और साइड या पीछे से फोटो लीजिए।';
        case 'product_details':
          return 'अब कैमरा थोड़ा पास लाइए और इसकी बारीक डिजाइन की फोटो लीजिए।';
        case 'lifestyle':
          return 'अब दिखाइए कि यह प्रोडक्ट घर में रखने पर कैसा दिखेगा।';
        case 'dimensions':
          return 'अब प्रोडक्ट के सामने से साफ फोटो लीजिए ताकि हम सही नाप लिख सकें।';
        case 'interior_view':
          return 'अब प्रोडक्ट को खोलकर अंदर के हिस्से की फोटो लीजिए।';
        case 'package_contents':
          return 'ग्राहक को बॉक्स में जो भी सामान मिलेगा, उसे साथ रखकर फोटो लीजिए।';
        default:
          return 'प्रोडक्ट की एक साफ और अच्छी रोशनी वाली फोटो लीजिए।';
      }
    } else {
      switch (role) {
        case 'main_image':
          return 'Take a clear front photo of your full product. Make sure the whole item fits inside the frame.';
        case 'alternate_angle':
          return 'Turn the product slightly and take a side or back photo.';
        case 'product_details':
          return 'Bring the camera closer and capture the fine design and texture.';
        case 'lifestyle':
          return 'Show how this product looks when placed in a real home or daily use.';
        case 'dimensions':
          return 'Take a straight front photo so we can add your exact product measurements.';
        case 'interior_view':
          return 'Open the product and take a clear photo of the inside.';
        case 'package_contents':
          return 'Place all items included in the box together and take a photo.';
        default:
          return 'Take a clear, well-lit photo of your product.';
      }
    }
  }

  Future<void> speakForRole(String role) async {
    final text = rolePromptText(role);
    _lastInstruction = text;
    try {
      await _tts.speak(text, language: _lang);
    } catch (_) {}
  }

  Future<void> speakQualityFeedback(bool passed, List<String> issues) async {
    if (passed) {
      await speak(
        'शाबाश! फोटो बहुत साफ आई है। अब आप इसे इस्तेमाल कर सकते हैं।',
        'Great! Your photo is clear and sharp. Tap Use Photo to continue.',
      );
      return;
    }
    final first = issues.isNotEmpty ? issues.first.toLowerCase() : '';
    if (first.contains('blur')) {
      await speak(
        'फोटो थोड़ी धुंधली है। कृपया कैमरा स्थिर रखकर दोबारा फोटो लीजिए।',
        'The photo is a bit blurry. Please hold the phone steady and take it again.',
      );
    } else if (first.contains('dark') || first.contains('light')) {
      await speak(
        'फोटो में रोशनी कम है। कृपया अच्छी रोशनी में दोबारा फोटो लीजिए।',
        'The photo is too dark. Please move to brighter light and try again.',
      );
    } else {
      await speak(
        'प्रोडक्ट साफ नहीं दिख रहा है। कृपया प्रोडक्ट को बीच में रखकर दोबारा फोटो लीजिए।',
        'The product is not clearly visible. Center it in the frame and retake.',
      );
    }
  }

  Future<void> speakDimensionPrompt() => speak(
        'आपके प्रोडक्ट की लंबाई, चौड़ाई और ऊंचाई कितनी है? सेंटीमीटर में लिखिए।',
        'What are your product length, width, and height? Enter the measurements in centimeters.',
      );

  Future<void> speakApproved() => speak(
        'बढ़िया! यह फोटो मंजूर हो गई है।',
        'Great! This photo is approved.',
      );

  Future<void> listenForCommand({
    required void Function(VoiceStudioCommand cmd) onCommand,
    void Function(String status)? onError,
  }) async {
    if (!_sttAvailable) {
      try {
        _sttAvailable = await _stt.initialize();
      } catch (_) {}
    }
    if (!_sttAvailable) {
      onError?.call(_lang == 'hi'
          ? 'माइक अभी उपलब्ध नहीं है, कृपया बटन दबाएं।'
          : 'Voice commands unavailable offline. Please use the buttons.');
      return;
    }

    await _tts.stop();
    await _stt.listen(
      localeId: _lang == 'hi' ? 'hi_IN' : 'en_IN',
      listenFor: const Duration(seconds: 5),
      onResult: (res) {
        if (!res.finalResult) return;
        final w = res.recognizedWords.toLowerCase().trim();
        onCommand(_parseCommand(w));
      },
    );
  }

  VoiceStudioCommand _parseCommand(String text) {
    if (text.contains('retake') || text.contains('dobara') || text.contains('दोबारा')) {
      return VoiceStudioCommand.retake;
    }
    if (text.contains('take photo') || text.contains('photo') || text.contains('फोटो') || text.contains('khicho')) {
      return VoiceStudioCommand.takePhoto;
    }
    if (text.contains('gallery') || text.contains('गैलरी')) {
      return VoiceStudioCommand.openGallery;
    }
    if (text.contains('delete') || text.contains('remove') || text.contains('हटा')) {
      return VoiceStudioCommand.delete;
    }
    if (text.contains('approve') || text.contains('ok') || text.contains('मंजूर') || text.contains('done')) {
      return VoiceStudioCommand.approve;
    }
    if (text.contains('next') || text.contains('aage') || text.contains('आगे')) {
      return VoiceStudioCommand.next;
    }
    return VoiceStudioCommand.unknown;
  }
}
