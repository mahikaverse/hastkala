import 'package:flutter/material.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_text_styles.dart';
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
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeInOut,
      );
    } else {
      await _onGetStarted();
    }
  }

  Future<void> _onGetStarted() async {
    await AppIntroAudioService().stopIntroMusic();
    if (!mounted) return;
    _navigateAfterOnboarding();
  }

  void _navigateAfterOnboarding() {
    final auth = AuthService();
    if (auth.isLoggedIn) {
      final targetRoute = auth.getHomeRouteForRole();
      Navigator.pushReplacementNamed(context, targetRoute);
    } else {
      // Directs to account selection as per Section 2 & 3
      Navigator.pushReplacementNamed(context, AppRoutes.roleSelection);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = LanguageProvider.of(context);

    return Scaffold(
      backgroundColor: AppColors.cream,
      body: SafeArea(
        child: Column(
          children: [
            // Top Bar: RACK Brand + Language Switcher + Skip
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 8.0),
              child: Row(
                children: [
                  Image.asset(
                    'assets/horizontal-logo.png',
                    height: 38,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const Text(
                      'RACK',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        color: AppColors.brown,
                        letterSpacing: 1.5,
                      ),
                    ),
                  ),
                  const Spacer(),
                  // Language Switcher button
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
                  if (_currentPage < 2) ...[
                    const SizedBox(width: 8),
                    TextButton(
                      onPressed: _onGetStarted,
                      child: Text(
                        lang.t('skip'),
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),

            // Page View
            Expanded(
              child: PageView(
                controller: _pageController,
                onPageChanged: (index) {
                  setState(() => _currentPage = index);
                },
                children: [
                  _buildScreen(
                    context: context,
                    imagePath: 'assets/onboarding1.png',
                    badgeIcon: Icons.storefront_rounded,
                    badgeText: 'Digital Catalogue',
                    title: lang.t('rackOnboardTitle1'),
                    description: lang.t('rackOnboardDesc1'),
                    highlights: [
                      'AI-powered product catalogues',
                      'Organized business listings',
                      'Professional digital storefront',
                    ],
                  ),
                  _buildScreen(
                    context: context,
                    imagePath: 'assets/onboarding2.png',
                    badgeIcon: Icons.mic_rounded,
                    badgeText: 'Voice-to-Text AI',
                    title: lang.t('rackOnboardTitle2'),
                    description: lang.t('rackOnboardDesc2'),
                    highlights: [
                      'Speak in Hindi, English, Marathi or Gujarati',
                      'Smart image background removal & crop',
                      'Automated details & specification extraction',
                    ],
                  ),
                  _buildScreen(
                    context: context,
                    imagePath: 'assets/onboarding3.png',
                    badgeIcon: Icons.file_download_outlined,
                    badgeText: 'Catalogue Management',
                    title: lang.t('rackOnboardTitle3'),
                    description: lang.t('rackOnboardDesc3'),
                    highlights: [
                      'Live edit, delete & inventory updates',
                      'Instant Excel, CSV & PDF export',
                      'Share anywhere with one tap',
                    ],
                  ),
                ],
              ),
            ),

            // Bottom Navigation Area
            _buildBottomNav(lang),
          ],
        ),
      ),
    );
  }

  Widget _buildScreen({
    required BuildContext context,
    required String imagePath,
    required IconData badgeIcon,
    required String badgeText,
    required String title,
    required String description,
    required List<String> highlights,
  }) {
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 12),
            // Hero Image Card
            Container(
              height: 240,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ],
                image: DecorationImage(
                  image: AssetImage(imagePath),
                  fit: BoxFit.cover,
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Badge
            Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.terracotta.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(badgeIcon, size: 14, color: AppColors.terracotta),
                    const SizedBox(width: 6),
                    Text(
                      badgeText,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: AppColors.terracotta,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),

            // Title
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppTextStyles.headlineMedium.copyWith(
                color: AppColors.brown,
                fontWeight: FontWeight.w800,
                height: 1.25,
              ),
            ),
            const SizedBox(height: 10),

            // Description
            Text(
              description,
              textAlign: TextAlign.center,
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.charcoal.withValues(alpha: 0.8),
                height: 1.4,
              ),
            ),
            const SizedBox(height: 16),

            // Highlights
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.borderLight),
              ),
              child: Column(
                children: highlights.map((text) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4.0),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.check_circle_rounded,
                          size: 16,
                          color: AppColors.oliveGreen,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            text,
                            style: AppTextStyles.bodySmall.copyWith(
                              color: AppColors.charcoal,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomNav(LanguageProvider lang) {
    final isLastPage = _currentPage == 2;

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Dots indicator
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(3, (index) {
              final isActive = _currentPage == index;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                margin: const EdgeInsets.symmetric(horizontal: 4),
                height: 8,
                width: isActive ? 26 : 8,
                decoration: BoxDecoration(
                  color: isActive ? AppColors.terracotta : AppColors.border,
                  borderRadius: BorderRadius.circular(4),
                ),
              );
            }),
          ),
          const SizedBox(height: 16),

          // Primary Action: Prominent "Get Started" on Screen 3, Next on Screens 1 & 2
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: _nextPage,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.terracotta,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
                ),
                elevation: 2,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    isLastPage ? lang.t('getStarted') : lang.t('next'),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.4,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    isLastPage
                        ? Icons.rocket_launch_rounded
                        : Icons.arrow_forward_rounded,
                    size: 20,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
