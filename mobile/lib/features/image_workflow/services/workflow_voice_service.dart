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

  final TtsService _tts = TtsService();
  final stt.SpeechToText _stt = stt.SpeechToText();

  String _lastInstruction = '';
  Map<String, String>? _lastLocalizedMap;
  String? _lastFallbackEn;
  String? _lastRole;
  bool _sttAvailable = false;

  /// Always synced with HastKala's global AI Voice Language (set via DualLanguageSelectorSheet).
  String get lang => _tts.currentLanguage;
  bool get isHindi => lang == 'hi';
  bool get isNonEnglish => lang != 'en';
  bool get isSpeaking => _tts.isSpeaking;
  bool get isPaused => _tts.isPaused;
  bool get sttAvailable => _sttAvailable;

  Future<void> init() async {
    await _tts.initialize();
    try {
      _sttAvailable = await _stt.initialize();
    } catch (_) {
      _sttAvailable = false;
    }
  }

  Future<void> setLanguage(String langCode) async {
    await _tts.setVoiceLanguage(langCode);
  }

  String _pick(Map<String, String> localized, String fallbackEn) {
    return localized[lang] ?? localized['hi'] ?? fallbackEn;
  }

  Future<void> speakMap(Map<String, String> localized, String fallbackEn) async {
    _lastLocalizedMap = localized;
    _lastFallbackEn = fallbackEn;
    _lastRole = null;
    final text = _pick(localized, fallbackEn);
    _lastInstruction = text;
    try {
      await _tts.speak(text, language: lang);
    } catch (_) {}
  }

  Future<void> speak(String hindiText, String englishText) async {
    _lastLocalizedMap = null;
    _lastFallbackEn = null;
    _lastRole = null;
    final text = lang == 'en' ? englishText : hindiText;
    _lastInstruction = text;
    try {
      await _tts.speak(text, language: lang);
    } catch (_) {}
  }

  Future<void> replay() async {
    if (_lastRole != null) {
      await speakForRole(_lastRole!);
      return;
    }
    if (_lastLocalizedMap != null) {
      await speakMap(_lastLocalizedMap!, _lastFallbackEn ?? '');
      return;
    }
    if (_lastInstruction.isEmpty) {
      await speakWelcome();
      return;
    }
    try {
      await _tts.speak(_lastInstruction, language: lang);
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

  Future<void> speakWelcome() => speakMap({
        'hi': 'नमस्ते! चलिए आपके प्रोडक्ट की अच्छी फोटो बनाते हैं। सबसे पहले अपने प्रोडक्ट की श्रेणी चुनिए और फिर कैमरा या गैलरी से फोटो जोड़िए।',
        'mr': 'नमस्कार! चला तुमच्या उत्पादनाचे छान फोटो काढूया. आधी उत्पादनाचा प्रकार निवडा आणि मग कॅमेरा किंवा गॅलरीतून फोटो जोडा.',
        'gu': 'નમસ્તે! ચાલો તમારા ઉત્પાદનના સારા ફોટા પાડીએ. પહેલા કેટેગરી પસંદ કરો અને પછી કેમેરા અથવા ગેલેરીમાંથી ફોટો ઉમેરો.',
        'pa': 'ਸਤ ਸ੍ਰੀ ਅਕਾਲ! ਆਓ ਤੁਹਾਡੇ ਉਤਪਾਦ ਦੀਆਂ ਵਧੀਆ ਫੋਟੋਆਂ ਖਿੱਚੀਏ। ਪਹਿਲਾਂ ਸ਼੍ਰੇਣੀ ਚੁਣੋ ਅਤੇ ਫਿਰ ਕੈਮਰਾ ਜਾਂ ਗੈਲਰੀ ਤੋਂ ਫੋਟੋ ਸ਼ਾਮਲ ਕਰੋ।',
        'ta': 'வணக்கம்! உங்கள் தயாரிப்பின் அழகான புகைப்படங்களை எடுப்போம். முதலில் வகையைத் தேர்ந்தெடுத்து கேமரா அல்லது கேலரியிலிருந்து புகைப்படம் சேர்க்கவும்.',
        'te': 'నమస్కారం! మీ ఉత్పత్తికి మంచి ఫోటోలు తీద్దాం. ముందుగా వర్గాన్ని ఎంచుకుని, కెమెరా లేదా గ్యాలరీ నుండి ఫోటో జోడించండి.',
        'en': 'Namaste! Let us take great photos of your product. Choose your product category, then tap Camera or Gallery.',
      }, 'Namaste! Let us take great photos of your product.');

  Future<void> speakStudioReady() => speakMap({
        'hi': 'अपना प्रोडक्ट यहाँ रखिए। अब फोटो खींचिए। हम इसका बैकग्राउंड साफ कर देंगे और फोटो को बेहतर बनाएंगे।',
        'mr': 'तुमचे उत्पादन येथे ठेवा आणि फोटो काढा. आम्ही बॅकग्राउंड स्वच्छ करू आणि फोटो अधिक चांगला बनवू.',
        'gu': 'તમારું ઉત્પાદન અહીં મૂકો અને ફોટો પાડો. અમે બેકગ્રાઉન્ડ સાફ કરીશું અને ફોટો સારો બનાવીશું.',
        'en': 'Place your product here and take a photo. We will clean the background and enhance your photo.',
      }, 'Place your product here and take a photo.');

  String rolePromptText(String role) {
    if (lang == 'en') {
      switch (role) {
        case 'main_image':
          return 'Take a clear front photo of your full product. Keep the entire item inside the frame.';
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
    if (lang == 'mr') {
      switch (role) {
        case 'main_image':
          return 'संपूर्ण उत्पादनाचा समोरून स्पष्ट फोटो काढा. उत्पादन पूर्ण दिसले पाहिजे.';
        case 'alternate_angle':
          return 'आता उत्पादन थोडे फिरवा आणि बाजूचा किंवा मागचा फोटो काढा.';
        case 'product_details':
          return 'कॅमेरा थोडा जवळ आणा आणि बारीक नक्षीचा फोटो काढा.';
        case 'lifestyle':
          return 'हे उत्पादन घरात किंवा वापरात कसे दिसेल याचा फोटो काढा.';
        case 'dimensions':
          return 'आता उत्पादनाचा समोरून सरळ आणि स्पष्ट फोटो काढा, जेणेकरून अचूक माप लिहिता येईल.';
        case 'interior_view':
          return 'उत्पादन उघडून आतील भागाचा स्पष्ट फोटो काढा.';
        case 'package_contents':
          return 'ग्राहकाला बॉक्समध्ये जे काही साहित्य मिळणार आहे, ते सर्व एकत्र ठेवून फोटो काढा.';
        default:
          return 'स्वच्छ आणि चांगल्या प्रकाशात उत्पादनाचा फोटो काढा.';
      }
    }
    if (lang == 'gu') {
      switch (role) {
        case 'main_image':
          return 'સંપૂર્ણ ઉત્પાદનનો સામેથી સ્પષ્ટ ફોટો પાડો. ઉત્પાદન પૂરું દેખાવું જોઈએ.';
        case 'alternate_angle':
          return 'હવે ઉત્પાદનને થોડું ફેરવો અને બાજુ અથવા પાછળનો ફોટો પાડો.';
        case 'product_details':
          return 'કેમેરા થોડો નજીક લાવો અને ઝીણી ડિઝાઇનનો ફોટો પાડો.';
        case 'lifestyle':
          return 'આ ઉત્પાદન ઘરમાં અથવા રોજિંદા ઉપયોગમાં કેવું દેખાશે તે બતાવો.';
        case 'dimensions':
          return 'હવે ઉત્પાદનનો સામેથી સીધો ફોટો પાડો જેથી અમે સાચું માપ લખી શકીએ.';
        case 'interior_view':
          return 'ઉત્પાદન ખોલીને અંદરના ભાગનો સ્પષ્ટ ફોટો પાડો.';
        case 'package_contents':
          return 'બોક્સમાં ગ્રાહકને જે વસ્તુઓ મળશે તે બધી સાથે રાખીને ફોટો પાડો.';
        default:
          return 'સારા પ્રકાશમાં ઉત્પાદનનો સ્પષ્ટ ફોટો પાડો.';
      }
    }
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
  }

  Future<void> speakForRole(String role) async {
    _lastRole = role;
    _lastLocalizedMap = null;
    _lastFallbackEn = null;
    final text = rolePromptText(role);
    _lastInstruction = text;
    try {
      await _tts.speak(text, language: lang);
    } catch (_) {}
  }

  Future<void> speakQualityFeedback(bool passed, List<String> issues) async {
    if (passed) {
      await speakMap({
        'hi': 'शाबाश! फोटो बहुत साफ आई है। अब आप इसे इस्तेमाल कर सकते हैं।',
        'mr': 'छान! फोटो खूप स्पष्ट आला आहे. आता तुम्ही हा फोटो वापरू शकता.',
        'gu': 'શાબાશ! ફોટો ખૂબ જ સ્પષ્ટ આવ્યો છે. હવે તમે આ ફોટો વાપરી શકો છો.',
        'en': 'Great! Your photo is clear and sharp. Tap Use Photo to continue.',
      }, 'Great! Your photo is clear and sharp.');
      return;
    }
    final first = issues.isNotEmpty ? issues.first.toLowerCase() : '';
    if (first.contains('blur')) {
      await speakMap({
        'hi': 'फोटो थोड़ी धुंधली है। कृपया कैमरा स्थिर रखकर दोबारा फोटो लीजिए।',
        'mr': 'फोटो थोडा अस्पष्ट आला आहे. कृपया फोन स्थिर धरून पुन्हा फोटो काढा.',
        'gu': 'ફોટો થોડો ધૂંધળો છે. કૃપા કરીને ફોન સ્થિર રાખીને ફરી ફોટો પાડો.',
        'en': 'The photo is a bit blurry. Please hold the phone steady and take it again.',
      }, 'The photo is a bit blurry. Please hold the phone steady and take it again.');
    } else if (first.contains('dark') || first.contains('light')) {
      await speakMap({
        'hi': 'फोटो में रोशनी कम है। कृपया अच्छी रोशनी में दोबारा फोटो लीजिए।',
        'mr': 'फोटोमध्ये प्रकाश कमी आहे. कृपया चांगल्या प्रकाशात पुन्हा फोटो काढा.',
        'gu': 'ફોટોમાં પ્રકાશ ઓછો છે. કૃપા કરીને સારા પ્રકાશમાં ફરી ફોટો પાડો.',
        'en': 'The photo is too dark. Please move to brighter light and try again.',
      }, 'The photo is too dark. Please move to brighter light and try again.');
    } else {
      await speakMap({
        'hi': 'प्रोडक्ट साफ नहीं दिख रहा है। कृपया प्रोडक्ट को बीच में रखकर दोबारा फोटो लीजिए।',
        'mr': 'उत्पादन स्पष्ट दिसत नाहीये. कृपया उत्पादन मध्यभागी ठेवून पुन्हा फोटो काढा.',
        'gu': 'ઉત્પાદન સ્પષ્ટ દેખાતું નથી. કૃપા કરીને ઉત્પાદન વચ્ચે રાખીને ફરી ફોટો પાડો.',
        'en': 'The product is not clearly visible. Center it in the frame and retake.',
      }, 'The product is not clearly visible. Center it in the frame and retake.');
    }
  }

  Future<void> speakDimensionPrompt() => speakMap({
        'hi': 'आपके प्रोडक्ट की लंबाई, चौड़ाई और ऊंचाई कितनी है? सेंटीमीटर में लिखिए।',
        'mr': 'तुमच्या उत्पादनाची लांबी, रुंदी आणि उंची किती आहे? सेंटीमीटरमध्ये लिहा.',
        'gu': 'તમારા ઉત્પાદનની લંબાઈ, પહોળાઈ અને ઊંચાઈ કેટલી છે? સેન્ટીમીટરમાં લખો.',
        'en': 'What are your product length, width, and height? Enter measurements in centimeters.',
      }, 'Enter your product length, width, and height.');

  Future<void> speakApproved() => speakMap({
        'hi': 'बढ़िया! यह फोटो मंजूर हो गई है।',
        'mr': 'छान! हा फोटो मंजूर झाला आहे.',
        'gu': 'સરસ! આ ફોટો મંજૂર થઈ ગયો છે.',
        'en': 'Great! This photo is approved.',
      }, 'Great! This photo is approved.');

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
      onError?.call(_pick({
        'hi': 'माइक अभी उपलब्ध नहीं है, कृपया बटन दबाएं।',
        'mr': 'माइक सध्या उपलब्ध नाही, कृपया बटण वापरा.',
        'gu': 'માઇક હાલમાં ઉપલબ્ધ નથી, કૃપા કરીને બટન દબાવો.',
        'en': 'Voice commands unavailable offline. Please use the buttons.',
      }, 'Voice commands unavailable offline. Please use the buttons.'));
      return;
    }

    await _tts.stop();
    await _stt.listen(
      localeId: _tts.currentLocale.replaceAll('-', '_'),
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
