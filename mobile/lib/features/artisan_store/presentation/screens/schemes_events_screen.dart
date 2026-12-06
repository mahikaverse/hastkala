import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../app/router.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/guidance/guidance.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/localization/language_provider.dart';
import '../../../../core/services/tts_service.dart';

class SchemesEventsScreen extends StatefulWidget {
  final int initialTab;
  const SchemesEventsScreen({super.key, this.initialTab = 0});

  @override
  State<SchemesEventsScreen> createState() => _SchemesEventsScreenState();
}

class _SchemesEventsScreenState extends State<SchemesEventsScreen> {
  late int _selectedTab = widget.initialTab;

  // Exhibition carousel
  final PageController _exhibitionPageController = PageController();
  int _exhibitionPage = 0;
  Timer? _exhibitionTimer;

  // Schemes carousel
  final PageController _schemePageController = PageController();
  int _schemePage = 0;
  Timer? _schemeTimer;

  // AI Read-Aloud (TTS)
  final TtsService _ttsService = TtsService();
  String? _speakingCardId;

  static const _exhibitionImages = [
    'assets/exibitions-img.png',
    'assets/exibitions2-img.png',
  ];

  static const _schemeImages = [
    'assets/government1-img.png',
    'assets/government2-img.png',
    'assets/government3-img.png',
  ];

  @override
  void initState() {
    super.initState();
    _ttsService.initialize();
    _ttsService.onStateChanged = () {
      if (mounted && _ttsService.isIdle && _speakingCardId != null) {
        setState(() => _speakingCardId = null);
      }
    };
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _startExhibitionTimer();
      _startSchemeTimer();
    });
  }

  @override
  void dispose() {
    _ttsService.stop();
    _exhibitionTimer?.cancel();
    _schemeTimer?.cancel();
    _exhibitionPageController.dispose();
    _schemePageController.dispose();
    super.dispose();
  }

  Future<void> _toggleReadCard(String cardId, Map<String, String> localizedSpeech) async {
    if (_speakingCardId == cardId) {
      await _ttsService.stop();
      if (mounted) setState(() => _speakingCardId = null);
      return;
    }
    final lang = LanguageProvider.of(context);
    final voiceLang = lang.aiVoiceLangCode;
    final spokenText = localizedSpeech[voiceLang] ?? localizedSpeech['en'] ?? '';
    setState(() => _speakingCardId = cardId);
    await _ttsService.speak(spokenText, language: voiceLang);
  }

  void _startExhibitionTimer() {
    _exhibitionTimer?.cancel();
    _exhibitionTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      if (!mounted || !_exhibitionPageController.hasClients) return;
      final total = _exhibitionImages.length;
      final next = (_exhibitionPage + 1) % total;
      _exhibitionPageController.animateToPage(
        next,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
      );
    });
  }

  void _startSchemeTimer() {
    _schemeTimer?.cancel();
    _schemeTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      if (!mounted || !_schemePageController.hasClients) return;
      final total = _schemeImages.length;
      final next = (_schemePage + 1) % total;
      _schemePageController.animateToPage(
        next,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final lang = LanguageProvider.of(context);
    return ScreenGuidanceScope(
      contextData: ScreenContextData(
        route: AppRoutes.schemesEvents,
        screenId: 'schemes_events',
        title: lang.t('schemesAndEvents'),
        purpose: 'Browse government schemes and craft exhibitions with read-aloud support.',
        currentStep: _selectedTab == 0 ? 'Government Schemes' : 'Exhibitions',
      ),
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.brown,
          foregroundColor: AppColors.cream,
          title: Text(
            lang.t('schemesAndEvents'),
            style: AppTextStyles.titleMedium.copyWith(color: AppColors.cream),
          ),
          centerTitle: true,
        ),
        body: Column(
          children: [
            _buildTabBar(),
            Expanded(
              child: _selectedTab == 0
                  ? _buildSchemesTab()
                  : _buildExhibitionsTab(),
            ),
          ],
        ),
      ),
    );
  }

  // ── Tab bar ─────────────────────────────────────────────────────────────

  Widget _buildTabBar() {
    return Container(
      margin: const EdgeInsets.fromLTRB(AppDimensions.lg, AppDimensions.md, AppDimensions.lg, 0),
      decoration: BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Row(
        children: [
          Expanded(child: _buildTab(
            label: LanguageProvider.of(context).t('governmentSchemes'),
            isSelected: _selectedTab == 0,
            onTap: () => setState(() => _selectedTab = 0),
          )),
          Expanded(child: _buildTab(
            label: LanguageProvider.of(context).t('exhibitions'),
            isSelected: _selectedTab == 1,
            onTap: () => setState(() => _selectedTab = 1),
          )),
        ],
      ),
    );
  }

  Widget _buildTab({
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.terracotta : Colors.transparent,
          borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: AppTextStyles.bodyMedium.copyWith(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: isSelected ? Colors.white : AppColors.charcoal,
          ),
        ),
      ),
    );
  }

  Future<void> _openPortalUrl(String url) async {
    final uri = Uri.parse(url);
    try {
      final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!launched && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not open $url')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not open $url')),
        );
      }
    }
  }

  // ── Schemes tab ─────────────────────────────────────────────────────────

  Widget _buildSchemesTab() {
    final schemes = [
      {
        'icon': Icons.handyman_rounded,
        'color': AppColors.oliveGreen,
        'title': 'PM Vishwakarma Yojana',
        'subtitle': 'Collateral-free credit, skill training & ₹15,000 toolkit for traditional artisans',
        'benefit': 'Toolkit ₹15,000 + Loan up to ₹3 Lakh at 5% interest + Digital incentives',
        'status': 'Applications Open',
        'url': 'https://pmvishwakarma.gov.in/',
        'speech': {
          'en': 'PM Vishwakarma Yojana. Collateral-free credit, skill training and 15,000 rupees toolkit for traditional artisans. Loan up to 3 lakh rupees at 5 percent interest.',
          'hi': 'पीएम विश्वकर्मा योजना। पारंपरिक कारीगरों के लिए बिना गारंटी का ऋण, कौशल प्रशिक्षण और पंद्रह हजार रुपये का टूलकिट। पांच प्रतिशत ब्याज पर तीन लाख रुपये तक का लोन उपलब्ध है।',
          'mr': 'पीएम विश्वकर्मा योजना. पारंपारिक कारागिरांसाठी विनातारण कर्ज, कौशल्य प्रशिक्षण आणि पंधरा हजार रुपयांचा टूलकिट. पाच टक्के व्याजाने तीन लाख रुपयांपर्यंत कर्ज मिळते.',
          'gu': 'પીએમ વિશ્વકર્મા યોજના. પરંપરાગત કારીગરો માટે ગેરંટી વિનાની લોન, કૌશલ્ય તાલીમ અને પંદર હજાર રૂપિયાની ટૂલકીટ. પાંચ ટકા વ્યાજે ત્રણ લાખ રૂપિયા સુધીની લોન મળે છે.',
        },
      },
      {
        'icon': Icons.store_rounded,
        'color': AppColors.terracotta,
        'title': 'PMEGP (KVIC Micro Enterprise)',
        'subtitle': 'Credit-linked subsidy for setting up new craft/manufacturing units',
        'benefit': '15%–35% capital subsidy on project cost up to ₹50 Lakh',
        'status': 'Always Available',
        'url': 'https://www.kviconline.gov.in/pmegpeportal/',
        'speech': {
          'en': 'PMEGP KVIC Micro Enterprise. Credit-linked subsidy of 15 to 35 percent on project cost up to 50 lakh rupees for setting up new craft units.',
          'hi': 'पीएमईजीपी योजना। नया शिल्प या निर्माण व्यवसाय शुरू करने के लिए पचास लाख रुपये तक की परियोजना पर पंद्रह से पैंतीस प्रतिशत तक की सरकारी सब्सिडी मिलती है।',
          'mr': 'पीएमईजीपी योजना. नवीन हस्तकला किंवा उत्पादन व्यवसाय सुरू करण्यासाठी पन्नास लाख रुपयांपर्यंतच्या प्रकल्पावर पंधरा ते पस्तीस टक्के सबसिडी मिळते.',
          'gu': 'પીએમઈજીપી યોજના. નવો હસ્તકલા અથવા ઉત્પાદન વ્યવસાય શરૂ કરવા માટે પચાસ લાખ રૂપિયા સુધીના પ્રોજેક્ટ પર પંદર થી પાંત્રીસ ટકા સબસિડી મળે છે.',
        },
      },
      {
        'icon': Icons.account_balance_rounded,
        'color': AppColors.brown,
        'title': 'Pradhan Mantri MUDRA Yojana',
        'subtitle': 'Shishu, Kishore & Tarun collateral-free business loans for artisans',
        'benefit': 'Loans from ₹50,000 up to ₹20 Lakh for working capital & equipment',
        'status': 'Applications Open',
        'url': 'https://www.mudra.org.in/',
        'speech': {
          'en': 'Pradhan Mantri MUDRA Yojana. Collateral-free business loans from 50,000 rupees up to 20 lakh rupees for working capital and equipment.',
          'hi': 'प्रधानमंत्री मुद्रा योजना। कारीगरों और छोटे व्यापारियों को कार्यशील पूंजी और उपकरणों के लिए पचास हजार से बीस लाख रुपये तक का बिना गारंटी लोन मिलता है।',
          'mr': 'पंतप्रधान मुद्रा योजना. कारागीर आणि लघु उद्योजकांना खेळते भांडवल व उपकरणांसाठी पन्नास हजार ते वीस लाख रुपयांपर्यंत विनातारण कर्ज मिळते.',
          'gu': 'પ્રધાનમંત્રી મુદ્રા યોજના. કારીગરો અને નાના વેપારીઓને કાર્યશીલ મૂડી અને સાધનો માટે પચાસ હજાર થી વીસ લાખ રૂપિયા સુધીની ગેરંટી વિનાની લોન મળે છે.',
        },
      },
      {
        'icon': Icons.public_rounded,
        'color': AppColors.mustardGold,
        'title': 'GI Tag Assistance (IP India)',
        'subtitle': 'Geographical Indication registration & legal protection for regional crafts',
        'benefit': 'Legal brand protection & higher export value for authentic crafts',
        'status': 'Active Portal',
        'url': 'https://ipindia.gov.in/',
        'speech': {
          'en': 'GI Tag Assistance by IP India. Geographical Indication registration provides legal protection and higher value for regional crafts.',
          'hi': 'जीआई टैग सहायता योजना। क्षेत्रीय हस्तशिल्प के लिए भौगोलिक संकेत पंजीकरण से कानूनी सुरक्षा और उत्पादों को बेहतर कीमत मिलती है।',
          'mr': 'जीआय टॅग सहाय्य योजना. प्रादेशिक हस्तकलेसाठी भौगोलिक मानांकन नोंदणीमुळे कायदेशीर संरक्षण आणि उत्पादनांना चांगली किंमत मिळते.',
          'gu': 'જીઆઈ ટેગ સહાય યોજના. પ્રાદેશિક હસ્તકલા માટે ભૌગોલિક સંકેત નોંધણીથી કાયદેસર રક્ષણ અને ઉત્પાદનોને ઊંચી કિંમત મળે છે.',
        },
      },
      {
        'icon': Icons.palette_rounded,
        'color': AppColors.terracotta,
        'title': 'National Handicrafts Development Programme (NHDP)',
        'subtitle': 'DC Handicrafts scheme for artisan Pehchan cards, design & marketing',
        'benefit': 'Artisan ID Card + Exhibition TA/DA + Design workshops & raw material support',
        'status': 'Applications Open',
        'url': 'https://handicrafts.nic.in/',
        'speech': {
          'en': 'National Handicrafts Development Programme. Provides Artisan Pehchan ID cards, exhibition travel support, design workshops and raw material assistance.',
          'hi': 'राष्ट्रीय हस्तशिल्प विकास कार्यक्रम। इसके अंतर्गत कारीगर पहचान कार्ड, प्रदर्शनी यात्रा भत्ता, डिज़ाइन कार्यशाला और कच्चे माल की सहायता मिलती है।',
          'mr': 'राष्ट्रीय हस्तकला विकास कार्यक्रम. याअंतर्गत कारागीर ओळखपत्र, प्रदर्शन प्रवास भत्ता, डिझाइन कार्यशाळा आणि कच्च्या मालाची मदत मिळते.',
          'gu': 'રાષ્ટ્રીય હસ્તકલા વિકાસ કાર્યક્રમ. આ અંતર્ગત કારીગર ઓળખકાર્ડ, પ્રદર્શન મુસાફરી ભથ્થું, ડિઝાઇન વર્કશોપ અને કાચા માલની સહાય મળે છે.',
        },
      },
      {
        'icon': Icons.badge_rounded,
        'color': AppColors.oliveGreen,
        'title': 'Udyam Registration (MSME)',
        'subtitle': 'Free government MSME registration for priority lending & subsidies',
        'benefit': 'Zero-fee Udyam certificate + govt tender preference + bank loan benefits',
        'status': 'Always Available',
        'url': 'https://udyamregistration.gov.in/',
        'speech': {
          'en': 'Udyam Registration MSME. Free government registration giving Udyam certificate, priority bank loans, and government tender preference.',
          'hi': 'उद्यम पंजीकरण एमएसएमई। यह निःशुल्क सरकारी पंजीकरण है जिससे उद्यम प्रमाणपत्र, आसान बैंक लोन और सरकारी टेंडर में प्राथमिकता मिलती है।',
          'mr': 'उद्यम नोंदणी एमएसएमई. ही मोफत सरकारी नोंदणी असून यातून उद्यम प्रमाणपत्र, सुलभ बँक कर्ज आणि सरकारी निविदांमध्ये प्राधान्य मिळते.',
          'gu': 'ઉદ્યમ નોંધણી એમએસએમઈ. આ નિઃશુલ્ક સરકારી નોંધણી છે જેનાથી ઉદ્યમ પ્રમાણપત્ર, સરળ બેંક લોન અને સરકારી ટેન્ડરમાં પ્રાથમિકતા મળે છે.',
        },
      },
      {
        'icon': Icons.school_rounded,
        'color': AppColors.brown,
        'title': 'SAMARTH Textile Skill Scheme',
        'subtitle': 'Ministry of Textiles skill development for weavers & handloom artisans',
        'benefit': 'Free NSQF-certified training + placement & enterprise linkage',
        'status': 'Applications Open',
        'url': 'https://samarth-textiles.gov.in/',
        'speech': {
          'en': 'SAMARTH Textile Skill Scheme by Ministry of Textiles. Free certified skill training and enterprise linkage for weavers and handloom artisans.',
          'hi': 'समर्थ वस्त्र कौशल योजना। कपड़ा मंत्रालय की इस योजना में बुनकरों और हथकरघा कारीगरों को निःशुल्क प्रमाणित प्रशिक्षण और रोजगार सहायता मिलती है।',
          'mr': 'समर्थ वस्त्रोद्योग कौशल्य योजना. वस्त्रोद्योग मंत्रालयाच्या या योजनेत विणकर आणि हातमाग कारागिरांना मोफत प्रमाणित प्रशिक्षण मिळते.',
          'gu': 'સમર્થ ટેક્સટાઇલ કૌશલ્ય યોજના. કાપડ મંત્રાલયની આ યોજનામાં વણકરો અને હાથશાળ કારીગરોને મફત પ્રમાણિત તાલીમ મળે છે.',
        },
      },
      {
        'icon': Icons.shopping_bag_rounded,
        'color': AppColors.mustardGold,
        'title': 'National Handloom Development Programme',
        'subtitle': 'Financial support for looms, yarn subsidy & marketing expos',
        'benefit': 'Up to 90% subsidy on modernized looms & raw material transport',
        'status': 'Active Portal',
        'url': 'https://handlooms.nic.in/',
        'speech': {
          'en': 'National Handloom Development Programme. Offers up to 90 percent subsidy on modernized looms, yarn subsidy and marketing expos.',
          'hi': 'राष्ट्रीय हथकरघा विकास कार्यक्रम। आधुनिक करघे पर नब्बे प्रतिशत तक सब्सिडी, धागा सहायता और मार्केटिंग एक्सपो में भाग लेने का अवसर मिलता है।',
          'mr': 'राष्ट्रीय हातमाग विकास कार्यक्रम. आधुनिक मागांवर नव्वद टक्क्यांपर्यंत अनुदान, सूत अनुदान आणि विपणन प्रदर्शनांमध्ये संधी मिळते.',
          'gu': 'રાષ્ટ્રીય હાથશાળ વિકાસ કાર્યક્રમ. આધુનિક શાળ પર નેવું ટકા સુધીની સબસિડી, સૂતર સહાય અને માર્કેટિંગ એક્સ્પોમાં ભાગ લેવાની તક મળે છે.',
        },
      },
      {
        'icon': Icons.groups_rounded,
        'color': AppColors.oliveGreen,
        'title': 'SFURTI Cluster Development Scheme',
        'subtitle': 'Common Facility Centres (CFC) & tooling support for craft clusters',
        'benefit': 'Grant up to ₹2.5 Crore – ₹5 Crore for artisan clusters & SHGs',
        'status': 'Applications Open',
        'url': 'https://sfurti.msme.gov.in/',
        'speech': {
          'en': 'SFURTI Cluster Development Scheme. Provides grants up to 5 crore rupees for Common Facility Centres and tooling support for artisan clusters.',
          'hi': 'स्फूर्ति क्लस्टर विकास योजना। कारीगर समूहों और स्वयं सहायता समूहों के लिए कॉमन फैसिलिटी सेंटर और आधुनिक मशीनों के लिए पांच करोड़ रुपये तक का अनुदान मिलता है।',
          'mr': 'स्फूर्ती क्लस्टर विकास योजना. कारागीर गटांसाठी कॉमन फॅसिलिटी सेंटर आणि आधुनिक साधनांसाठी पाच कोटी रुपयांपर्यंत अनुदान मिळते.',
          'gu': 'સ્ફૂર્તિ ક્લસ્ટર વિકાસ યોજના. કારીગર જૂથો માટે કોમન ફેસિલિટી સેન્ટર અને આધુનિક સાધનો માટે પાંચ કરોડ રૂપિયા સુધીની ગ્રાન્ટ મળે છે.',
        },
      },
      {
        'icon': Icons.trending_up_rounded,
        'color': AppColors.terracotta,
        'title': 'Stand-Up India Scheme',
        'subtitle': 'Bank loans for women & SC/ST entrepreneurs starting greenfield units',
        'benefit': 'Composite loans between ₹10 Lakh and ₹1 Crore',
        'status': 'Always Available',
        'url': 'https://www.standupmitra.in/',
        'speech': {
          'en': 'Stand-Up India Scheme. Bank loans between 10 lakh rupees and 1 crore rupees for women and SC ST entrepreneurs starting new enterprises.',
          'hi': 'स्टैंड-अप इंडिया योजना। महिला उद्यमियों और अनुसूचित जाति या जनजाति के उद्यमियों को नया व्यवसाय शुरू करने के लिए दस लाख से एक करोड़ रुपये तक का बैंक ऋण मिलता है।',
          'mr': 'स्टँड-अप इंडिया योजना. महिला आणि अनुसूचित जाती व जमातीच्या उद्योजकांना नवीन उद्योग सुरू करण्यासाठी दहा लाख ते एक कोटी रुपयांपर्यंत कर्ज मिळते.',
          'gu': 'સ્ટેન્ડ-અપ ઇન્ડિયા યોજના. મહિલા અને અનુસૂચિત જાતિ કે જનજાતિના ઉદ્યોગસાહસિકોને નવો વ્યવસાય શરૂ કરવા દસ લાખ થી એક કરોડ રૂપિયા સુધીની લોન મળે છે.',
        },
      },
    ];

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        _buildCarousel(
          images: _schemeImages,
          controller: _schemePageController,
          currentPage: _schemePage,
          onPageChanged: (i) => setState(() => _schemePage = i),
        ),
        const SizedBox(height: AppDimensions.md),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppDimensions.lg),
          child: _buildLivePortalCard(
            title: 'Official Govt Schemes Portal (MyScheme.gov.in)',
            subtitle: 'Check live eligibility & apply directly on Government of India portal',
            url: 'https://www.myscheme.gov.in/',
          ),
        ),
        const SizedBox(height: AppDimensions.sm),
        ...schemes.map((s) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppDimensions.lg, vertical: AppDimensions.xs),
          child: _buildSchemeCard(
            icon: s['icon'] as IconData,
            color: s['color'] as Color,
            title: s['title'] as String,
            subtitle: s['subtitle'] as String,
            benefit: s['benefit'] as String,
            status: s['status'] as String,
            portalUrl: s['url'] as String,
            localizedSpeech: Map<String, String>.from(s['speech'] as Map),
          ),
        )),
        const SizedBox(height: AppDimensions.lg),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppDimensions.lg),
          child: _buildInfoBanner(),
        ),
        const SizedBox(height: AppDimensions.xxl),
      ],
    );
  }

  // ── Exhibitions tab ─────────────────────────────────────────────────────

  Widget _buildExhibitionsTab() {
    final events = [
      {
        'name': 'PM Vishwakarma Haat',
        'location': 'Dilli Haat & Regional Centres',
        'date': '12–18 September 2026',
        'description': 'Government-backed exhibition for PM Vishwakarma beneficiaries to showcase and sell handmade products directly.',
        'badge': 'Open',
        'badgeColor': AppColors.oliveGreen,
        'url': 'https://pmvishwakarma.gov.in/',
      },
      {
        'name': 'India International Trade Fair (IITF)',
        'location': 'Bharat Mandapam, Pragati Maidan, New Delhi',
        'date': '14–27 November 2026',
        'description': 'Flagship national trade fair featuring state pavilions, artisan crafts, handloom, and MSME stalls.',
        'badge': 'Upcoming',
        'badgeColor': AppColors.mustardGold,
        'url': 'https://indiatradefair.com/',
      },
      {
        'name': 'Surajkund International Crafts Mela',
        'location': 'Surajkund, Faridabad, Haryana',
        'date': '1–16 February 2027',
        'description': 'World-famous annual craft festival hosting master artisans from all Indian states and partner countries.',
        'badge': 'Annual Fair',
        'badgeColor': AppColors.terracotta,
        'url': 'https://haryanatourism.gov.in/',
      },
      {
        'name': 'Dilli Haat Craft Bazaar',
        'location': 'INA, New Delhi',
        'date': 'Year-Round Rotational Stalls',
        'description': 'DC Handicrafts rotational 15-day stall allotment for Pehchan cardholder artisans across India.',
        'badge': 'Ongoing',
        'badgeColor': AppColors.oliveGreen,
        'url': 'https://www.delhitourism.gov.in/',
      },
      {
        'name': 'Saras Aajeevika Mela',
        'location': 'Noida Haat & State Capitals',
        'date': '10–24 October 2026',
        'description': 'Ministry of Rural Development national mela for women SHGs and rural craft artisans.',
        'badge': 'Upcoming',
        'badgeColor': AppColors.mustardGold,
        'url': 'https://aajeevika.gov.in/',
      },
      {
        'name': 'Gandhi Shilp Bazaar',
        'location': 'Multiple Cities (DC Handicrafts)',
        'date': '20–29 October 2026',
        'description': 'National craft exhibition organized by Office of Development Commissioner (Handicrafts) with stall & travel support.',
        'badge': 'Registration',
        'badgeColor': AppColors.oliveGreen,
        'url': 'https://handicrafts.nic.in/',
      },
      {
        'name': 'IHGF Delhi Fair (EPCH)',
        'location': 'India Expo Centre, Greater Noida',
        'date': '16–20 October 2026',
        'description': 'Asia\'s largest B2B handicrafts, home decor, jewellery, and gifting export fair.',
        'badge': 'B2B Expo',
        'badgeColor': AppColors.brown,
        'url': 'https://www.epch.in/',
      },
      {
        'name': 'Jawahar Kala Kendra Craft Mela',
        'location': 'Jawahar Kala Kendra, Jaipur',
        'date': '3–12 December 2026',
        'description': 'Annual heritage craft fair showcasing blue pottery, block printing, brassware, and woodwork.',
        'badge': 'Upcoming',
        'badgeColor': AppColors.mustardGold,
        'url': 'https://artandculture.rajasthan.gov.in/',
      },
      {
        'name': 'National Handloom Expo',
        'location': 'Pragati Maidan & Major Metros',
        'date': '5–18 January 2027',
        'description': 'Ministry of Textiles national expo for handloom weavers, sarees, stoles, and home textiles.',
        'badge': 'Upcoming',
        'badgeColor': AppColors.mustardGold,
        'url': 'https://handlooms.nic.in/',
      },
      {
        'name': 'Kala Ghoda Arts & Crafts Festival',
        'location': 'Fort, Mumbai, Maharashtra',
        'date': '6–14 February 2027',
        'description': 'Premier urban art and handmade craft festival attracting lakhs of visitors and boutique buyers.',
        'badge': 'Annual Fair',
        'badgeColor': AppColors.terracotta,
        'url': 'https://kalaghodaassociation.com/',
      },
    ];

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        _buildCarousel(
          images: _exhibitionImages,
          controller: _exhibitionPageController,
          currentPage: _exhibitionPage,
          onPageChanged: (i) => setState(() => _exhibitionPage = i),
        ),
        const SizedBox(height: AppDimensions.md),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppDimensions.lg),
          child: _buildLivePortalCard(
            title: 'DC Handicrafts Events Portal (handicrafts.nic.in)',
            subtitle: 'View live exhibition calendar & apply for artisan stalls online',
            url: 'https://handicrafts.nic.in/',
          ),
        ),
        const SizedBox(height: AppDimensions.lg),

        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppDimensions.lg),
          child: Text(LanguageProvider.of(context).t('upcomingExhibitions'), style: AppTextStyles.headlineSmall),
        ),
        const SizedBox(height: AppDimensions.md),

        ...events.map((e) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppDimensions.lg, vertical: AppDimensions.xs),
          child: _buildEventCard(
            name: e['name'] as String,
            location: e['location'] as String,
            date: e['date'] as String,
            description: e['description'] as String,
            badge: e['badge'] as String,
            badgeColor: e['badgeColor'] as Color,
            portalUrl: e['url'] as String,
          ),
        )),

        const SizedBox(height: AppDimensions.lg),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppDimensions.lg),
          child: _buildInfoBanner(),
        ),
        const SizedBox(height: AppDimensions.xxl),
      ],
    );
  }

  Widget _buildLivePortalCard({
    required String title,
    required String subtitle,
    required String url,
  }) {
    return InkWell(
      onTap: () => _openPortalUrl(url),
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.brown,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.cream.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.public_rounded, color: AppColors.cream, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: AppColors.cream,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: AppColors.cream.withValues(alpha: 0.8),
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.open_in_new_rounded, color: AppColors.cream, size: 18),
          ],
        ),
      ),
    );
  }

  // ── Shared carousel ─────────────────────────────────────────────────────

  Widget _buildCarousel({
    required List<String> images,
    required PageController controller,
    required int currentPage,
    required ValueChanged<int> onPageChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(top: AppDimensions.md),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
        SizedBox(
          height: 220,
          child: PageView.builder(
            controller: controller,
            itemCount: images.length,
            onPageChanged: onPageChanged,
            itemBuilder: (_, i) {
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppDimensions.lg),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppDimensions.radiusLG),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.charcoal.withValues(alpha: 0.15),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppDimensions.radiusLG),
                    child: Image.asset(
                      images[i],
                      width: double.infinity,
                      height: 220,
                      fit: BoxFit.fitWidth,
                      errorBuilder: (_, __, ___) => Container(
                        width: double.infinity,
                        height: 220,
                          decoration: BoxDecoration(
                            color: AppColors.terracotta,
                            borderRadius: BorderRadius.circular(AppDimensions.radiusLG),
                          ),
                          child: Icon(
                            Icons.image_outlined,
                            size: 48,
                            color: AppColors.cream.withValues(alpha: 0.6),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: AppDimensions.md),
          // Dots
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(images.length, (i) {
              final active = i == currentPage;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                margin: const EdgeInsets.symmetric(horizontal: 4),
                width: active ? 20 : 8,
                height: 8,
                decoration: BoxDecoration(
                  color: active ? AppColors.terracotta : AppColors.border,
                  borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  // ── Scheme card ─────────────────────────────────────────────────────────

  void _openSchemeDetail({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required String benefit,
    required String status,
    required String portalUrl,
    required Map<String, String> localizedSpeech,
  }) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            backgroundColor: AppColors.brown,
            foregroundColor: AppColors.cream,
            title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
            actions: [
              IconButton(
                onPressed: () => _toggleReadCard('scheme_$title', localizedSpeech),
                icon: const Icon(Icons.volume_up_rounded),
                tooltip: 'Listen',
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(AppDimensions.lg),
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.borderLight),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(icon, size: 28, color: color),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                style: AppTextStyles.titleMedium.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.charcoal,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                                decoration: BoxDecoration(
                                  color: color.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  status,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: color,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Overview',
                      style: AppTextStyles.titleSmall.copyWith(fontWeight: FontWeight.bold, color: AppColors.brown),
                    ),
                    const SizedBox(height: 6),
                    Text(subtitle, style: AppTextStyles.bodyMedium.copyWith(color: AppColors.charcoal, height: 1.45)),
                    const SizedBox(height: 16),
                    Text(
                      'Key Benefits',
                      style: AppTextStyles.titleSmall.copyWith(fontWeight: FontWeight.bold, color: AppColors.brown),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(benefit, style: AppTextStyles.bodyMedium.copyWith(color: AppColors.charcoal)),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Documents Typically Required',
                      style: AppTextStyles.titleSmall.copyWith(fontWeight: FontWeight.bold, color: AppColors.brown),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      '• Aadhaar Card & PAN Card\n• Bank Account & IFSC Details\n• Artisan Pehchan / Udyam Certificate (if applicable)\n• Passport-size Photograph',
                      style: TextStyle(fontSize: 13, height: 1.55, color: AppColors.charcoal),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Official Portal',
                      style: AppTextStyles.titleSmall.copyWith(fontWeight: FontWeight.bold, color: AppColors.brown),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      portalUrl,
                      style: const TextStyle(fontSize: 12, color: AppColors.terracotta, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ],
          ),
          bottomNavigationBar: Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
            decoration: const BoxDecoration(
              color: AppColors.surface,
              border: Border(top: BorderSide(color: AppColors.borderLight)),
            ),
            child: SafeArea(
              top: false,
              child: SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton.icon(
                  onPressed: () => _openPortalUrl(portalUrl),
                  icon: const Icon(Icons.open_in_new_rounded),
                  label: const Text(
                    'Apply on Official Portal',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.terracotta,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSchemeCard({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required String benefit,
    required String status,
    required String portalUrl,
    required Map<String, String> localizedSpeech,
  }) {
    final cardId = 'scheme_$title';
    final isReading = _speakingCardId == cardId;

    return InkWell(
      onTap: () => _openSchemeDetail(
        icon: icon,
        color: color,
        title: title,
        subtitle: subtitle,
        benefit: benefit,
        status: status,
        portalUrl: portalUrl,
        localizedSpeech: localizedSpeech,
      ),
      borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
      child: Container(
      padding: const EdgeInsets.all(AppDimensions.lg),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
        border: Border.all(color: AppColors.borderLight),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 8, offset: const Offset(0, 2)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 22, color: color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppTextStyles.titleSmall.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 2),
                    Text(subtitle, style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary)),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => _toggleReadCard(cardId, localizedSpeech),
                icon: Icon(
                  isReading ? Icons.stop_circle_rounded : Icons.volume_up_rounded,
                  color: isReading ? AppColors.error : color,
                ),
                tooltip: isReading ? 'Stop' : 'Listen',
              ),
            ],
          ),
          const SizedBox(height: AppDimensions.md),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(benefit, style: AppTextStyles.bodySmall.copyWith(color: AppColors.charcoal)),
          ),
          const SizedBox(height: AppDimensions.sm),
          Row(
            children: [
              Icon(Icons.info_outline, size: 14, color: color),
              const SizedBox(width: 4),
              Text(status, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color)),
            ],
          ),
          const SizedBox(height: AppDimensions.sm),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () => _openSchemeDetail(
                icon: icon,
                color: color,
                title: title,
                subtitle: subtitle,
                benefit: benefit,
                status: status,
                portalUrl: portalUrl,
                localizedSpeech: localizedSpeech,
              ),
              icon: Icon(Icons.arrow_forward_rounded, size: 15, color: color),
              label: Text(LanguageProvider.of(context).t('viewDetails'), style: TextStyle(color: color, fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
      ),
    );
  }

  // ── Event card ──────────────────────────────────────────────────────────

  Widget _buildEventCard({
    required String name,
    required String location,
    required String date,
    required String description,
    required String badge,
    required Color badgeColor,
    required String portalUrl,
  }) {
    final cardId = 'event_$name';
    final isReading = _speakingCardId == cardId;
    final localizedSpeech = {
      'en': '$name. Location: $location. Dates: $date. $description. Status: $badge.',
      'hi': '$name। स्थान: $location। तिथि: $date। $description',
      'mr': '$name. ठिकाण: $location. तारीख: $date. $description',
      'gu': '$name. સ્થળ: $location. તારીખ: $date. $description',
    };

    return Container(
      padding: const EdgeInsets.all(AppDimensions.lg),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
        border: Border.all(color: AppColors.borderLight),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 8, offset: const Offset(0, 2)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 52,
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.terracotta.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(AppDimensions.radiusSM),
                ),
                child: Column(
                  children: [
                    Text(
                      date.split(RegExp(r'[–\s]')).first,
                      style: AppTextStyles.headlineSmall.copyWith(
                        color: AppColors.terracotta,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      _extractMonth(date).length >= 3 ? _extractMonth(date).substring(0, 3) : _extractMonth(date),
                      style: AppTextStyles.labelSmall.copyWith(
                        color: AppColors.terracotta,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppDimensions.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            name,
                            style: AppTextStyles.titleSmall.copyWith(fontWeight: FontWeight.bold),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: badgeColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
                          ),
                          child: Text(
                            badge,
                            style: AppTextStyles.labelSmall.copyWith(
                              color: badgeColor,
                              fontWeight: FontWeight.w600,
                              fontSize: 10,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(Icons.location_on_outlined, size: 14, color: AppColors.textSecondary),
                        const SizedBox(width: 4),
                        Expanded(child: Text(location, style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary))),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(Icons.calendar_today_outlined, size: 14, color: AppColors.textSecondary),
                        const SizedBox(width: 4),
                        Text(date, style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary)),
                      ],
                    ),
                    const SizedBox(height: AppDimensions.sm),
                    Text(
                      description,
                      style: AppTextStyles.bodySmall.copyWith(color: AppColors.charcoal),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppDimensions.md),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextButton.icon(
                onPressed: () => _toggleReadCard(cardId, localizedSpeech),
                icon: Icon(
                  isReading ? Icons.stop_circle_rounded : Icons.volume_up_rounded,
                  size: 18,
                  color: isReading ? AppColors.error : AppColors.brown,
                ),
                label: Text(
                  isReading ? 'Stop' : LanguageProvider.of(context).t('listen'),
                  style: TextStyle(
                    color: isReading ? AppColors.error : AppColors.brown,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: () => _openPortalUrl(portalUrl),
                icon: const Icon(Icons.open_in_new_rounded, size: 16),
                label: Text(LanguageProvider.of(context).t('viewDetails')),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.terracotta,
                  textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ── Helpers ─────────────────────────────────────────────────────────────

  Widget _buildInfoBanner() {
    return Container(
      padding: const EdgeInsets.all(AppDimensions.lg),
      decoration: BoxDecoration(
        color: AppColors.terracotta.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
        border: Border.all(color: AppColors.terracotta.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          const Icon(Icons.lightbulb_outline_rounded, size: 20, color: AppColors.terracotta),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              LanguageProvider.of(context).t('schemesInfoBanner'),
              style: AppTextStyles.bodySmall.copyWith(color: AppColors.charcoal),
            ),
          ),
        ],
      ),
    );
  }

  String _extractMonth(String date) {
    final months = ['January','February','March','April','May','June',
      'July','August','September','October','November','December'];
    final lower = date.toLowerCase();
    for (final m in months) {
      if (lower.contains(m.toLowerCase())) return m.substring(0, 3);
    }
    return '';
  }
}
