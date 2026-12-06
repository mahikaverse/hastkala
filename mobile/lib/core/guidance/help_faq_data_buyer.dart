import '../../app/router.dart';
import 'help_faq_model.dart';

/// Predefined Buyer & B2B FAQs verified against actual HastKala screens.
const List<HelpFAQModel> buyerHelpFaqs = [
  // 1. Search, Explore & Compare Products
  HelpFAQModel(
    id: 'buyer_explore_compare',
    roleScope: HelpRoleScope.buyer,
    topic: 'Explore & Compare',
    question: {
      'en': 'How do I search, explore, and compare products?',
      'hi': 'मैं प्रोडक्ट कैसे खोजूँ, फ़िल्टर करूँ और उनकी तुलना (Compare) कैसे करूँ?',
      'mr': 'मी उत्पादने कशी शोधू, फिल्टर करू आणि तुलना कशी करू?',
      'gu': 'હું ઉત્પાદનો કેવી રીતે શોધું, ફિલ્ટર કરું અને સરખામણી કેવી રીતે કરું?',
      'te': 'నేను ఉత్పత్తులను ఎలా శోధించాలి, ఫిల్టర్ చేయాలి మరియు పోల్చాలి?',
      'ta': 'பொருட்களைத் தேடுவது, வடிகட்டுவது மற்றும் ஒப்பிடுவது எப்படி?',
      'pa': 'ਮੈਂ ਉਤਪਾਦ ਕਿਵੇਂ ਖੋਜਾਂ, ਫਿਲਟਰ ਕਰਾਂ ਅਤੇ ਤੁਲਨਾ ਕਿਵੇਂ ਕਰਾਂ?',
    },
    answer: {
      'en':
          'Open the Explore tab in the bottom navigation. Use the search bar and filters for category, craft type, and price range. Open any product to view details or use Compare to compare products side by side.',
      'hi':
          'नीचे Explore टैब खोलें। ऊपर सर्च बार और फ़िल्टर से श्रेणी, शिल्प और कीमत के अनुसार प्रोडक्ट खोजें। किसी प्रोडक्ट को खोलकर देखें या Compare से तुलना करें।',
      'mr':
          'खाली Explore टॅब उघडा. सर्च बार आणि फिल्टर वापरा किंवा Compare स्क्रीनवर उत्पादनांची तुलना करा.',
      'gu':
          'નીચે Explore ટેબ ખોલો. સર્ચ બાર અને ફિલ્ટરથી શોધો અથવા Compare વડે ઉત્પાદનોની સરખામણી કરો.',
      'te':
          'క్రింద Explore ట్యాబ్ తెరిచి శోధించండి మరియు ఫిల్టర్ చేయండి, లేదా Compare లో పోల్చండి.',
      'ta':
          'கீழே Explore தாவலைத் திறந்து தேடவும் வடிகட்டவும் செய்யலாம், அல்லது Compare மூலம் ஒப்பிடலாம்.',
      'pa':
          'ਹੇਠਾਂ Explore ਟੈਬ ਖੋਲ੍ਹੋ। ਖੋਜ ਅਤੇ ਫਿਲਟਰ ਵਰਤੋ ਜਾਂ Compare ਨਾਲ ਤੁਲਨਾ ਕਰੋ।',
    },
    shortVoice: {
      'en': 'Open the Explore tab to search and filter products, or open Compare to compare items side by side.',
      'hi': 'प्रोडक्ट खोजने और फ़िल्टर करने के लिए Explore टैब खोलें, और तुलना करने के लिए Compare का उपयोग करें।',
      'mr': 'उत्पादने शोधण्यासाठी Explore टॅब आणि तुलनेसाठी Compare वापरा.',
      'gu': 'ઉત્પાદનો શોધવા Explore ટેબ અને સરખામણી માટે Compare વાપરો.',
      'te': 'ఉత్పత్తులను శోధించడానికి Explore మరియు పోల్చడానికి Compare ఉపయోగించండి.',
      'ta': 'தேட Explore தாவலையும் ஒப்பிட Compare-ஐயும் பயன்படுத்தவும்.',
      'pa': 'ਖੋਜਣ ਲਈ Explore ਟੈਬ ਅਤੇ ਤੁਲਨਾ ਲਈ Compare ਵਰਤੋ।',
    },
    steps: {
      'en': [
        'Tap Explore in the bottom navigation.',
        'Search by keyword or filter by category, craft type, and price.',
        'Tap a product to open Product Details or Compare.',
      ],
      'hi': [
        'नीचे Explore टैब खोलें।',
        'सर्च और फ़िल्टर से प्रोडक्ट चुनें।',
        'प्रोडक्ट खोलें या Compare करें।',
      ],
      'mr': ['Explore टॅब -> सर्च/फिल्टर -> उत्पादन किंवा Compare.'],
      'gu': ['Explore ટેબ -> સર્ચ/ફિલ્ટર -> ઉત્પાદન અથવા Compare.'],
      'te': ['Explore ట్యాబ్ -> శోధన/ఫిల్టర్ -> Compare.'],
      'ta': ['Explore தாவல் -> தேடல்/வடிகட்டி -> Compare.'],
      'pa': ['Explore ਟੈਬ -> ਖੋਜ/ਫਿਲਟਰ -> Compare।'],
    },
    targetRoute: AppRoutes.b2bHome,
    controls: ['Explore Tab', 'Search', 'Filter', 'Compare'],
    keywords: [
      'search',
      'explore',
      'filter',
      'compare',
      'find product',
      'खोज',
      'तुलना',
      'फ़िल्टर',
    ],
    relatedIds: ['buyer_regional_artisans', 'buyer_post_requirement'],
  ),

  // 2. Explore Artisans & Regional Artisans
  HelpFAQModel(
    id: 'buyer_regional_artisans',
    roleScope: HelpRoleScope.buyer,
    topic: 'Artisan Discovery',
    question: {
      'en': 'How do I explore artisans, find regional artisans, or save an artisan?',
      'hi': 'मैं कारीगरों को कैसे खोजूँ, अपने क्षेत्र के कारीगर कैसे देखूँ या उन्हें सेव कैसे करूँ?',
      'mr': 'मी कारागीर कसे शोधू, स्थानिक कारागीर कसे पाहू किंवा सेव्ह कसे करू?',
      'gu': 'હું કારીગરો કેવી રીતે શોધું, પ્રાદેશિક કારીગરો કેવી રીતે જોઉં અથવા સાચવું?',
      'te': 'కళాకారులను ఎలా చూడాలి, ప్రాంతీయ కళాకారులను ఎలా కనుగొనాలి లేదా సేవ్ చేయాలి?',
      'ta': 'கலைஞர்களைத் தேடுவது, பிராந்திய கலைஞர்களைக் கண்டறிவது அல்லது சேமிப்பது எப்படி?',
      'pa': 'ਮੈਂ ਕਾਰੀਗਰ ਕਿਵੇਂ ਲੱਭਾਂ, ਖੇਤਰੀ ਕਾਰੀਗਰ ਕਿਵੇਂ ਵੇਖਾਂ ਜਾਂ ਸੇਵ ਕਰਾਂ?',
    },
    answer: {
      'en':
          'On the Buyer Home tab, scroll to Top Artisans or Regional Artisans to browse by region. Tap any artisan to view their profile, products, save/bookmark them, or send a bulk enquiry. Saved artisans appear under Activity → Saved Artisans.',
      'hi':
          'Home टैब पर Top Artisans या Regional Artisans सेक्शन देखें। किसी भी कारीगर की प्रोफ़ाइल खोलकर आप उन्हें सेव कर सकते हैं या उनसे संपर्क कर सकते हैं। सेव किए गए कारीगर Activity में दिखेंगे।',
      'mr':
          'Home वर Top Artisans किंवा Regional Artisans पहा. प्रोफाइल उघडून कारागीर सेव्ह करा; सेव्ह केलेले कारागीर Activity मध्ये दिसतात.',
      'gu':
          'Home પર Top Artisans અથવા Regional Artisans જુઓ. પ્રોફાઇલ ખોલીને સાચવો; સાચવેલા કારીગરો Activity માં દેખાય છે.',
      'te':
          'Home లో Top Artisans లేదా Regional Artisans చూడండి. ప్రొఫైల్‌లో సేవ్ చేసిన కళాకారులు Activity లో కనిపిస్తారు.',
      'ta':
          'Home-இல் Top Artisans அல்லது Regional Artisans-ஐப் பார்த்து கலைஞரைச் சேமிக்கலாம்; Activity-இல் பார்க்கலாம்.',
      'pa':
          'Home \'ਤੇ Top Artisans ਜਾਂ Regional Artisans ਵੇਖੋ। ਸੇਵ ਕੀਤੇ ਕਾਰੀਗਰ Activity ਵਿੱਚ ਦਿਸਦੇ ਹਨ।',
    },
    shortVoice: {
      'en': 'Browse Top Artisans and Regional Artisans on Home, tap a profile to save or contact them, and view saved artisans in Activity.',
      'hi': 'Home पर Top या Regional Artisans देखें, प्रोफ़ाइल खोलकर सेव करें, और Activity में अपने सेव किए कारीगर देखें।',
      'mr': 'Home वर कारागीर पहा, सेव्ह करा आणि Activity मध्ये पहा.',
      'gu': 'Home પર કારીગરો જુઓ, સાચવો અને Activity માં જુઓ.',
      'te': 'Home లో కళాకారులను చూసి సేవ్ చేసి Activity లో చూడండి.',
      'ta': 'Home-இல் கலைஞர்களைப் பார்த்துச் சேமித்து Activity-இல் பார்க்கவும்.',
      'pa': 'Home \'ਤੇ ਕਾਰੀਗਰ ਵੇਖੋ, ਸੇਵ ਕਰੋ ਅਤੇ Activity ਵਿੱਚ ਵੇਖੋ।',
    },
    steps: {
      'en': [
        'Open Home tab and scroll to Regional Artisans or Top Artisans.',
        'Tap an artisan to open their Artisan Profile.',
        'Save the artisan or send an enquiry.',
        'View saved artisans in Activity.',
      ],
      'hi': [
        'Home टैब में Regional या Top Artisans देखें।',
        'कारीगर की प्रोफ़ाइल खोलें।',
        'सेव करें या संपर्क करें।',
        'सेव किए गए कारीगर Activity में देखें।',
      ],
      'mr': ['Home -> Regional Artisans -> Artisan Profile -> Save.'],
      'gu': ['Home -> Regional Artisans -> Artisan Profile -> Save.'],
      'te': ['Home -> Regional Artisans -> Artisan Profile -> Save.'],
      'ta': ['Home -> Regional Artisans -> Artisan Profile -> Save.'],
      'pa': ['Home -> Regional Artisans -> Artisan Profile -> Save।'],
    },
    targetRoute: AppRoutes.b2bHome,
    controls: ['Regional Artisans', 'Artisan Profile', 'Save', 'Activity Tab'],
    keywords: [
      'artisan',
      'regional',
      'saved artisan',
      'save artisan',
      'location',
      'कारीगर',
      'क्षेत्र',
      'सेव',
    ],
    relatedIds: ['buyer_post_requirement', 'buyer_enquiries_orders'],
  ),

  // 3. Post Bulk Requirement & AI Artisan Matches
  HelpFAQModel(
    id: 'buyer_post_requirement',
    roleScope: HelpRoleScope.buyer,
    topic: 'Bulk Requirements',
    question: {
      'en': 'How do I post a bulk requirement and find AI-matched artisans?',
      'hi': 'मैं थोक ज़रूरत (Bulk Requirement) कैसे पोस्ट करूँ और AI से कारीगर मैच कैसे देखूँ?',
      'mr': 'मी मोठ्या ऑर्डरची गरज कशी पोस्ट करू आणि AI कारागीर मॅच कसे पाहू?',
      'gu': 'હું બલ્ક જરૂરિયાત કેવી રીતે પોસ્ટ કરું અને AI કારીગર મેચ કેવી રીતે જોઉં?',
      'te': 'బల్క్ అవసరాన్ని ఎలా పోస్ట్ చేయాలి మరియు AI ద్వారా కళాకారులను ఎలా కనుగొనాలి?',
      'ta': 'மொத்த தேவையைப் பதிவிட்டு AI கலைஞர் பொருத்தங்களைப் பார்ப்பது எப்படி?',
      'pa': 'ਮੈਂ ਬਲਕ ਲੋੜ ਕਿਵੇਂ ਪੋਸਟ ਕਰਾਂ ਅਤੇ AI ਕਾਰੀਗਰ ਮੈਚ ਕਿਵੇਂ ਵੇਖਾਂ?',
    },
    answer: {
      'en':
          'Tap the center + (Post Requirement) button on the bottom navigation. Fill in product title, category, quantity, budget, location, and deadline, then submit. HastKala opens AI Artisan Matches where you can view profiles or tap Enquire.',
      'hi':
          'नीचे बीच में दिए + (Post Requirement) बटन पर टैप करें। प्रोडक्ट का नाम, श्रेणी, मात्रा, बजट, शहर और अंतिम तिथि भरकर सबमिट करें। इसके बाद AI Artisan Matches खुलेंगे जहाँ से आप Enquire भेज सकते हैं।',
      'mr':
          'खाली मधले + बटण दाबा. तपशील, प्रमाण, बजेट आणि मुदत भरून सबमिट करा. पुढे AI Artisan Matches दिसतील.',
      'gu':
          'નીચે વચ્ચેનું + બટન દબાવો. વિગતો, જથ્થો, બજેટ અને સમયમર્યાદા ભરી સબમિટ કરો, પછી AI Artisan Matches દેખાશે.',
      'te':
          'క్రింద మధ్యలో ఉన్న + బటన్ నొక్కి వివరాలు, పరిమాణం, బడ్జెట్ నమోదు చేసి సబ్మిట్ చేయండి. AI Artisan Matches కనిపిస్తాయి.',
      'ta':
          'கீழே நடுவில் உள்ள + பொத்தானைத் தட்டி விவரங்கள் மற்றும் அளவைச் சமர்ப்பிக்கவும். AI Artisan Matches தோன்றும்.',
      'pa':
          'ਹੇਠਾਂ ਵਿਚਕਾਰ + ਬਟਨ ਦਬਾਓ। ਵੇਰਵੇ, ਮਾਤਰਾ, ਬਜਟ ਅਤੇ ਮਿਤੀ ਭਰ ਕੇ ਸਬਮਿਟ ਕਰੋ, ਫਿਰ AI Artisan Matches ਦਿਸਣਗੇ।',
    },
    shortVoice: {
      'en': 'Tap the center plus button, fill in your requirement details, and submit to view AI-matched artisans and send enquiries.',
      'hi': 'नीचे बीच में प्लस बटन दबाएँ, अपनी ज़रूरत की जानकारी भरें और सबमिट करके AI कारीगर मैच देखें।',
      'mr': 'मधले प्लस बटण दाबून गरज पोस्ट करा आणि AI कारागीर मॅच पहा.',
      'gu': 'વચ્ચેનું પ્લસ બટન દબાવી જરૂરિયાત પોસ્ટ કરો અને AI કારીગર મેચ જુઓ.',
      'te': 'మధ్యలో ప్లస్ బటన్ నొక్కి వివరాలు సబ్మిట్ చేసి AI మ్యాచ్‌లు చూడండి.',
      'ta': 'நடுவில் உள்ள பிளஸ் பொத்தானைத் தட்டி விவரங்களைச் சமர்ப்பித்து AI பொருத்தங்களைப் பார்க்கவும்.',
      'pa': 'ਵਿਚਕਾਰਲਾ ਪਲੱਸ ਬਟਨ ਦਬਾ ਕੇ ਲੋੜ ਪੋਸਟ ਕਰੋ ਅਤੇ AI ਮੈਚ ਵੇਖੋ।',
    },
    steps: {
      'en': [
        'Tap the center + Post Requirement button.',
        'Enter title, category, quantity, budget, delivery location, and deadline.',
        'Submit to open AI Artisan Matches.',
        'Tap Enquire on any matched artisan to contact them.',
      ],
      'hi': [
        'नीचे बीच में + Post Requirement दबाएँ।',
        'शीर्षक, श्रेणी, मात्रा, बजट, शहर और अंतिम तिथि भरें।',
        'सबमिट करने पर AI Artisan Matches दिखेंगे।',
        'संपर्क करने के लिए Enquire पर टैप करें।',
      ],
      'mr': ['+ बटण -> फॉर्म भरा -> सबमिट -> AI Matches -> Enquire.'],
      'gu': ['+ બટન -> ફોર્મ ભરો -> સબમિટ -> AI Matches -> Enquire.'],
      'te': ['+ బటన్ -> ఫారమ్ -> సబ్మిట్ -> AI Matches -> Enquire.'],
      'ta': ['+ பொத்தான் -> படிவம் -> சமர்ப்பி -> AI Matches -> Enquire.'],
      'pa': ['+ ਬਟਨ -> ਫਾਰਮ ਭਰੋ -> ਸਬਮਿਟ -> AI Matches -> Enquire।'],
    },
    targetRoute: AppRoutes.b2bHome,
    controls: ['+ Post Requirement', 'Submit', 'AI Artisan Matches', 'Enquire'],
    keywords: [
      'bulk',
      'requirement',
      'post requirement',
      'ai match',
      'matched artisan',
      'contact artisan',
      'enquiry',
      'थोक',
      'ज़रूरत',
      'पोस्ट',
      'मैच',
    ],
    relatedIds: ['buyer_enquiries_orders', 'buyer_regional_artisans'],
  ),

  // 4. Enquiries & B2B Orders
  HelpFAQModel(
    id: 'buyer_enquiries_orders',
    roleScope: HelpRoleScope.buyer,
    topic: 'Enquiries & Orders',
    question: {
      'en': 'Where can I see my enquiries, B2B orders, and order tracking?',
      'hi': 'मैं अपनी पूछताछ (Enquiries), B2B ऑर्डर और ऑर्डर ट्रैकिंग कहाँ देखूँ?',
      'mr': 'मी माझ्या चौकश्या, B2B ऑर्डर आणि ऑर्डर ट्रॅकिंग कुठे पाहू?',
      'gu': 'હું મારી પૂછપરછ, B2B ઓર્ડર અને ઓર્ડર ટ્રેકિંગ ક્યાં જોઉં?',
      'te': 'నా విచారణలు, B2B ఆర్డర్లు మరియు ఆర్డర్ ట్రాకింగ్ ఎక్కడ చూడాలి?',
      'ta': 'எனது விசாரணைகள், B2B ஆர்டர்கள் மற்றும் ஆர்டர் கண்காணிப்பை எங்கே பார்ப்பது?',
      'pa': 'ਮੈਂ ਆਪਣੀਆਂ ਪੁੱਛਗਿੱਛਾਂ, B2B ਆਰਡਰ ਅਤੇ ਆਰਡਰ ਟ੍ਰੈਕਿੰਗ ਕਿੱਥੇ ਵੇਖਾਂ?',
    },
    answer: {
      'en':
          'Tap the Activity tab on the bottom navigation. From My Activity, switch between Orders & Reviews, Requirements, Enquiries, B2B Orders, and Saved Artisans.',
      'hi':
          'नीचे Activity टैब खोलें। वहाँ आप अपने ऑर्डर, ट्रैकिंग, Requirements, Enquiries, B2B Orders और Saved Artisans सब देख सकते हैं।',
      'mr':
          'खाली Activity टॅब उघडा. तेथे Orders, Requirements, Enquiries, B2B Orders आणि Saved Artisans दिसतील.',
      'gu':
          'નીચે Activity ટેબ ખોલો. ત્યાં Orders, Requirements, Enquiries, B2B Orders અને Saved Artisans દેખાશે.',
      'te':
          'క్రింద Activity ట్యాబ్ తెరిచి Orders, Requirements, Enquiries మరియు Saved Artisans చూడండి.',
      'ta':
          'கீழே Activity தாவலைத் திறந்து Orders, Requirements, Enquiries மற்றும் Saved Artisans-ஐப் பார்க்கலாம்.',
      'pa':
          'ਹੇਠਾਂ Activity ਟੈਬ ਖੋਲ੍ਹੋ। ਉੱਥੇ Orders, Requirements, Enquiries ਅਤੇ Saved Artisans ਦਿਸਦੇ ਹਨ।',
    },
    shortVoice: {
      'en': 'Tap the Activity tab in the bottom navigation to see your orders, enquiries, requirements, and saved artisans.',
      'hi': 'अपने ऑर्डर, पूछताछ, ज़रूरतें और सेव किए कारीगर देखने के लिए नीचे Activity टैब दबाएँ।',
      'mr': 'ऑर्डर आणि चौकश्या पाहण्यासाठी खाली Activity टॅब दाबा.',
      'gu': 'ઓર્ડર અને પૂછપરછ જોવા માટે નીચે Activity ટેબ દબાવો.',
      'te': 'మీ ఆర్డర్లు మరియు విచారణలు చూడటానికి క్రింద Activity ట్యాబ్ నొక్కండి.',
      'ta': 'உங்கள் ஆர்டர்கள் மற்றும் விசாரணைகளைப் பார்க்க Activity தாவலைத் தட்டவும்.',
      'pa': 'ਆਪਣੇ ਆਰਡਰ ਅਤੇ ਪੁੱਛਗਿੱਛਾਂ ਵੇਖਣ ਲਈ ਹੇਠਾਂ Activity ਟੈਬ ਦਬਾਓ।',
    },
    steps: {
      'en': [
        'Tap the Activity tab in the bottom navigation.',
        'Select Orders & Reviews, Enquiries, B2B Orders, or Saved Artisans.',
      ],
      'hi': [
        'नीचे Activity टैब खोलें।',
        'ऊपर दिए टैब्स से Orders, Enquiries या Saved Artisans चुनें।',
      ],
      'mr': ['Activity टॅब उघडून Orders किंवा Enquiries निवडा.'],
      'gu': ['Activity ટેબ ખોલી Orders અથવા Enquiries પસંદ કરો.'],
      'te': ['Activity ట్యాబ్ లో Orders లేదా Enquiries ఎంచుకోండి.'],
      'ta': ['Activity தாவலில் Orders அல்லது Enquiries-ஐத் தேர்ந்தெடுக்கவும்.'],
      'pa': ['Activity ਟੈਬ ਵਿੱਚ Orders ਜਾਂ Enquiries ਚੁਣੋ।'],
    },
    targetRoute: AppRoutes.orderTracking,
    controls: ['Activity Tab', 'Orders & Reviews', 'Enquiries', 'B2B Orders'],
    keywords: [
      'enquiry',
      'enquiries',
      'order',
      'orders',
      'track',
      'tracking',
      'activity',
      'ऑर्डर',
      'ट्रैक',
      'पूछताछ',
    ],
    relatedIds: ['buyer_cart_checkout', 'buyer_post_requirement'],
  ),

  // 5. Cart & Checkout
  HelpFAQModel(
    id: 'buyer_cart_checkout',
    roleScope: HelpRoleScope.buyer,
    topic: 'Cart & Checkout',
    question: {
      'en': 'How do I use the cart and proceed to checkout?',
      'hi': 'मैं कार्ट का उपयोग कैसे करूँ और ऑर्डर (Checkout) कैसे करूँ?',
      'mr': 'मी कार्ट कसे वापरू आणि चेकआउट कसे करू?',
      'gu': 'હું કાર્ટ કેવી રીતે વાપરું અને ચેકઆઉટ કેવી રીતે કરું?',
      'te': 'నేను కార్ట్‌ను ఎలా ఉపయోగించాలి మరియు చెక్‌అవుట్ ఎలా చేయాలి?',
      'ta': 'கார்ட்டைப் பயன்படுத்தி செக்அவுட் செய்வது எப்படி?',
      'pa': 'ਮੈਂ ਕਾਰਟ ਕਿਵੇਂ ਵਰਤਾਂ ਅਤੇ ਚੈੱਕਆਉਟ ਕਿਵੇਂ ਕਰਾਂ?',
    },
    answer: {
      'en':
          'Tap Add to Cart or Buy Now on a Product Details page, then open the Cart tab. Review your items and shipping, tap Checkout, confirm your delivery address, choose a payment method option, and tap Place Order.',
      'hi':
          'किसी प्रोडक्ट पेज पर Add to Cart या Buy Now दबाएँ, फिर Cart टैब खोलें। सामान और पता जाँचकर Checkout दबाएँ, पेमेंट का तरीका चुनें और Place Order पर टैप करें।',
      'mr':
          'उत्पादनावर Add to Cart दाबा, Cart टॅब उघडा, Checkout वर टॅप करा, पत्ता व पेमेंट पर्याय तपासून Place Order दाबा.',
      'gu':
          'ઉત્પાદન પર Add to Cart દબાવો, Cart ટેબ ખોલો, Checkout પર ટેપ કરો, સરનામું અને ચુકવણીની રીત પસંદ કરી Place Order દબાવો.',
      'te':
          'ఉత్పత్తిపై Add to Cart నొక్కి, Cart ట్యాబ్‌లో Checkout నొక్కి, చిరునామా మరియు చెల్లింపు పద్ధతి ఎంచుకుని Place Order నొక్కండి.',
      'ta':
          'பொருளில் Add to Cart தட்டி, Cart தாவலில் Checkout செய்து முகவரி மற்றும் கட்டண முறையைத் தேர்ந்தெடுத்து Place Order அழுத்தவும்.',
      'pa':
          'ਉਤਪਾਦ \'ਤੇ Add to Cart ਦਬਾਓ, Cart ਟੈਬ ਵਿੱਚ Checkout ਦਬਾਓ, ਪਤਾ ਅਤੇ ਭੁਗਤਾਨ ਤਰੀਕਾ ਚੁਣ ਕੇ Place Order ਦਬਾਓ।',
    },
    shortVoice: {
      'en': 'Open the Cart tab, review your items, tap Checkout, confirm delivery address and payment method, then tap Place Order.',
      'hi': 'Cart टैब खोलें, सामान जाँचकर Checkout दबाएँ, पता व पेमेंट विकल्प चुनकर Place Order पर टैप करें।',
      'mr': 'Cart उघडून Checkout दाबा आणि Place Order वर टॅप करा.',
      'gu': 'Cart ખોલી Checkout દબાવો અને Place Order પર ટેપ કરો.',
      'te': 'Cart తెరిచి Checkout నొక్కి Place Order నొక్కండి.',
      'ta': 'Cart திறந்து Checkout தட்டி Place Order அழுத்தவும்.',
      'pa': 'Cart ਖੋਲ੍ਹ ਕੇ Checkout ਦਬਾਓ ਅਤੇ Place Order ਦਬਾਓ।',
    },
    steps: {
      'en': [
        'Add products to Cart from Product Details.',
        'Open the Cart tab and tap Checkout.',
        'Verify or edit your delivery address.',
        'Select payment method and tap Place Order.',
      ],
      'hi': [
        'प्रोडक्ट से Add to Cart दबाएँ।',
        'Cart टैब खोलकर Checkout दबाएँ।',
        'डिलीवरी पता जाँचें।',
        'भुगतान विकल्प चुनकर Place Order दबाएँ।',
      ],
      'mr': ['Cart -> Checkout -> पत्ता -> Place Order.'],
      'gu': ['Cart -> Checkout -> સરનામું -> Place Order.'],
      'te': ['Cart -> Checkout -> చిరునామా -> Place Order.'],
      'ta': ['Cart -> Checkout -> முகவரி -> Place Order.'],
      'pa': ['Cart -> Checkout -> ਪਤਾ -> Place Order।'],
    },
    targetRoute: AppRoutes.checkout,
    controls: ['Cart Tab', 'Checkout', 'Edit Address', 'Place Order'],
    keywords: [
      'cart',
      'checkout',
      'buy',
      'payment',
      'address',
      'place order',
      'कार्ट',
      'चेकआउट',
      'खरीद',
    ],
    relatedIds: ['buyer_enquiries_orders', 'buyer_explore_compare'],
  ),
];
