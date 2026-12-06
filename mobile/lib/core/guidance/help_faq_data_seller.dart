import '../../app/router.dart';
import 'help_faq_model.dart';

/// Predefined Seller / Artisan FAQs verified against actual HastKala screens.
const List<HelpFAQModel> sellerHelpFaqs = [
  // 1. Add / Upload Product
  HelpFAQModel(
    id: 'seller_add_product',
    roleScope: HelpRoleScope.seller,
    topic: 'Product Management',
    question: {
      'en': 'How do I add or upload a new product?',
      'hi': 'मैं नया प्रोडक्ट कैसे जोड़ूँ या अपलोड करूँ?',
      'mr': 'मी नवीन उत्पादन कसे जोडू किंवा अपलोड करू?',
      'gu': 'હું નવું ઉત્પાદન કેવી રીતે ઉમેરું અથવા અપલોડ કરું?',
      'te': 'నేను కొత్త ఉత్పత్తిని ఎలా జోడించాలి లేదా అప్‌లోడ్ చేయాలి?',
      'ta': 'புதிய பொருளை எப்படிச் சேர்ப்பது அல்லது பதிவேற்றுவது?',
      'pa': 'ਮੈਂ ਨਵਾਂ ਉਤਪਾਦ ਕਿਵੇਂ ਜੋੜਾਂ ਜਾਂ ਅੱਪਲੋਡ ਕਰਾਂ?',
    },
    answer: {
      'en':
          'Go to the Home tab on Seller Dashboard and tap Add Product. Then capture or upload product photos in Photo Studio, review and approve them, and complete the voice details, quantity, story (for handmade), price, and publish steps.',
      'hi':
          'नया प्रोडक्ट जोड़ने के लिए Home पेज पर जाएँ और Add Product पर क्लिक करें। इसके बाद अपने प्रोडक्ट की फोटो लें या Gallery से फोटो चुनें। फिर आगे दिए गए steps पूरे करें।',
      'mr':
          'नवीन उत्पादन जोडण्यासाठी Home वर जा आणि Add Product वर टॅप करा. त्यानंतर उत्पादनाचे फोटो घ्या किंवा Gallery मधून निवडा आणि पुढील पायऱ्या पूर्ण करा.',
      'gu':
          'નવું ઉત્પાદન ઉમેરવા માટે Home પર જાઓ અને Add Product પર ટેપ કરો. ત્યારબાદ ફોટા લો અથવા Gallery માંથી પસંદ કરો અને આગળના પગલાં પૂર્ણ કરો.',
      'te':
          'కొత్త ఉత్పత్తిని జోడించడానికి Home పై Add Product నొక్కండి. తర్వాత ఫోటోలు తీయండి లేదా Gallery నుండి ఎంచుకుని తదుపరి దశలను పూర్తి చేయండి.',
      'ta':
          'புதிய பொருளைச் சேர்க்க Home பக்கத்தில் Add Product என்பதைத் தட்டவும். பின்னர் புகைப்படம் எடுத்து அல்லது Gallery-இல் இருந்து தேர்ந்தெடுத்து அடுத்த படிகளை முடிக்கவும்.',
      'pa':
          'ਨਵਾਂ ਉਤਪਾਦ ਜੋੜਨ ਲਈ Home \'ਤੇ Add Product ਦਬਾਓ। ਫਿਰ ਫੋਟੋ ਲਓ ਜਾਂ Gallery ਤੋਂ ਚੁਣੋ ਅਤੇ ਅਗਲੇ ਕਦਮ ਪੂਰੇ ਕਰੋ।',
    },
    shortVoice: {
      'en': 'Tap Add Product on Home, take or upload photos, then complete the details and publish steps.',
      'hi': 'Home पेज पर Add Product दबाएँ, फोटो लें या चुनें, और आगे के steps पूरे करके publish करें।',
      'mr': 'Home वर Add Product दाबा, फोटो घ्या किंवा निवडा आणि पुढील पायऱ्या पूर्ण करा.',
      'gu': 'Home પર Add Product દબાવો, ફોટો લો અથવા પસંદ કરો અને આગળના પગલાં પૂર્ણ કરો.',
      'te': 'Home లో Add Product నొక్కి ఫోటోలు తీసి వివరాలను పూర్తి చేయండి.',
      'ta': 'Home-இல் Add Product தட்டி புகைப்படம் எடுத்து விவரங்களை முடிக்கவும்.',
      'pa': 'Home \'ਤੇ Add Product ਦਬਾਓ, ਫੋਟੋ ਲਓ ਅਤੇ ਅਗਲੇ ਕਦਮ ਪੂਰੇ ਕਰੋ।',
    },
    steps: {
      'en': [
        'Open Home (Artisan Dashboard).',
        'Tap Add Product.',
        'Capture or upload product photos in Photo Studio.',
        'Review and approve photos in Final Gallery Review.',
        'Enter product details in Step 1 (Handmade or Ready-made).',
        'Add quantity and variants in Step 2.',
        'Add craft story in Step 3 (if Handmade).',
        'Set price and publish on Ready to Publish.',
      ],
      'hi': [
        'Home (Seller Dashboard) खोलें।',
        'Add Product बटन पर टैप करें।',
        'Photo Studio में फोटो लें या Gallery से अपलोड करें।',
        'सभी फोटो देखकर Approve करें।',
        'Step 1 में प्रोडक्ट की जानकारी भरें।',
        'Step 2 में मात्रा (quantity) जोड़ें।',
        'Handmade होने पर Step 3 में कहानी जोड़ें।',
        'कीमत तय करके Publish Product दबाएँ।',
      ],
      'mr': [
        'Home उघडा आणि Add Product दाबा.',
        'फोटो घ्या किंवा Gallery मधून अपलोड करा.',
        'सर्व फोटो तपासून Approve करा.',
        'तपशील, प्रमाण, किंमत भरून Publish करा.',
      ],
      'gu': [
        'Home ખોલો અને Add Product દબાવો.',
        'ફોટો લો અથવા Gallery માંથી અપલોડ કરો.',
        'બધા ફોટા ચકાસી Approve કરો.',
        'વિગતો, જથ્થો અને કિંમત ભરી Publish કરો.',
      ],
      'te': [
        'Home లో Add Product నొక్కండి.',
        'ఫోటోలు తీయండి లేదా అప్‌లోడ్ చేయండి.',
        'ఫోటోలను Approve చేసి వివరాలు మరియు ధర నమోదు చేసి Publish చేయండి.',
      ],
      'ta': [
        'Home-இல் Add Product தட்டவும்.',
        'புகைப்படங்களை எடுத்து அல்லது பதிவேற்றி Approve செய்யவும்.',
        'விவரங்கள், அளவு மற்றும் விலை சேர்த்து Publish செய்யவும்.',
      ],
      'pa': [
        'Home \'ਤੇ Add Product ਦਬਾਓ।',
        'ਫੋਟੋ ਲਓ ਜਾਂ ਅੱਪਲੋਡ ਕਰੋ ਅਤੇ Approve ਕਰੋ।',
        'ਵੇਰਵੇ, ਮਾਤਰਾ ਅਤੇ ਕੀਮਤ ਭਰ ਕੇ Publish ਕਰੋ।',
      ],
    },
    targetRoute: AppRoutes.artisanAddProduct,
    controls: ['Add Product', 'Photo Studio', 'Publish Product'],
    highlightActionId: 'add_product',
    keywords: [
      'add product',
      'how to add a product',
      'how to add product',
      'how to upload a product',
      'upload product',
      'new product',
      'list product',
      'create catalogue',
      'catalog',
      'प्रोडक्ट जोड़',
      'प्रोडक्ट अपलोड',
      'नया प्रोडक्ट',
      'उत्पादन जोडा',
      'ઉત્પાદન ઉમેરો',
      'પ્રોડક્ટ કેવી રીતે ઉમેરવું',
      'ఉత్పత్తి',
      'பொருள் சேர்',
      'ਉਤਪਾਦ ਜੋੜ',
    ],
    relatedIds: ['seller_product_photos', 'seller_price_assistant'],
  ),

  // 2. Capture / Upload / Edit Product Photos
  HelpFAQModel(
    id: 'seller_product_photos',
    roleScope: HelpRoleScope.seller,
    topic: 'Product Images',
    question: {
      'en': 'How do I capture, upload, remove background, or add dimensions to photos?',
      'hi': 'मैं फोटो कैसे लूँ, बैकग्राउंड कैसे हटाऊँ या नाप (dimensions) कैसे जोड़ूँ?',
      'mr': 'मी फोटो कसे घेऊ, बॅकग्राउंड कसा काढू किंवा मोजमाप कसे जोडू?',
      'gu': 'હું ફોટો કેવી રીતે લઉં, બેકગ્રાઉન્ડ કેવી રીતે હટાવું કે માપ કેવી રીતે ઉમેરું?',
      'te': 'ఫోటోలు ఎలా తీయాలి, బ్యాక్‌గ్రౌండ్ ఎలా తొలగించాలి లేదా కొలతలు ఎలా జోడించాలి?',
      'ta': 'புகைப்படம் எடுப்பது, பின்னணியை நீக்குவது அல்லது அளவுகளைச் சேர்ப்பது எப்படி?',
      'pa': 'ਮੈਂ ਫੋਟੋ ਕਿਵੇਂ ਲਵਾਂ, ਬੈਕਗ੍ਰਾਊਂਡ ਕਿਵੇਂ ਹਟਾਵਾਂ ਜਾਂ ਮਾਪ ਕਿਵੇਂ ਜੋੜਾਂ?',
    },
    answer: {
      'en':
          'Inside Smart Product Photo Studio, pick your category and marketplace, then capture with camera or pick multiple photos from Gallery. Tap any photo card to open the editor for background removal, presets, Free Gifts, or Dimensions, then confirm in Final Gallery Review.',
      'hi':
          'Photo Studio में पहले श्रेणी और मार्केटप्लेस चुनें, फिर कैमरे से फोटो लें या Gallery से चुनें। किसी भी फोटो पर टैप करके बैकग्राउंड हटाने, Free Gifts या Dimensions जोड़ने का एडिटर खोलें और अंत में Final Gallery Review में कन्फर्म करें।',
      'mr':
          'Photo Studio मध्ये श्रेणी निवडा आणि कॅमेरा किंवा Gallery मधून फोटो जोडा. फोटोवर टॅप करून बॅकग्राउंड काढू शकता किंवा मोजमाप जोडू शकता.',
      'gu':
          'Photo Studio માં શ્રેણી પસંદ કરી કેમેરા અથવા Gallery થી ફોટા ઉમેરો. ફોટા પર ટેપ કરીને બેકગ્રાઉન્ડ હટાવી કે માપ ઉમેરી શકો છો.',
      'te':
          'Photo Studio లో కెమెరా లేదా Gallery ద్వారా ఫోటోలు జోడించి, ఎడిటర్‌లో బ్యాక్‌గ్రౌండ్ తొలగించవచ్చు లేదా కొలతలు జోడించవచ్చు.',
      'ta':
          'Photo Studio-இல் கேமரா அல்லது Gallery மூலம் புகைப்படங்களைச் சேர்த்து, எடிட்டரில் பின்னணியை நீக்கி அளவுகளைச் சேர்க்கலாம்.',
      'pa':
          'Photo Studio ਵਿੱਚ ਕੈਮਰੇ ਜਾਂ Gallery ਤੋਂ ਫੋਟੋ ਜੋੜੋ ਅਤੇ ਐਡੀਟਰ ਵਿੱਚ ਬੈਕਗ੍ਰਾਊਂਡ ਹਟਾਓ ਜਾਂ ਮਾਪ ਜੋੜੋ।',
    },
    shortVoice: {
      'en': 'In Photo Studio, add photos from camera or gallery, tap any photo to edit background or dimensions, then confirm all images.',
      'hi': 'Photo Studio में कैमरा या Gallery से फोटो लें, फोटो पर टैप करके बैकग्राउंड या नाप बदलें और अंत में सभी फोटो कन्फर्म करें।',
      'mr': 'Photo Studio मध्ये फोटो जोडा, एडिटरमध्ये बॅकग्राउंड किंवा मोजमाप बदला आणि कन्फर्म करा.',
      'gu': 'Photo Studio માં ફોટા ઉમેરો, એડિટરમાં બેકગ્રાઉન્ડ કે માપ બદલો અને કન્ફર્મ કરો.',
      'te': 'Photo Studio లో ఫోటోలు జోడించి ఎడిట్ చేసి కన్ఫర్మ్ చేయండి.',
      'ta': 'Photo Studio-இல் புகைப்படங்களைச் சேர்த்து திருத்தி உறுதிப்படுத்தவும்.',
      'pa': 'Photo Studio ਵਿੱਚ ਫੋਟੋ ਜੋੜ ਕੇ ਐਡਿਟ ਕਰੋ ਅਤੇ ਕਨਫਰਮ ਕਰੋ।',
    },
    steps: {
      'en': [
        'Open Add Product to launch Photo Studio.',
        'Select product category and marketplace.',
        'Tap Camera or Gallery to add photos.',
        'Tap Edit on a slot to remove background, add Free Gifts, or add Dimensions.',
        'Review all photos and tap Confirm All Images.',
      ],
      'hi': [
        'Add Product से Photo Studio खोलें।',
        'श्रेणी और मार्केटप्लेस चुनें।',
        'Camera या Gallery से फोटो जोड़ें।',
        'किसी फोटो पर Edit दबाकर बैकग्राउंड, Free Gifts या Dimensions सेट करें।',
        'Confirm All Images पर टैप करें।',
      ],
      'mr': [
        'Photo Studio उघडा आणि श्रेणी निवडा.',
        'Camera किंवा Gallery मधून फोटो जोडा.',
        'Edit दाबून बॅकग्राउंड किंवा मोजमाप बदला आणि Confirm करा.',
      ],
      'gu': [
        'Photo Studio ખોલી શ્રેણી પસંદ કરો.',
        'Camera અથવા Gallery થી ફોટા ઉમેરો.',
        'Edit દબાવી બેકગ્રાઉન્ડ કે માપ સેટ કરી Confirm કરો.',
      ],
      'te': [
        'Photo Studio లో కెమెరా లేదా గ్యాలరీ నుండి ఫోటోలు జోడించి Edit తో మార్పులు చేసి Confirm నొక్కండి.',
      ],
      'ta': [
        'Photo Studio-இல் புகைப்படங்களைச் சேர்த்து Edit செய்து Confirm தட்டவும்.',
      ],
      'pa': [
        'Photo Studio ਵਿੱਚ ਫੋਟੋਆਂ ਜੋੜ ਕੇ Edit ਕਰੋ ਅਤੇ Confirm ਦਬਾਓ।',
      ],
    },
    targetRoute: AppRoutes.imageWorkflow,
    controls: ['Camera', 'Gallery', 'Edit', 'Confirm All Images'],
    keywords: [
      'photo',
      'image',
      'camera',
      'gallery',
      'background',
      'remove bg',
      'dimension',
      'free gift',
      'फोटो',
      'तस्वीर',
      'बैकग्राउंड',
      'गैलरी',
      'नाप',
    ],
    relatedIds: ['seller_add_product', 'seller_price_assistant'],
  ),

  // 3. Edit / View Published & Draft Products
  HelpFAQModel(
    id: 'seller_edit_manage_products',
    roleScope: HelpRoleScope.seller,
    topic: 'Product Management',
    question: {
      'en': 'How do I view published/draft products or edit a product?',
      'hi': 'मैं अपने प्रकाशित या ड्राफ़्ट प्रोडक्ट कैसे देखूँ और उन्हें एडिट कैसे करूँ?',
      'mr': 'मी माझी प्रकाशित किंवा ड्राफ्ट उत्पादने कशी पाहू आणि संपादित करू?',
      'gu': 'હું મારા પ્રકાશિત અથવા ડ્રાફ્ટ ઉત્પાદનો કેવી રીતે જોઉં અને એડિટ કરું?',
      'te': 'నా ప్రచురించిన లేదా డ్రాఫ్ట్ ఉత్పత్తులను ఎలా చూడాలి మరియు ఎడిట్ చేయాలి?',
      'ta': 'எனது வெளியிடப்பட்ட அல்லது வரைவுப் பொருட்களைப் பார்ப்பது மற்றும் திருத்துவது எப்படி?',
      'pa': 'ਮੈਂ ਆਪਣੇ ਪ੍ਰਕਾਸ਼ਿਤ ਜਾਂ ਡਰਾਫਟ ਉਤਪਾਦ ਕਿਵੇਂ ਵੇਖਾਂ ਅਤੇ ਐਡਿਟ ਕਰਾਂ?',
    },
    answer: {
      'en':
          'Open My Products from the Seller Dashboard. Use the All, Published, and Draft filter chips to view items. Tap any product to open Seller Product Details, then tap the Edit icon to update details, pricing, stock, or photos.',
      'hi':
          'Seller Dashboard से My Products खोलें। ऊपर All, Published और Draft फ़िल्टर से अपने प्रोडक्ट देखें। किसी प्रोडक्ट पर टैप करके खोलें और ऊपर दिए Edit आइकन से उसकी जानकारी, कीमत या फ़ोटो बदलें।',
      'mr':
          'Dashboard वरून My Products उघडा. All, Published, Draft फिल्टर वापरा आणि उत्पादनावर टॅप करून Edit करा.',
      'gu':
          'Dashboard પરથી My Products ખોલો. All, Published અને Draft ફિલ્ટર વાપરો અને ઉત્પાદન પર ટેપ કરીને Edit કરો.',
      'te':
          'Dashboard నుండి My Products తెరిచి All/Published/Draft ఫిల్టర్లతో చూసి, ఉత్పత్తిని నొక్కి Edit చేయండి.',
      'ta':
          'Dashboard-இல் இருந்து My Products திறந்து All/Published/Draft வடிகட்டியைப் பயன்படுத்தி பொருளை Edit செய்யலாம்.',
      'pa':
          'Dashboard ਤੋਂ My Products ਖੋਲ੍ਹੋ, All/Published/Draft ਫਿਲਟਰ ਵਰਤੋ ਅਤੇ ਕਿਸੇ ਉਤਪਾਦ \'ਤੇ ਟੈਪ ਕਰਕੇ Edit ਕਰੋ।',
    },
    shortVoice: {
      'en': 'Open My Products, filter by Published or Draft, tap a product, and press the Edit icon.',
      'hi': 'My Products खोलें, Published या Draft चुनें, प्रोडक्ट खोलकर ऊपर Edit बटन दबाएँ।',
      'mr': 'My Products उघडून Published किंवा Draft निवडा आणि Edit दाबा.',
      'gu': 'My Products ખોલી Published કે Draft પસંદ કરો અને Edit દબાવો.',
      'te': 'My Products లో ఉత్పత్తిని తెరిచి Edit నొక్కండి.',
      'ta': 'My Products-இல் பொருளைத் திறந்து Edit அழுத்தவும்.',
      'pa': 'My Products ਖੋਲ੍ਹ ਕੇ ਉਤਪਾਦ ਚੁਣੋ ਅਤੇ Edit ਦਬਾਓ।',
    },
    steps: {
      'en': [
        'Open My Products from Home.',
        'Tap All, Published, or Draft filter chips.',
        'Tap any product card to open Product Details.',
        'Tap Edit to update details, price, or images, then Save.',
      ],
      'hi': [
        'Home से My Products खोलें।',
        'All, Published या Draft चिप्स से फ़िल्टर करें।',
        'किसी प्रोडक्ट पर टैप करें।',
        'Edit आइकन दबाकर बदलाव करें और Save करें।',
      ],
      'mr': [
        'Home वरून My Products उघडा.',
        'फिल्टर निवडा आणि उत्पादनावर टॅप करा.',
        'Edit करून Save दाबा.',
      ],
      'gu': [
        'Home પરથી My Products ખોલો.',
        'ફિલ્ટર પસંદ કરો અને ઉત્પાદન પર ટેપ કરો.',
        'Edit કરીને Save દબાવો.',
      ],
      'te': [
        'My Products తెరిచి ఉత్పత్తిని ఎంచుకుని Edit చేసి Save నొక్కండి.',
      ],
      'ta': [
        'My Products திறந்து பொருளைத் தேர்ந்தெடுத்து Edit செய்து Save செய்யவும்.',
      ],
      'pa': [
        'My Products ਖੋਲ੍ਹੋ, ਉਤਪਾਦ ਚੁਣੋ ਅਤੇ Edit ਕਰਕੇ Save ਕਰੋ।',
      ],
    },
    targetRoute: AppRoutes.myProducts,
    controls: ['My Products', 'All / Published / Draft', 'Edit'],
    highlightActionId: 'my_products',
    keywords: [
      'my products',
      'edit product',
      'draft',
      'published',
      'delete product',
      'update price',
      'change details',
      'मेरे प्रोडक्ट',
      'एडिट',
      'ड्राफ्ट',
      'माझी उत्पादने',
      'મારા ઉત્પાદનો',
    ],
    relatedIds: ['seller_add_product', 'seller_share_product'],
  ),

  // 4. AI Price Suggestion & Publishing
  HelpFAQModel(
    id: 'seller_price_assistant',
    roleScope: HelpRoleScope.seller,
    topic: 'Product Publishing',
    question: {
      'en': 'How do I get an AI price suggestion and publish my product?',
      'hi': 'मैं AI से सही कीमत की सलाह कैसे लूँ और प्रोडक्ट publish कैसे करूँ?',
      'mr': 'मी AI कडून किमतीचा सल्ला कसा घेऊ आणि उत्पादन कसे publish करू?',
      'gu': 'હું AI પાસેથી કિંમતની સલાહ કેવી રીતે લઉં અને ઉત્પાદન કેવી રીતે publish કરું?',
      'te': 'AI ధర సూచన ఎలా పొందాలి మరియు ఉత్పత్తిని ఎలా publish చేయాలి?',
      'ta': 'AI விலை ஆலோசனையைப் பெற்று பொருளை publish செய்வது எப்படி?',
      'pa': 'ਮੈਂ AI ਤੋਂ ਕੀਮਤ ਦੀ ਸਲਾਹ ਕਿਵੇਂ ਲਵਾਂ ਅਤੇ ਉਤਪਾਦ publish ਕਿਵੇਂ ਕਰਾਂ?',
    },
    answer: {
      'en':
          'On the Set Price screen (Step 4), enter your expected price and tap Check Price to open the AI Price Assistant. Review the suggested market range, choose your price, and tap Publish Product on the Ready to Publish screen.',
      'hi':
          'Set Price स्क्रीन (Step 4) पर अपनी अपेक्षित कीमत लिखें और Check Price दबाकर AI Price Assistant खोलें। बाज़ार भाव देखकर कीमत चुनें, फिर Ready to Publish पर Publish Product दबाएँ।',
      'mr':
          'Set Price वर अपेक्षित किंमत टाका आणि Check Price दाबून AI Price Assistant पहा. त्यानंतर Ready to Publish वर Publish Product दाबा.',
      'gu':
          'Set Price પર અપેક્ષિત કિંમત લખી Check Price દબાવો. AI Price Assistant માં ભાવ જોઈને Ready to Publish પર Publish Product દબાવો.',
      'te':
          'Set Price స్క్రీన్‌పై ధర నమోదు చేసి Check Price నొక్కండి. AI Price Assistant చూసిన తర్వాత Ready to Publish లో Publish Product నొక్కండి.',
      'ta':
          'Set Price திரையில் விலையை உள்ளிட்டு Check Price தட்டவும். பின்னர் Ready to Publish-இல் Publish Product தட்டவும்.',
      'pa':
          'Set Price \'ਤੇ ਕੀਮਤ ਭਰ ਕੇ Check Price ਦਬਾਓ। ਫਿਰ Ready to Publish \'ਤੇ Publish Product ਦਬਾਓ।',
    },
    shortVoice: {
      'en': 'Enter your expected price on Set Price, tap Check Price for AI Price Assistant, then publish on Ready to Publish.',
      'hi': 'Set Price पर कीमत लिखकर Check Price दबाएँ, बाज़ार भाव देखें और Publish Product पर टैप करें।',
      'mr': 'Set Price वर किंमत टाकून Check Price दाबा आणि नंतर Publish Product वर टॅप करा.',
      'gu': 'Set Price પર કિંમત લખી Check Price દબાવો અને પછી Publish Product પર ટેપ કરો.',
      'te': 'Set Price లో Check Price నొక్కి ఆపై Publish Product నొక్కండి.',
      'ta': 'Set Price-இல் Check Price தட்டி பின்னர் Publish Product அழுத்தவும்.',
      'pa': 'Set Price \'ਤੇ Check Price ਦਬਾਓ ਅਤੇ ਫਿਰ Publish Product ਦਬਾਓ।',
    },
    steps: {
      'en': [
        'Enter your expected price on Set Price.',
        'Tap Check Price to open AI Price Assistant.',
        'Compare your price with the market range.',
        'Continue to Ready to Publish and tap Publish Product.',
      ],
      'hi': [
        'Set Price पर अपनी अपेक्षित कीमत लिखें।',
        'Check Price दबाकर AI Price Assistant खोलें।',
        'बाज़ार के भाव से तुलना करके कीमत चुनें।',
        'Ready to Publish पर Publish Product दबाएँ।',
      ],
      'mr': [
        'Set Price वर किंमत टाका आणि Check Price दाबा.',
        'Ready to Publish वर Publish Product दाबा.',
      ],
      'gu': [
        'Set Price પર કિંમત લખી Check Price દબાવો.',
        'Ready to Publish પર Publish Product દબાવો.',
      ],
      'te': ['Set Price లో Check Price నొక్కి Publish Product నొక్కండి.'],
      'ta': ['Set Price-இல் Check Price தட்டி Publish Product அழுத்தவும்.'],
      'pa': ['Set Price \'ਤੇ Check Price ਦਬਾ ਕੇ Publish Product ਦਬਾਓ।'],
    },
    targetRoute: AppRoutes.setPrice,
    controls: ['Check Price', 'Publish Product', 'Save as Draft'],
    keywords: [
      'price',
      'pricing',
      'ai price',
      'publish',
      'craft story',
      'quantity',
      'कीमत',
      'भाव',
      'पब्लिश',
      'कहानी',
      'मात्रा',
    ],
    relatedIds: ['seller_add_product', 'seller_edit_manage_products'],
  ),

  // 5. Marketplace Hub & Export (CSV / Excel / Amazon / Flipkart / Meesho)
  HelpFAQModel(
    id: 'seller_marketplace_export',
    roleScope: HelpRoleScope.seller,
    topic: 'Marketplace',
    question: {
      'en': 'How do I export products to CSV/Excel or prepare for Amazon, Flipkart, or Meesho?',
      'hi': 'मैं प्रोडक्ट को CSV/Excel में export कैसे करूँ या Amazon, Flipkart, Meesho के लिए कैसे तैयार करूँ?',
      'mr': 'मी उत्पादने CSV/Excel मध्ये export कशी करू किंवा Amazon, Flipkart साठी कशी तयार करू?',
      'gu': 'હું ઉત્પાદનો CSV/Excel માં export કેવી રીતે કરું અથવા Amazon, Flipkart માટે કેવી રીતે તૈયાર કરું?',
      'te': 'ఉత్పత్తులను CSV/Excel లోకి export చేయడం లేదా Amazon, Flipkart కోసం సిద్ధం చేయడం ఎలా?',
      'ta': 'பொருட்களை CSV/Excel ஆக export செய்வது அல்லது Amazon, Flipkart-க்குத் தயாரிப்பது எப்படி?',
      'pa': 'ਮੈਂ ਉਤਪਾਦ CSV/Excel ਵਿੱਚ export ਕਿਵੇਂ ਕਰਾਂ ਜਾਂ Amazon, Flipkart ਲਈ ਕਿਵੇਂ ਤਿਆਰ ਕਰਾਂ?',
    },
    answer: {
      'en':
          'Open the Marketplace Hub tab. Use Import & Export to export your full catalog as CSV or Excel, use Marketplace Prep to select products and prepare AI listings for Amazon, Flipkart, Meesho, or Etsy, and check Recent Exports to view or share previous files.',
      'hi':
          'Marketplace Hub टैब खोलें। Import & Export से पूरा कैटलॉग CSV या Excel में export करें, Marketplace Prep से Amazon, Flipkart या Meesho के लिए प्रोडक्ट चुनकर तैयार करें, और Recent Exports में पिछली फ़ाइलें देखें या शेयर करें।',
      'mr':
          'Marketplace Hub उघडा. Import & Export मधून CSV/Excel डाउनलोड करा, Marketplace Prep मधून Amazon/Flipkart साठी तयार करा आणि Recent Exports पहा.',
      'gu':
          'Marketplace Hub ખોલો. Import & Export માંથી CSV/Excel એક્સપોર્ટ કરો, Marketplace Prep માંથી Amazon/Flipkart માટે તૈયાર કરો અને Recent Exports જુઓ.',
      'te':
          'Marketplace Hub తెరిచి Import & Export నుండి CSV/Excel export చేయండి, Marketplace Prep లో Amazon/Flipkart కోసం సిద్ధం చేసి Recent Exports లో చూడండి.',
      'ta':
          'Marketplace Hub திறந்து Import & Export-இல் CSV/Excel export செய்யலாம், Marketplace Prep-இல் Amazon/Flipkart பட்டியல் தயாரிக்கலாம்.',
      'pa':
          'Marketplace Hub ਖੋਲ੍ਹੋ, Import & Export ਤੋਂ CSV/Excel ਐਕਸਪੋਰਟ ਕਰੋ, Marketplace Prep ਤੋਂ Amazon/Flipkart ਲਈ ਤਿਆਰ ਕਰੋ ਅਤੇ Recent Exports ਵੇਖੋ।',
    },
    shortVoice: {
      'en': 'Open Marketplace Hub. Use Import & Export for CSV or Excel, Marketplace Prep for Amazon or Flipkart, and Recent Exports for past files.',
      'hi': 'Marketplace Hub खोलें। CSV या Excel के लिए Import & Export, Amazon/Flipkart के लिए Marketplace Prep और पुरानी फ़ाइलों के लिए Recent Exports देखें।',
      'mr': 'Marketplace Hub मध्ये Import & Export, Marketplace Prep आणि Recent Exports वापरा.',
      'gu': 'Marketplace Hub માં Import & Export, Marketplace Prep અને Recent Exports વાપરો.',
      'te': 'Marketplace Hub లో Import & Export మరియు Marketplace Prep ఉపయోగించండి.',
      'ta': 'Marketplace Hub-இல் Import & Export மற்றும் Marketplace Prep பயன்படுத்தவும்.',
      'pa': 'Marketplace Hub ਵਿੱਚ Import & Export ਅਤੇ Marketplace Prep ਵਰਤੋ।',
    },
    steps: {
      'en': [
        'Tap Marketplace Hub in the bottom navigation.',
        'Tab 1 (Import & Export): Export catalog as CSV or Excel.',
        'Tab 2 (Marketplace Prep): Pick a marketplace, select products, tap Prepare with AI, then Export.',
        'Tab 3 (Recent Exports): View or share past exported files.',
      ],
      'hi': [
        'नीचे Marketplace Hub टैब दबाएँ।',
        'Import & Export से CSV या Excel फ़ाइल बनाएँ।',
        'Marketplace Prep से मार्केटप्लेस चुनकर प्रोडक्ट सेलेक्ट करें।',
        'Recent Exports से पुरानी एक्सपोर्ट फ़ाइलें शेयर करें।',
      ],
      'mr': [
        'खाली Marketplace Hub टॅब निवडा.',
        'Import & Export किंवा Marketplace Prep वापरा.',
        'Recent Exports मध्ये जुन्या फाईल्स पहा.',
      ],
      'gu': [
        'નીચે Marketplace Hub ટેબ પસંદ કરો.',
        'Import & Export અથવા Marketplace Prep વાપરો.',
        'Recent Exports માં જૂની ફાઇલો જુઓ.',
      ],
      'te': [
        'Marketplace Hub లో Import & Export లేదా Marketplace Prep తెరిచి ఎక్స్‌పోర్ట్ చేయండి.',
      ],
      'ta': [
        'Marketplace Hub-இல் Import & Export அல்லது Marketplace Prep-ஐத் திறக்கவும்.',
      ],
      'pa': [
        'Marketplace Hub ਵਿੱਚ Import & Export ਜਾਂ Marketplace Prep ਵਰਤੋ।',
      ],
    },
    targetRoute: AppRoutes.marketplaceHub,
    controls: ['Marketplace Hub', 'Import & Export', 'Marketplace Prep', 'Recent Exports'],
    highlightActionId: 'marketplace_hub',
    keywords: [
      'export',
      'csv',
      'excel',
      'xlsx',
      'amazon',
      'flipkart',
      'meesho',
      'etsy',
      'marketplace',
      'recent export',
      'एक्सपोर्ट',
      'मार्केटप्लेस',
      'अमेज़न',
      'फ्लिपकार्ट',
    ],
    relatedIds: ['seller_share_product', 'seller_edit_manage_products'],
  ),

  // 6. Share Everywhere & Marketing Message
  HelpFAQModel(
    id: 'seller_share_product',
    roleScope: HelpRoleScope.seller,
    topic: 'Sharing and Marketing',
    question: {
      'en': 'How do I share my product or generate a WhatsApp marketing message?',
      'hi': 'मैं अपना प्रोडक्ट WhatsApp पर कैसे शेयर करूँ और मार्केटिंग मैसेज कैसे बनाऊँ?',
      'mr': 'मी माझे उत्पादन WhatsApp वर कसे शेअर करू आणि मार्केटिंग मेसेज कसा बनवू?',
      'gu': 'હું મારું ઉત્પાદન WhatsApp પર કેવી રીતે શેર કરું અને માર્કેટિંગ મેસેજ કેવી રીતે બનાવું?',
      'te': 'నా ఉత్పత్తిని WhatsApp లో ఎలా షేర్ చేయాలి మరియు మార్కెటింగ్ మెసేజ్ ఎలా రూపొందించాలి?',
      'ta': 'எனது பொருளை WhatsApp-இல் பகிர்ந்து சந்தைப்படுத்தல் செய்தி உருவாக்குவது எப்படி?',
      'pa': 'ਮੈਂ ਆਪਣਾ ਉਤਪਾਦ WhatsApp \'ਤੇ ਕਿਵੇਂ ਸ਼ੇਅਰ ਕਰਾਂ ਅਤੇ ਮਾਰਕੀਟਿੰਗ ਸੁਨੇਹਾ ਕਿਵੇਂ ਬਣਾਵਾਂ?',
    },
    answer: {
      'en':
          'Open My Products, tap a product to open Product Details, and tap Share Everywhere. Choose English or Hindi, generate the marketing message, and copy or share it directly to WhatsApp or Facebook.',
      'hi':
          'My Products में कोई प्रोडक्ट खोलें और Share Everywhere दबाएँ। वहाँ English या Hindi चुनकर मार्केटिंग मैसेज बनाएँ और WhatsApp, Facebook या Copy बटन से शेयर करें।',
      'mr':
          'My Products मधून उत्पादन उघडा आणि Share Everywhere दाबा. English किंवा Hindi निवडून मेसेज बनवा आणि WhatsApp वर शेअर करा.',
      'gu':
          'My Products માંથી ઉત્પાદન ખોલી Share Everywhere દબાવો. English કે Hindi પસંદ કરી મેસેજ બનાવો અને WhatsApp પર શેર કરો.',
      'te':
          'My Products లో ఉత్పత్తిని తెరిచి Share Everywhere నొక్కండి. మెసేజ్ రూపొందించి WhatsApp లో షేర్ చేయండి.',
      'ta':
          'My Products-இல் பொருளைத் திறந்து Share Everywhere தட்டி செய்தியை உருவாக்கி WhatsApp-இல் பகிரவும்.',
      'pa':
          'My Products ਵਿੱਚ ਉਤਪਾਦ ਖੋਲ੍ਹ ਕੇ Share Everywhere ਦਬਾਓ, ਸੁਨੇਹਾ ਬਣਾਓ ਅਤੇ WhatsApp \'ਤੇ ਸ਼ੇਅਰ ਕਰੋ।',
    },
    shortVoice: {
      'en': 'Open a product in My Products and tap Share Everywhere to generate and share a WhatsApp message.',
      'hi': 'My Products में प्रोडक्ट खोलकर Share Everywhere दबाएँ और WhatsApp पर शेयर करें।',
      'mr': 'उत्पादन उघडून Share Everywhere दाबा आणि WhatsApp वर शेअर करा.',
      'gu': 'ઉત્પાદન ખોલી Share Everywhere દબાવો અને WhatsApp પર શેર કરો.',
      'te': 'ఉత్పత్తిని తెరిచి Share Everywhere ద్వారా WhatsApp లో షేర్ చేయండి.',
      'ta': 'பொருளைத் திறந்து Share Everywhere மூலம் WhatsApp-இல் பகிரவும்.',
      'pa': 'ਉਤਪਾਦ ਖੋਲ੍ਹ ਕੇ Share Everywhere ਦਬਾਓ ਅਤੇ WhatsApp \'ਤੇ ਸ਼ੇਅਰ ਕਰੋ।',
    },
    steps: {
      'en': [
        'Open My Products and tap a product.',
        'Tap Share Everywhere.',
        'Choose English or Hindi and tap Generate Message.',
        'Tap WhatsApp, Facebook, or Copy.',
      ],
      'hi': [
        'My Products से कोई प्रोडक्ट खोलें।',
        'Share Everywhere पर टैप करें।',
        'English या Hindi चुनकर मैसेज बनाएँ।',
        'WhatsApp या Copy पर टैप करें।',
      ],
      'mr': ['My Products -> उत्पादन -> Share Everywhere -> WhatsApp.'],
      'gu': ['My Products -> ઉત્પાદન -> Share Everywhere -> WhatsApp.'],
      'te': ['My Products -> ఉత్పత్తి -> Share Everywhere -> WhatsApp.'],
      'ta': ['My Products -> பொருள் -> Share Everywhere -> WhatsApp.'],
      'pa': ['My Products -> ਉਤਪਾਦ -> Share Everywhere -> WhatsApp.'],
    },
    targetRoute: AppRoutes.myProducts,
    controls: ['Share Everywhere', 'WhatsApp', 'Copy'],
    keywords: [
      'share',
      'whatsapp',
      'marketing',
      'facebook',
      'share everywhere',
      'शेयर',
      'व्हाट्सएप',
      'मैसेज',
    ],
    relatedIds: ['seller_marketplace_export', 'seller_edit_manage_products'],
  ),

  // 7. Government Schemes, Exhibitions & Bulk Opportunities
  HelpFAQModel(
    id: 'seller_schemes_opportunities',
    roleScope: HelpRoleScope.seller,
    topic: 'Schemes and Opportunities',
    question: {
      'en': 'Where can I find government schemes, exhibitions, and bulk opportunities?',
      'hi': 'सरकारी योजनाएँ, प्रदर्शनियाँ और थोक ऑर्डर (Bulk Opportunities) कहाँ दिखेंगे?',
      'mr': 'सरकारी योजना, प्रदर्शने आणि मोठ्या ऑर्डरच्या संधी कुठे दिसतील?',
      'gu': 'સરકારી યોજનાઓ, પ્રદર્શનો અને બલ્ક ઓર્ડરની તકો ક્યાં જોવા મળશે?',
      'te': 'ప్రభుత్వ పథకాలు, ప్రదర్శనలు మరియు బల్క్ ఆర్డర్ అవకాశాలు ఎక్కడ చూడాలి?',
      'ta': 'அரசு திட்டங்கள், கண்காட்சிகள் மற்றும் மொத்த ஆர்டர் வாய்ப்புகளை எங்கே பார்ப்பது?',
      'pa': 'ਸਰਕਾਰੀ ਸਕੀਮਾਂ, ਪ੍ਰਦਰਸ਼ਨੀਆਂ ਅਤੇ ਬਲਕ ਮੌਕੇ ਕਿੱਥੇ ਦਿਸਣਗੇ?',
    },
    answer: {
      'en':
          'Tap the Schemes tab in the bottom navigation to view Government Schemes and Exhibitions (tap Listen on any card to hear details). For Bulk Opportunities, scroll down on Seller Home and open Opportunities to Accept or Reject buyer requirements.',
      'hi':
          'नीचे Schemes टैब में सरकारी योजनाएँ और प्रदर्शनियाँ दिखेंगी (सुनने के लिए कार्ड पर स्पीकर बटन दबाएँ)। थोक ऑर्डर के लिए Home पेज पर Opportunities खोलकर Accept या Reject करें।',
      'mr':
          'खाली Schemes टॅबमध्ये सरकारी योजना आणि प्रदर्शने पहा. मोठ्या ऑर्डरसाठी Home वर Opportunities उघडून Accept किंवा Reject करा.',
      'gu':
          'નીચે Schemes ટેબમાં સરકારી યોજનાઓ અને પ્રદર્શનો જુઓ. બલ્ક ઓર્ડર માટે Home પર Opportunities ખોલી Accept કે Reject કરો.',
      'te':
          'క్రింద Schemes ట్యాబ్‌లో పథకాలు మరియు ప్రదర్శనలు చూడండి. బల్క్ ఆర్డర్ల కోసం Home లో Opportunities తెరిచి Accept లేదా Reject చేయండి.',
      'ta':
          'கீழே Schemes தாவலில் திட்டங்கள் மற்றும் கண்காட்சிகளைப் பார்க்கலாம். Home-இல் Opportunities திறந்து Accept அல்லது Reject செய்யலாம்.',
      'pa':
          'ਹੇਠਾਂ Schemes ਟੈਬ ਵਿੱਚ ਸਕੀਮਾਂ ਅਤੇ ਪ੍ਰਦਰਸ਼ਨੀਆਂ ਵੇਖੋ। ਬਲਕ ਆਰਡਰ ਲਈ Home \'ਤੇ Opportunities ਖੋਲ੍ਹ ਕੇ Accept ਜਾਂ Reject ਕਰੋ।',
    },
    shortVoice: {
      'en': 'Open the Schemes tab for government schemes and exhibitions, and open Opportunities on Home for bulk orders.',
      'hi': 'योजनाओं और प्रदर्शनियों के लिए Schemes टैब खोलें, और थोक ऑर्डर के लिए Home पर Opportunities दबाएँ।',
      'mr': 'योजना आणि प्रदर्शनांसाठी Schemes टॅब उघडा आणि मोठ्या ऑर्डरसाठी Opportunities पहा.',
      'gu': 'યોજનાઓ અને પ્રદર્શનો માટે Schemes ટેબ ખોલો અને બલ્ક ઓર્ડર માટે Opportunities જુઓ.',
      'te': 'పథకాల కోసం Schemes ట్యాబ్ మరియు బల్క్ ఆర్డర్ల కోసం Opportunities తెరవండి.',
      'ta': 'திட்டங்களுக்கு Schemes தாவலையும் மொத்த ஆர்டர்களுக்கு Opportunities-ஐயும் திறக்கவும்.',
      'pa': 'ਸਕੀਮਾਂ ਲਈ Schemes ਟੈਬ ਅਤੇ ਬਲਕ ਆਰਡਰਾਂ ਲਈ Opportunities ਖੋਲ੍ਹੋ।',
    },
    steps: {
      'en': [
        'Tap the Schemes tab for Government Schemes and Exhibitions.',
        'Tap the speaker button on a card to listen.',
        'On Home, tap Bulk Opportunities to view, Accept, or Reject requests.',
      ],
      'hi': [
        'नीचे Schemes टैब खोलें।',
        'कार्ड सुनने के लिए स्पीकर आइकन दबाएँ।',
        'Home पर Bulk Opportunities खोलकर Accept या Reject करें।',
      ],
      'mr': ['Schemes टॅब किंवा Home वरील Opportunities उघडा.'],
      'gu': ['Schemes ટેબ અથવા Home પર Opportunities ખોલો.'],
      'te': ['Schemes ట్యాబ్ లేదా Home లో Opportunities తెరవండి.'],
      'ta': ['Schemes தாவல் அல்லது Home-இல் Opportunities திறக்கவும்.'],
      'pa': ['Schemes ਟੈਬ ਜਾਂ Home \'ਤੇ Opportunities ਖੋਲ੍ਹੋ।'],
    },
    targetRoute: AppRoutes.schemesEvents,
    controls: ['Schemes Tab', 'Listen / Speaker', 'Opportunities', 'Accept / Reject'],
    keywords: [
      'scheme',
      'exhibition',
      'government',
      'listen',
      'bulk',
      'opportunity',
      'opportunities',
      'accept',
      'reject',
      'योजना',
      'प्रदर्शनी',
      'थोक',
    ],
    relatedIds: ['seller_profile_language'],
  ),

  // 8. Profile, Story & Language Settings
  HelpFAQModel(
    id: 'seller_profile_language',
    roleScope: HelpRoleScope.both,
    topic: 'Profile',
    question: {
      'en': 'How do I edit my profile, update photo, or change App / AI Voice language?',
      'hi': 'मैं अपनी प्रोफ़ाइल, फ़ोटो, ऐप की भाषा या AI वॉयस भाषा कैसे बदलूँ?',
      'mr': 'मी माझी प्रोफाइल, फोटो किंवा भाषा कशी बदलू?',
      'gu': 'હું મારી પ્રોફાઇલ, ફોટો અથવા ભાષા કેવી રીતે બદલું?',
      'te': 'నా ప్రొఫైల్, ఫోటో లేదా భాషను ఎలా మార్చాలి?',
      'ta': 'எனது சுயவிவரம், புகைப்படம் அல்லது மொழியை எப்படி மாற்றுவது?',
      'pa': 'ਮੈਂ ਆਪਣੀ ਪ੍ਰੋਫਾਈਲ, ਫੋਟੋ ਜਾਂ ਭਾਸ਼ਾ ਕਿਵੇਂ ਬਦਲਾਂ?',
    },
    answer: {
      'en':
          'Open the Profile tab to update your craft story or tap Edit Profile to change name, photo, craft, and bio. To change App Display Language or AI Voice Language independently, tap the language badge at the top of Home, Login, or Profile.',
      'hi':
          'प्रोफ़ाइल और फ़ोटो बदलने के लिए Profile टैब में Edit Profile खोलें। ऐप की भाषा और AI वॉयस भाषा अलग-अलग बदलने के लिए ऊपर दिए भाषा बटन (Language) पर टैप करें।',
      'mr':
          'Profile टॅबमध्ये Edit Profile उघडून माहिती आणि फोटो बदला. भाषा बदलण्यासाठी वरच्या भाषा बटणावर टॅप करा.',
      'gu':
          'Profile ટેબમાં Edit Profile ખોલી વિગતો અને ફોટો બદલો. ભાષા બદલવા માટે ઉપરના ભાષા બટન પર ટેપ કરો.',
      'te':
          'Profile ట్యాబ్‌లో Edit Profile ద్వారా వివరాలు మార్చండి. భాష మార్చడానికి పై భాష బటన్‌ను నొక్కండి.',
      'ta':
          'Profile தாவலில் Edit Profile மூலம் விவரங்களை மாற்றலாம். மொழியை மாற்ற மேலே உள்ள மொழி பொத்தானைத் தட்டவும்.',
      'pa':
          'Profile ਟੈਬ ਵਿੱਚ Edit Profile ਖੋਲ੍ਹੋ। ਭਾਸ਼ਾ ਬਦਲਣ ਲਈ ਉੱਪਰ ਦਿੱਤੇ ਭਾਸ਼ਾ ਬਟਨ \'ਤੇ ਟੈਪ ਕਰੋ।',
    },
    shortVoice: {
      'en': 'Open Profile and tap Edit Profile to update details, or tap the language button at the top to switch App or AI Voice language.',
      'hi': 'प्रोफ़ाइल बदलने के लिए Edit Profile खोलें, और भाषा बदलने के लिए ऊपर भाषा बटन दबाएँ।',
      'mr': 'माहिती बदलण्यासाठी Edit Profile आणि भाषेसाठी वरचे भाषा बटण वापरा.',
      'gu': 'વિગતો માટે Edit Profile અને ભાષા માટે ઉપરનું ભાષા બટન વાપરો.',
      'te': 'వివరాల కోసం Edit Profile మరియు భాష కోసం పై భాష బటన్ నొక్కండి.',
      'ta': 'விவரங்களுக்கு Edit Profile மற்றும் மொழிக்கு மேலே உள்ள மொழி பொத்தானைத் தட்டவும்.',
      'pa': 'ਵੇਰਵਿਆਂ ਲਈ Edit Profile ਅਤੇ ਭਾਸ਼ਾ ਲਈ ਉੱਪਰ ਭਾਸ਼ਾ ਬਟਨ ਦਬਾਓ।',
    },
    steps: {
      'en': [
        'Open the Profile tab.',
        'Tap Edit Profile to update name, avatar photo, craft, and bio.',
        'Tap the Language switcher pill to set App Display Language and AI Voice Language.',
      ],
      'hi': [
        'Profile टैब खोलें।',
        'नाम, फ़ोटो और विवरण बदलने के लिए Edit Profile दबाएँ।',
        'भाषा बदलने के लिए ऊपर Language बटन दबाएँ।',
      ],
      'mr': ['Profile टॅब -> Edit Profile किंवा वरचे भाषा बटण.'],
      'gu': ['Profile ટેબ -> Edit Profile અથવા ઉપરનું ભાષા બટન.'],
      'te': ['Profile ట్యాబ్ -> Edit Profile లేదా పై భాష బటన్.'],
      'ta': ['Profile தாவல் -> Edit Profile அல்லது மேலே உள்ள மொழி பொத்தான்.'],
      'pa': ['Profile ਟੈਬ -> Edit Profile ਜਾਂ ਉੱਪਰ ਭਾਸ਼ਾ ਬਟਨ।'],
    },
    targetRoute: AppRoutes.editProfile,
    controls: ['Profile Tab', 'Edit Profile', 'Language Selector'],
    keywords: [
      'profile',
      'edit profile',
      'avatar',
      'photo',
      'language',
      'voice language',
      'hindi',
      'gujarati',
      'marathi',
      'प्रोफ़ाइल',
      'प्रोफाइल',
      'भाषा',
    ],
    relatedIds: ['seller_schemes_opportunities'],
  ),
];
