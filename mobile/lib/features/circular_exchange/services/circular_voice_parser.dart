class ParsedQuantityResult {
  final double? quantity;
  final String? unit;

  const ParsedQuantityResult({this.quantity, this.unit});
}

class ParsedMaterialSpeech {
  final String? category;
  final double? quantity;
  final String? unit;
  final String? condition;

  const ParsedMaterialSpeech({
    this.category,
    this.quantity,
    this.unit,
    this.condition,
  });

  bool get hasAny =>
      category != null || quantity != null || unit != null || condition != null;
}

class CircularVoiceParser {
  static const Map<String, double> _numberWords = {
    'half': 0.5,
    'aadha': 0.5,
    'adha': 0.5,
    'one': 1,
    'ek': 1,
    'dedh': 1.5,
    'two': 2,
    'do': 2,
    'dhai': 2.5,
    'three': 3,
    'teen': 3,
    'four': 4,
    'char': 4,
    'chaar': 4,
    'five': 5,
    'paanch': 5,
    'panch': 5,
    'six': 6,
    'chhe': 6,
    'che': 6,
    'seven': 7,
    'saat': 7,
    'eight': 8,
    'aath': 8,
    'nine': 9,
    'nau': 9,
    'ten': 10,
    'das': 10,
    'fifteen': 15,
    'pandrah': 15,
    'twenty': 20,
    'bees': 20,
    'twenty five': 25,
    'pachchees': 25,
    'thirty': 30,
    'tees': 30,
    'fifty': 50,
    'pachas': 50,
    'hundred': 100,
    'sau': 100,
  };

  /// Parse spoken material category in English or Hindi. Returns null if unclear.
  static String? parseCategory(String speech) {
    final text = speech.trim().toLowerCase();
    if (text.isEmpty) return null;

    if (text.contains('cotton') ||
        text.contains('sooti') ||
        text.contains('suti') ||
        text.contains('kapas') ||
        text.contains('कॉटन') ||
        text.contains('सूती')) {
      return 'Cotton Fabric';
    }
    if (text.contains('silk') ||
        text.contains('resham') ||
        text.contains('reshmi') ||
        text.contains('सिल्क') ||
        text.contains('रेशम')) {
      return 'Silk Fabric';
    }
    if (text.contains('denim') ||
        text.contains('jeans') ||
        text.contains('डेनिम') ||
        text.contains('जींस')) {
      return 'Denim';
    }
    if (text.contains('wool') ||
        text.contains('woolen') ||
        RegExp(r'\b(oon|un)\b').hasMatch(text) ||
        text.contains('ऊन') ||
        text.contains('वूल')) {
      return 'Wool';
    }
    if (text.contains('synthetic') ||
        text.contains('polyester') ||
        text.contains('nylon') ||
        text.contains('सिंथेटिक')) {
      return 'Synthetic Fabric';
    }
    if (text.contains('yarn') ||
        text.contains('thread') ||
        text.contains('dhaga') ||
        text.contains('dhaaga') ||
        text.contains('suta') ||
        text.contains('धागा')) {
      return 'Yarn / Thread';
    }
    if (text.contains('mixed') ||
        text.contains('mix') ||
        text.contains('mila') ||
        text.contains('मिक्स')) {
      return 'Mixed Textile';
    }
    if (text.contains('other') || text.contains('anya') || text.contains('अन्य')) {
      return 'Other';
    }
    return null;
  }

  /// Extract positive numeric quantity and unit from Hindi or English speech.
  static ParsedQuantityResult parseQuantityAndUnit(String speech) {
    final text = speech.trim().toLowerCase();
    if (text.isEmpty) return const ParsedQuantityResult();

    double? qty;
    final numMatch = RegExp(r'(\d+(?:\.\d+)?)').firstMatch(text);
    if (numMatch != null) {
      qty = double.tryParse(numMatch.group(1)!);
    } else {
      for (final entry in _numberWords.entries) {
        if (RegExp('\\b${RegExp.escape(entry.key)}\\b').hasMatch(text)) {
          qty = entry.value;
          break;
        }
      }
    }

    String? unit;
    if (text.contains('kg') ||
        text.contains('kilo') ||
        text.contains('kilogram') ||
        text.contains('किलो')) {
      unit = 'kg';
    } else if (text.contains('gram') ||
        text.contains('grams') ||
        text.contains('gm') ||
        text.contains('ग्राम')) {
      unit = 'grams';
    } else if (text.contains('metre') ||
        text.contains('meter') ||
        text.contains('metres') ||
        text.contains('meters') ||
        text.contains('मीटर')) {
      unit = 'metres';
    } else if (text.contains('piece') ||
        text.contains('pieces') ||
        text.contains('pcs') ||
        text.contains('tukda') ||
        text.contains('tukde') ||
        text.contains('पीस')) {
      unit = 'pieces';
    }

    return ParsedQuantityResult(
      quantity: (qty != null && qty > 0) ? qty : null,
      unit: unit,
    );
  }

  /// Parse material condition in English or Hindi. Returns null if unclear.
  static String? parseCondition(String speech) {
    final text = speech.trim().toLowerCase();
    if (text.isEmpty) return null;

    if (text.contains('slightly dirty') ||
        text.contains('thoda ganda') ||
        text.contains('halka ganda') ||
        text.contains('thoda maila') ||
        text.contains('थोड़ा गंदा')) {
      return 'Slightly Dirty';
    }
    if (text.contains('clean') ||
        text.contains('saaf') ||
        text.contains('saf') ||
        text.contains('साफ') ||
        text.contains('क्लीन')) {
      return 'Clean';
    }
    if (text.contains('mixed') ||
        text.contains('mix') ||
        text.contains('mila') ||
        text.contains('मिक्स')) {
      return 'Mixed';
    }
    if (text.contains('damaged') ||
        text.contains('damage') ||
        text.contains('kharaab') ||
        text.contains('kharab') ||
        text.contains('phata') ||
        text.contains('fata') ||
        text.contains('खराब') ||
        text.contains('फटा')) {
      return 'Damaged';
    }
    return null;
  }

  /// Parse colour pattern / type from Hindi, Hinglish, or English speech.
  static String? parseColourType(String speech) {
    final text = speech.trim().toLowerCase();
    if (text.isEmpty) return null;

    if (text.contains('pure white') ||
        text.contains('bilkul safed') ||
        text.contains('shudh safed') ||
        text.contains('एकदम सफेद') ||
        text.contains('बिल्कुल सफेद')) {
      return 'Pure White';
    }
    if (text.contains('natural') ||
        text.contains('unbleached') ||
        text.contains('kora') ||
        text.contains('raw') ||
        text.contains('नेचुरल') ||
        text.contains('कोरा')) {
      return 'Natural / Unbleached';
    }
    if (text.contains('printed') ||
        text.contains('pattern') ||
        text.contains('print') ||
        text.contains('design') ||
        text.contains('प्रिंट')) {
      return 'Printed / Patterned';
    }
    if (text.contains('multiple') ||
        text.contains('mixed') ||
        text.contains('mix') ||
        text.contains('alag') ||
        text.contains('multi') ||
        text.contains('bahut saare') ||
        text.contains('अलग') ||
        text.contains('मिक्स')) {
      return 'Multiple Colours / Mixed';
    }
    if (text.contains('single') ||
        text.contains('ek hi') ||
        text.contains('ek colour') ||
        text.contains('one colour') ||
        text.contains('one color') ||
        text.contains('solid') ||
        text.contains('एक ही')) {
      return 'Single Colour';
    }
    if (text.contains('not sure') ||
        text.contains('pata nahi') ||
        text.contains('maloom nahi') ||
        text.contains('पता नहीं')) {
      return 'Not Sure';
    }
    if (text.contains('other') || text.contains('anya') || text.contains('अन्य')) {
      return 'Other';
    }
    return null;
  }

  /// Extract one or more fabric colour names from Hindi, Hinglish, or English speech.
  static List<String> parseColours(String speech) {
    final text = speech.trim().toLowerCase();
    if (text.isEmpty) return const [];

    const colourKeywords = <String, List<String>>{
      'White': ['white', 'safed', 'सफेद', 'सफ़ेद'],
      'Black': ['black', 'kaala', 'kala', 'काला'],
      'Red': ['red', 'laal', 'lal', 'लाल'],
      'Blue': ['blue', 'neela', 'nila', 'नीला'],
      'Green': ['green', 'hara', 'हरा'],
      'Yellow': ['yellow', 'peela', 'pila', 'पीला'],
      'Pink': ['pink', 'gulabi', 'गुलाबी'],
      'Orange': ['orange', 'narangi', 'santri', 'kesariya', 'नारंगी', 'केसरिया'],
      'Purple': ['purple', 'violet', 'baingani', 'jamuni', 'बैंगनी', 'जामुनी'],
      'Brown': ['brown', 'bhoora', 'bhura', 'भूरा'],
      'Grey': ['grey', 'gray', 'slati', 'सलेटी', 'ग्रे'],
      'Beige': ['beige', 'cream', 'badami', 'क्रीम', 'बेज'],
    };

    final found = <String>[];
    for (final entry in colourKeywords.entries) {
      for (final kw in entry.value) {
        if (text.contains(kw)) {
          if (!found.contains(entry.key)) {
            found.add(entry.key);
          }
          break;
        }
      }
    }
    if (found.isEmpty &&
        (text.contains('other') || text.contains('anya') || text.contains('अन्य'))) {
      found.add('Other');
    }
    return found;
  }

  /// Parse category, quantity, unit, and condition from a natural Hindi/English sentence.
  static ParsedMaterialSpeech parseAll(String speech) {
    final q = parseQuantityAndUnit(speech);
    return ParsedMaterialSpeech(
      category: parseCategory(speech),
      quantity: q.quantity,
      unit: q.unit,
      condition: parseCondition(speech),
    );
  }
}
