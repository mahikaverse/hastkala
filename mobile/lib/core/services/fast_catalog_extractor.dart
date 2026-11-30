/// Ultra-fast on-device catalog extractor for numeric/factual data only.
/// This extracts: price, material, size, weight, quantity, making_time, location, color.
/// It does NOT generate: product_name, craft, craft_story, artisan_intro, description.
/// Those must come from the LLM backend.
class FastCatalogExtractor {
  static Map<String, dynamic> extract(String transcript) {
    final t = transcript.trim();
    if (t.isEmpty) {
      return _emptyResult();
    }

    final lower = t.toLowerCase();

    // 1. Price
    int? price;
    final pricePatterns = [
      RegExp(r'(?:price|keemat|kimat|rate|cost|lagat|bhav|किंमत|दर|भाव|કિંમત|ભાવ|ధర|వెల|விலை|ਕੀਮਤ|ਭਾਅ)\s*(?:is|hai|h|aahe|che|undi|aagum|hove|:)?\s*₹?\s*(\d[\d,]*)'),
      RegExp(r'₹\s*(\d[\d,]*)'),
      RegExp(r'(\d[\d,]*)\s*(?:rupees|rupaye|rupee|rs\.?|r[ps]\b|रुपये|રૂપિયા|రూపాయలు|రూ\.|ரூபாய்|ரூ\.|ਰੁਪਏ)'),
      RegExp(r'(?:bika|bechenge|denge|milega|rakha|rakhi|dya|aapo|ivvandi|thanga|devo)\s*(\d[\d,]*)\s*(?:mein|me|ka|ki|madhye|ma|lo|il|vich)'),
    ];
    for (final p in pricePatterns) {
      final m = p.firstMatch(lower);
      if (m != null) {
        price = int.tryParse(m.group(1)!.replaceAll(',', ''));
        if (price != null) break;
      }
    }

    // 2. Material — only when explicitly mentioned
    final materials = <String, List<String>>{
      'Terracotta': ['terracotta', 'teracota', 'pakki mitti', 'baked clay', 'भाजलेली माती', 'પાકી માટી', 'కాల్చిన మట్టి', 'சுட்ட களிமண்', 'ਪੱਕੀ ਮਿੱਟੀ'],
      'Clay': ['clay', 'mitti', 'chikni mitti', 'kali mitti', 'lal mitti', 'माती', 'ચીકણી માટી', 'કાળી માટી', 'લાલ માટી', 'మట్టి', 'జిగురు మట్టి', 'నల్ల మట్టి', 'ఎర్ర మట్టి', 'மண்', 'களிமண்', 'ਮਿੱਟੀ'],
      'Bamboo': ['bamboo', 'baans', 'bans', 'cane', 'बांबू', 'વાંસ', 'వెదురు', 'மூங்கில்', 'ਬਾਂਸ'],
      'Teak Wood': ['teak', 'sagwan', 'saagwan', 'सागवान', 'સાગવાન', 'టేకు', 'தேக்கு', 'ਸਾਗਵਾਨ'],
      'Sheesham Wood': ['sheesham', 'shisham', 'rosewood', 'शीशम', 'શીશમ', 'ఇరిడి', 'రోజ్వుడ్', 'ਸ਼ੀਸ਼ਮ'],
      'Wood': ['wood', 'wooden', 'lakdi', 'lakadi', 'kashth', 'लाकूड', 'લાકડું', 'చెక్క', 'కలప', 'மரம்', 'மர', 'ਲੱਕੜ'],
      'Silk': ['silk', 'reshmi', 'resham', 'tussar', 'muga', 'chanderi', 'banarasi silk', 'रेशीम', 'રેશમ', 'పట్టు', 'பட்டு', 'ਰੇਸ਼ਮ'],
      'Cotton': ['cotton', 'sooti', 'suti', 'khadi', 'malmal', 'कापूस', 'કપાસ', 'పత్తి', 'பருத்தி', 'ਕਪਾਹ', 'ਸੂਤ'],
      'Brass': ['brass', 'peetal', 'pital', 'पितळ', 'પીતળ', 'ఇత్తడి', 'பித்தளை', 'ਪਿੱਤਲ'],
      'Copper': ['copper', 'tamba', 'taamba', 'तांबे', 'તાંબુ', 'రాగి', 'செம்பு', 'ਤਾਂਬਾ'],
      'Bronze': ['bronze', 'kansa', 'kaansa', 'कांस्य', 'કાંસુ', 'కంచు', 'வெண்கலம்', 'ਕਾਂਸੀ'],
      'Marble': ['marble', 'sangmarmar', 'patthar', 'stone', 'सफर', 'સંગેમરમર', 'పాలరాయి', 'రాయి', 'பளிங்கு', 'கல்', 'ਸੰਗਮਰਮਰ', 'ਪੱਥਰ'],
      'Jute': ['jute', 'patson', 'san', 'ताग', 'શણ', 'జనపనార', 'சணல்', 'ਪਟਸਨ'],
      'Leather': ['leather', 'chamda', 'chamde', 'चामडे', 'ચામડું', 'తోలు', 'தோல்', 'ਚਮੜਾ'],
      'Ceramic': ['ceramic', 'porcelain', 'chini mitti', 'चीनी माती', 'ચીનાઈ માટી', 'పింగాణీ', 'பீங்கான்', 'ਚੀਨੀ ਮਿੱਟੀ'],
      'Glass': ['glass', 'kaanch', 'kanch', 'काच', 'કાચ', 'గాజు', 'கண்ணாடி', 'ਕੱਚ'],
      'Metal': ['metal', 'loha', 'iron', 'धातू', 'લોખંડ', 'లోహం', 'உலோகம்', 'ਧਾਤੂ', 'ਲੋਹਾ'],
      'Wool': ['wool', 'oon', 'pashmina', 'cashmere', 'लोकर', 'ઊન', 'ఉన్ని', 'கம்பளி', 'ਉੱਨ'],
    };

    String? material;
    for (final entry in materials.entries) {
      for (final kw in entry.value) {
        if (_containsWord(lower, kw)) {
          material = entry.key;
          break;
        }
      }
      if (material != null) break;
    }

    // 3. Color — only when explicitly mentioned
    final colors = <String, List<String>>{
      'Blue': ['blue', 'neela', 'neeli', 'aasmaani', 'निळा', 'વાદળી', 'నీలం', 'நீலம்', 'ਨੀਲਾ'],
      'Red': ['red', 'lal', 'laal', 'लाल', 'લાલ', 'ఎరుపు', 'சிகப்பு', 'சிவப்பு', 'ਲਾਲ'],
      'Green': ['green', 'hara', 'hari', 'हिरवा', 'લીલો', 'ఆకుపచ్చ', 'பச்சை', 'ਹਰਾ'],
      'Yellow': ['yellow', 'peela', 'peeli', 'पिवळा', 'પીળો', 'పసుపు', 'மஞ்சள்', 'ਪੀਲਾ'],
      'Black': ['black', 'kala', 'kali', 'काळा', 'કાળો', 'నలుపు', 'கருப்பு', 'ਕਾਲਾ'],
      'White': ['white', 'safed', 'chitta', 'पांढरा', 'સફેદ', 'తెలుపు', 'வெள்ளை', 'ਚਿੱਟਾ'],
      'Gold': ['gold', 'golden', 'sunehra', 'sunhara', 'zari', 'सोनेरी', 'સનેહરી', 'బంగారు', 'தங்கம்', 'ਸੁਨਹਿਰੀ'],
      'Silver': ['silver', 'chandi', 'rupehla', 'चांदेरी', 'રૂપેરી', 'వెండి', 'வெள்ளி', 'ਚਾਂਦੀ'],
      'Brown': ['brown', 'bhoora', 'bhoori', 'तपकिरी', 'બદામી', 'గోధుమ', 'பழுப்பு', 'ਭੂਰਾ'],
      'Pink': ['pink', 'gulabi', 'गुलाबी', 'ગુલાબી', 'గులాబీ', 'இளஞ்சிவப்பு', 'ਗੁਲਾਬੀ'],
      'Orange': ['orange', 'narangi', 'kesariya', 'केशरी', 'નારંગી', 'నారింజ', 'ஆரஞ்சு', 'ਸੰਤਰੀ'],
      'Multicolor': ['multicolor', 'colourful', 'rang biranga', 'multi-color', 'rangin', 'रंगीबेरंगी', 'રંગબેરંગી', 'రంగురంగుల', 'பலவண்ண', 'ਰੰਗ-ਬਿਰੰਗਾ'],
    };

    String? color;
    for (final entry in colors.entries) {
      for (final kw in entry.value) {
        if (_containsWord(lower, kw)) {
          color = entry.key;
          break;
        }
      }
      if (color != null) break;
    }

    // 4. Size
    String? size;
    final sizeRegex = RegExp(r'(\d+(?:\.\d+)?\s*(?:inch|inches|cm|centimeters?|feet|foot|meter|in|ft)\b)');
    final sm = sizeRegex.firstMatch(lower);
    if (sm != null) {
      size = sm.group(1)!.trim();
    } else {
      if (_containsWord(lower, 'small') || _containsWord(lower, 'chhota') || _containsWord(lower, 'chhoti') ||
          _containsWord(lower, 'लहान') || _containsWord(lower, 'નાનું') || _containsWord(lower, 'చిన్న') || _containsWord(lower, 'சிறிய') || _containsWord(lower, 'ਛੋਟਾ')) {
        size = 'Small';
      } else if (_containsWord(lower, 'medium') || _containsWord(lower, 'madhyam') || _containsWord(lower, 'beech ka') ||
          _containsWord(lower, 'मध्यम') || _containsWord(lower, 'మధ్యస్థ') || _containsWord(lower, 'நடுத்தர') || _containsWord(lower, 'ਦਰਮਿਆਨਾ')) {
        size = 'Medium';
      } else if (_containsWord(lower, 'large') || _containsWord(lower, 'bada') || _containsWord(lower, 'badi') || _containsWord(lower, 'big') ||
          _containsWord(lower, 'मोठा') || _containsWord(lower, 'મોટું') || _containsWord(lower, 'పెద్ద') || _containsWord(lower, 'பெரிய') || _containsWord(lower, 'ਵੱਡਾ')) {
        size = 'Large';
      } else if (_containsWord(lower, 'extra large') || _containsWord(lower, 'xl')) {
        size = 'XL';
      }
    }

    // 5. Weight
    String? weight;
    final weightRegex = RegExp(r'(\d+(?:\.\d+)?\s*(?:gram|grams|gm|gms|g|kg|kilogram|kilo|ग्रॅम|કિલો|గ్రాములు|கிராம்|ਕਿਲੋ|ਗ੍ਰਾਮ)\b)');
    final wm = weightRegex.firstMatch(lower);
    if (wm != null) {
      weight = wm.group(1)!.trim();
    } else if (lower.contains('aadha kilo') || lower.contains('aadha kg')) {
      weight = '500 g';
    } else if (lower.contains('ek kilo') || lower.contains('1 kilo')) {
      weight = '1 kg';
    }

    // 6. Quantity (Ready Stock)
    int? quantity;
    final qtyRegex = RegExp(r'(\d+)\s*(?:piece|pieces|pcs|pc|item|items|set)\b');
    final qm = qtyRegex.firstMatch(lower);
    if (qm != null) {
      quantity = int.tryParse(qm.group(1)!);
    } else if (lower.contains('single piece') || lower.contains('ek piece') || lower.contains('1 piece')) {
      quantity = 1;
    } else if (lower.contains('do piece') || lower.contains('pair') || lower.contains('joda')) {
      quantity = 2;
    }

    // 7. Production Capacity
    String? productionCapacity;
    final capPatterns = [
      RegExp(r'(\d+)\s*(?:piece|pcs|item)?\s*(?:mahine|month|hafte|week|din|day)\s*(?:me|mein)?\s*(?:bana sakte|ban sakte|supply)'),
      RegExp(r'(?:har\s+)?(?:mahine|month|hafte|week|din|day)\s*(?:me|mein)?\s*(\d+)\s*(?:piece|pcs|item)?\s*(?:bana sakte|ban sakte|supply|banate|bana paenge)'),
    ];
    for (final p in capPatterns) {
      final capMatch = p.firstMatch(lower);
      if (capMatch != null) {
        productionCapacity = '${capMatch.group(1)} pieces';
        break;
      }
    }

    // 8. Making Time
    String? makingTime;
    final timeMap = [
      (RegExp(r'(\d+)\s*(?:din|days?)\b'), (Match m) => '${m.group(1)} days'),
      (RegExp(r'(\d+)\s*(?:hafte|hafta|weeks?)\b'), (Match m) => '${m.group(1)} weeks'),
      (RegExp(r'(\d+)\s*(?:mahine|mahina|months?)\b'), (Match m) => '${m.group(1)} months'),
      (RegExp(r'(\d+)\s*(?:ghante|ghanta|hours?)\b'), (Match m) => '${m.group(1)} hours'),
      (RegExp(r'\bek\s*din\b'), (Match _) => '1 day'),
      (RegExp(r'\bdo\s*din\b'), (Match _) => '2 days'),
      (RegExp(r'\bteen\s*din\b'), (Match _) => '3 days'),
      (RegExp(r'\bchar\s*din\b'), (Match _) => '4 days'),
      (RegExp(r'\bpanch\s*din\b'), (Match _) => '5 days'),
      (RegExp(r'\bek\s*hafta\b'), (Match _) => '1 week'),
      (RegExp(r'\bdo\s*hafte\b'), (Match _) => '2 weeks'),
    ];
    for (final pair in timeMap) {
      final m = pair.$1.firstMatch(lower);
      if (m != null) {
        makingTime = pair.$2(m);
        break;
      }
    }

    // 9. Making Process — only if explicitly described
    String? makingProcess;
    final processHints = <String>[];
    if (lower.contains('wheel') || lower.contains('chaak')) {
      processHints.add('Wheel-turned');
    }
    if (lower.contains('carv') || lower.contains('nakkashi')) {
      processHints.add('Hand-carved');
    }
    if (lower.contains('paint') || lower.contains('rang') || lower.contains('chitra')) {
      processHints.add('Hand-painted');
    }
    if (lower.contains('weave') || lower.contains('bunai') || lower.contains('handloom')) {
      processHints.add('Handloom woven');
    }
    if (lower.contains('mould') || lower.contains('dhalai')) {
      processHints.add('Molded and cured');
    }
    if (lower.contains('bhatti') || lower.contains('kiln') || lower.contains('pakate')) {
      processHints.add('Kiln-baked');
    }
    if (processHints.isNotEmpty) {
      makingProcess = processHints.join(', ');
    }

    // 10. Location — only when explicitly mentioned
    final locations = [
      'Jaipur', 'Varanasi', 'Banaras', 'Lucknow', 'Jodhpur', 'Udaipur',
      'Kutch', 'Surat', 'Ahmedabad', 'Bhopal', 'Indore', 'Kashmir',
      'Srinagar', 'Bengal', 'Kolkata', 'Mysore', 'Bhubaneswar', 'Delhi',
      'Rajasthan', 'Gujarat', 'Uttar Pradesh', 'Madhya Pradesh', 'Odisha',
      'Assam', 'Bihar', 'Tamil Nadu', 'Kerala', 'Karnataka', 'Punjab'
    ];
    String? location;
    for (final loc in locations) {
      if (_containsWord(lower, loc.toLowerCase())) {
        location = loc;
        break;
      }
    }

    // 11. Product name / category / craft — from what the artisan actually said
    String? product;
    String? category;
    for (final entry in _productTable) {
      for (final kw in entry.$2.split('|')) {
        if (_containsWord(lower, kw.trim())) {
          product = entry.$1;
          category = entry.$3;
          break;
        }
      }
      if (product != null) break;
    }
    category ??= _categoryFromMaterial(material);

    String? craft;
    if (processHints.isNotEmpty) {
      craft = _craftFromHints(processHints);
    } else if (category != null) {
      craft = _craftByCategory[category];
    }

    String? productName;
    if (product != null) {
      final adj = _findAdjective(lower);
      if (adj != null) {
        productName = '${_capitalize(adj)} $product';
      } else {
        final parts = <String>[];
        if (color != null && color != 'Multicolor') parts.add(color);
        if (material != null) parts.add(material);
        parts.add(product);
        productName = parts.join(' ');
      }
    }

    // Factual data + speech-derived semantic fields (offline fallback)
    return {
      'product_name': productName,
      'category': category,
      'material': material,
      'craft': craft,
      'color': color,
      'size': size,
      'weight': weight,
      'quantity': quantity,
      'production_capacity': productionCapacity,
      'making_time': makingTime,
      'making_process': makingProcess,
      'location': location,
      'price': price,
      'description': null,
      'craft_story': null,
      'artisan_intro': null,
    };
  }

  /// (product, keywords, category) — keyword list separated by '|'
  static const List<(String, String, String)> _productTable = [
    ('Wall Hanging', 'wall hanging|wall decor', 'Other Crafts'),
    ('Cushion Cover', 'cushion cover|cushion', 'Textiles & Handloom'),
    ('Bedsheet', 'bedsheet|bed sheet|chadar', 'Textiles & Handloom'),
    ('Carpet', 'carpet|rug|darri|durrie|durries|jajam', 'Textiles & Handloom'),
    ('Saree', 'saree|saadi|sari|sarees', 'Textiles & Handloom'),
    ('Dupatta', 'dupatta|odhni|odni', 'Textiles & Handloom'),
    ('Kurta', 'kurti|kurta', 'Textiles & Handloom'),
    ('Shawl', 'shawl|stole', 'Textiles & Handloom'),
    ('Toran', 'toran', 'Textiles & Handloom'),
    ('Jhumka Earrings', 'jhumka|jhumki|earring|earrings', 'Jewelry & Accessories'),
    ('Bangle', 'bangle|bangles|chudi|chudiyon|kada', 'Jewelry & Accessories'),
    ('Necklace', 'necklace|haar|mala', 'Jewelry & Accessories'),
    ('Bracelet', 'bracelet|kangan', 'Jewelry & Accessories'),
    ('Keychain', 'keychain', 'Jewelry & Accessories'),
    ('Wallet', 'wallet|purse|batua', 'Leather Craft'),
    ('Mojari', 'mojari|jutti|chappal|footwear', 'Leather Craft'),
    ('Bag', 'jhola|handbag|tote bag|jeb', 'Textiles & Handloom'),
    ('Jewellery Box', 'jewellery box|jewelry box', 'Woodwork'),
    ('Storage Box', 'petara|sandook|storage box|box', 'Woodwork'),
    ('Stool', 'stool|chowki|peera|mora', 'Woodwork'),
    ('Table', 'table|mez', 'Woodwork'),
    ('Chair', 'chair|kursi', 'Woodwork'),
    ('Tray', 'tray', 'Woodwork'),
    ('Toy', 'toy|khilona', 'Woodwork'),
    ('Drum', 'dholak|dhol|drum|nagara', 'Woodwork'),
    ('Mirror', 'aaina|aina|sheesha', 'Other Crafts'),
    ('Thali', 'thali', 'Metal Craft'),
    ('Lamp', 'table lamp|lamp|deepak', 'Metal Craft'),
    ('Bell', 'ghanti', 'Metal Craft'),
    ('Candle Stand', 'candle stand|candle holder', 'Metal Craft'),
    ('Pen Stand', 'pen stand|pen holder', 'Other Crafts'),
    ('Diya', 'diya|diye|diyas', 'Pottery & Ceramics'),
    ('Flower Pot', 'flower pot|planter|gamla|gamle', 'Pottery & Ceramics'),
    ('Pot', 'matka|kalash|ghada|water pot', 'Pottery & Ceramics'),
    ('Vase', 'vase', 'Pottery & Ceramics'),
    ('Bowl', 'katori|katoriyan|bowl', 'Pottery & Ceramics'),
    ('Mug', 'mug', 'Pottery & Ceramics'),
    ('Dinner Set', 'dinner set|kitchen set|tableware', 'Pottery & Ceramics'),
    ('Basket', 'basket|tokri|tokra|tokriyan', 'Bamboo & Cane'),
    ('Floor Mat', 'chatai|floor mat|gashti', 'Bamboo & Cane'),
    ('Coaster', 'coaster', 'Bamboo & Cane'),
    ('Painting', 'painting|chitra|pattachitra|picture', 'Paintings & Art'),
  ];

  static const Map<String, String> _craftByCategory = {
    'Bamboo & Cane': 'Handwoven',
    'Pottery & Ceramics': 'Hand Painted',
    'Textiles & Handloom': 'Handloom Woven',
    'Metal Craft': 'Hand Beaten',
    'Woodwork': 'Hand Carved',
    'Jewelry & Accessories': 'Hand Assembled',
    'Paintings & Art': 'Hand Painted',
    'Leather Craft': 'Hand Stitched',
    'Stone Craft': 'Hand Carved',
    'Other Crafts': 'Hand Finished',
  };

  static const Map<String, String> _hintCraft = {
    'Wheel-turned': 'Wheel Turned',
    'Hand-carved': 'Hand Carved',
    'Hand-painted': 'Hand Painted',
    'Handloom woven': 'Handloom Woven',
    'Molded and cured': 'Molded And Cured',
    'Kiln-baked': 'Kiln Baked',
  };

  static String _craftFromHints(List<String> hints) {
    final out = <String>[];
    for (final h in hints) {
      final mapped = _hintCraft[h] ?? h;
      if (!out.contains(mapped)) out.add(mapped);
    }
    return out.join(', ');
  }

  static String? _categoryFromMaterial(String? material) {
    if (material == null) return null;
    final m = material.toLowerCase();
    if (m.contains('bamboo') || m.contains('cane')) return 'Bamboo & Cane';
    if (m.contains('clay') || m.contains('terracotta') || m.contains('ceramic') ||
        m.contains('pottery') || m.contains('porcelain')) {
      return 'Pottery & Ceramics';
    }
    if (m.contains('cotton') || m.contains('silk') || m.contains('linen') ||
        m.contains('wool') || m.contains('jute') || m.contains('khadi')) {
      return 'Textiles & Handloom';
    }
    if (m.contains('brass') || m.contains('copper') || m.contains('bronze') ||
        m.contains('iron') || m.contains('metal')) {
      return 'Metal Craft';
    }
    if (m.contains('wood') || m.contains('teak') || m.contains('sheesham')) return 'Woodwork';
    if (m.contains('gold') || m.contains('silver') || m.contains('bead') ||
        m.contains('pearl') || m.contains('zari')) {
      return 'Jewelry & Accessories';
    }
    if (m.contains('leather')) return 'Leather Craft';
    if (m.contains('marble') || m.contains('stone')) return 'Stone Craft';
    return null;
  }

  static String? _findAdjective(String lower) {
    const adjectives = [
      'decorative', 'traditional', 'designer', 'fancy', 'handmade',
      'handcrafted', 'beautiful', 'unique', 'royal', 'antique', 'custom',
    ];
    for (final a in adjectives) {
      if (_containsWord(lower, a)) return a;
    }
    return null;
  }

  static String _capitalize(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  static Map<String, dynamic> extractStep1(String transcript) {
    final full = extract(transcript);
    return {
      'product_name': full['product_name'],
      'category': full['category'],
      'material': full['material'],
      'craft': full['craft'],
      'color': full['color'],
      'size': full['size'],
      'weight': full['weight'],
      'description': full['description'],
    };
  }

  static Map<String, dynamic> extractStep2(String transcript) {
    final full = extract(transcript);
    return {
      'quantity': full['quantity'],
      'production_capacity': full['production_capacity'],
      'making_time': full['making_time'],
      'making_process': full['making_process'],
    };
  }

  static Map<String, dynamic> extractStep3(String transcript) {
    final full = extract(transcript);
    return {
      'craft_story': full['craft_story'],
      'location': full['location'],
      'artisan_intro': full['artisan_intro'],
    };
  }

  static bool _containsWord(String text, String word) {
    if (word.contains(' ')) {
      return text.contains(word);
    }
    // Indic scripts do not have ASCII word boundaries (\b fails on non-ASCII)
    final isAscii = word.codeUnits.every((c) => c <= 127);
    if (!isAscii) {
      return text.contains(word);
    }
    return RegExp(r'\b' + RegExp.escape(word) + r'\b').hasMatch(text);
  }

  static Map<String, dynamic> _emptyResult() {
    return {
      'product_name': null,
      'category': null,
      'material': null,
      'craft': null,
      'color': null,
      'size': null,
      'weight': null,
      'quantity': null,
      'production_capacity': null,
      'making_time': null,
      'making_process': null,
      'location': null,
      'price': null,
      'description': null,
      'craft_story': null,
      'artisan_intro': null,
    };
  }
}
