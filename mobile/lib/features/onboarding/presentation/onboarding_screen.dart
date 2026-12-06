import 'package:flutter/material.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/guidance/guidance.dart';
import '../../../core/localization/language_provider.dart';
import '../../../core/services/app_intro_audio_service.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/widgets/dual_language_selector_sheet.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with WidgetsBindingObserver {
  final PageController _pageController = PageController();
  final GlobalKey _nextBtnKey = GlobalKey();
  int _currentPage = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final audio = AppIntroAudioService();
      if (!audio.isPlaying) {
        audio.startIntroMusic();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final audio = AppIntroAudioService();
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      audio.pause();
    } else if (state == AppLifecycleState.resumed) {
      audio.resume();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pageController.dispose();
    super.dispose();
  }

  void _nextPage() async {
    if (_currentPage < 2) {
      _pageController.animateToPage(
        _currentPage + 1,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    } else {
      await AppIntroAudioService().stopIntroMusic();
      if (!mounted) return;
      _navigateAfterOnboarding();
    }
  }

  void _navigateAfterOnboarding() {
    final auth = AuthService();
    if (auth.isLoggedIn) {
      final targetRoute = auth.getHomeRouteForRole();
      Navigator.pushReplacementNamed(context, targetRoute);
    } else {
      Navigator.pushReplacementNamed(context, AppRoutes.login);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = LanguageProvider.of(context);

    return ScreenGuidanceScope(
      contextData: ScreenContextData(
        route: AppRoutes.onboarding,
        screenId: 'onboarding',
        title: 'HastKala Onboarding',
        purpose: 'Introduction to HastKala and language selection.',
        currentStep: 'Slide ${_currentPage + 1} of 3',
        nextRecommendedActionId: 'next_slide',
        availableActions: [
          GuidanceAction(
            id: 'next_slide',
            label: _currentPage < 2 ? 'Next' : 'Get Started',
            description: GuidanceScripts.screenIntro('onboarding', lang.aiVoiceLangCode),
            targetKey: _nextBtnKey,
          ),
        ],
      ),
      child: Scaffold(
      backgroundColor: AppColors.cream,
      body: SafeArea(
        child: Column(
          children: [
            // Top Bar: Language Switcher
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 8.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  GestureDetector(
                    onTap: () => DualLanguageSelectorSheet.show(context),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.language_rounded, size: 16, color: AppColors.brown),
                          const SizedBox(width: 4),
                          Text(
                            lang.currentLanguage.nativeName,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.brown,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView(
                controller: _pageController,
                onPageChanged: (index) {
                  setState(() {
                    _currentPage = index;
                  });
                },
                children: [
                  _buildScreenOne(context),
                  _buildScreenTwo(context),
                  _buildScreenThree(context),
                ],
              ),
            ),
            _buildBottomNav(),
          ],
        ),
      ),
      ),
    );
  }

  Widget _buildScreenOne(BuildContext context) {
    final lang = LanguageProvider.of(context);
    return Container(
      decoration: const BoxDecoration(
        image: DecorationImage(
          image: AssetImage('assets/onboarding1.png'),
          fit: BoxFit.cover,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 160),
            // Main heading
            Text(
              lang.t('onboardTitle1'),
              textAlign: TextAlign.center,
              style: AppTextStyles.displaySmall.copyWith(
                color: AppColors.brown,
                height: 1.2,
              ),
            ),
            const SizedBox(height: 16),
            // Supporting text
            Text(
              lang.t('onboardDesc1'),
              textAlign: TextAlign.center,
              style: AppTextStyles.bodyLarge.copyWith(
                color: AppColors.charcoal,
              ),
            ),
            const Spacer(),
          ],
        ),
      ),
    );
  }

  Widget _buildScreenTwo(BuildContext context) {
    final lang = LanguageProvider.of(context);
    return Container(
      decoration: const BoxDecoration(
        image: DecorationImage(
          image: AssetImage('assets/onboarding2.png'),
          fit: BoxFit.cover,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 160),
            Text(
              lang.t('onboardTitle2'),
              textAlign: TextAlign.center,
              style: AppTextStyles.displaySmall.copyWith(
                color: AppColors.brown,
                height: 1.2,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              lang.t('onboardDesc2'),
              textAlign: TextAlign.center,
              style: AppTextStyles.bodyLarge.copyWith(
                color: AppColors.charcoal,
              ),
            ),
            const Spacer(),
          ],
        ),
      ),
    );
  }

  Widget _buildScreenThree(BuildContext context) {
    final lang = LanguageProvider.of(context);
    return Container(
      decoration: const BoxDecoration(
        image: DecorationImage(
          image: AssetImage('assets/onboarding3.png'),
          fit: BoxFit.cover,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 160),
            Text(
              lang.t('onboardStart'),
              textAlign: TextAlign.center,
              style: AppTextStyles.displaySmall.copyWith(
                color: AppColors.brown,
                height: 1.2,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              lang.t('onboardDesc3'),
              textAlign: TextAlign.center,
              style: AppTextStyles.bodyLarge.copyWith(
                color: AppColors.charcoal,
              ),
            ),
            const Spacer(),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomNav() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Three onboarding page indicators
          Row(
            children: List.generate(3, (index) {
              final isActive = _currentPage == index;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                margin: const EdgeInsets.only(right: 8),
                height: 8,
                width: isActive ? 24 : 8,
                decoration: BoxDecoration(
                  color: isActive ? AppColors.terracotta : AppColors.warmBeige,
                  borderRadius: BorderRadius.circular(4),
                ),
              );
            }),
          ),
          // Circular next button
          InkWell(
            key: _nextBtnKey,
            onTap: _nextPage,
            borderRadius: BorderRadius.circular(26),
            child: Container(
              width: 52,
              height: 52,
              decoration: const BoxDecoration(
                color: AppColors.terracotta,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.arrow_forward_ios_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
