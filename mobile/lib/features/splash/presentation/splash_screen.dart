import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/services/app_intro_audio_service.dart';
import '../../onboarding/presentation/onboarding_screen.dart';

/// Splash & loading screen for Rack AI.
///
/// Features:
/// - Background image: `assets/default-bg.png`
/// - Logo zoom animation: starts tiny (0.05) and scales up forward to full size (1.0)
/// - Bold brand name: Rack AI
/// - Loading indicator at the bottom
/// - 4 seconds duration followed by a smooth transition to the onboarding screen
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  // Zoom & entrance animation: scales logo from tiny to big
  late final AnimationController _zoomController;
  late final Animation<double> _scaleAnimation;
  late final Animation<double> _fadeAnimation;

  // Loading animation controller
  late final AnimationController _loaderController;

  Timer? _navigationTimer;
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.dark,
    ));

    // Logo zoom animation: tiny to big (coming forward)
    _zoomController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );

    _scaleAnimation = Tween<double>(begin: 0.05, end: 1.0).animate(
      CurvedAnimation(
        parent: _zoomController,
        curve: Curves.easeOutBack,
      ),
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _zoomController,
        curve: const Interval(0.0, 0.65, curve: Curves.easeOut),
      ),
    );

    _zoomController.forward();

    // Loader dots wave & pulse controller
    _loaderController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();

    // Start intro music safely
    WidgetsBinding.instance.addPostFrameCallback((_) {
      try {
        AppIntroAudioService().startIntroMusic();
      } catch (_) {}
    });

    // 4 seconds duration then smooth transition
    _navigationTimer = Timer(const Duration(seconds: 4), () {
      _navigateToOnboarding();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    try {
      final audio = AppIntroAudioService();
      if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
        audio.pause();
      } else if (state == AppLifecycleState.resumed) {
        audio.resume();
      }
    } catch (_) {}
  }

  void _navigateToOnboarding() {
    if (!mounted || _navigated) return;
    _navigated = true;
    Navigator.of(context).pushReplacementNamed(AppRoutes.onboarding);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _navigationTimer?.cancel();
    _zoomController.dispose();
    _loaderController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          // 1. Full Background Image: assets/default-bg.png
          Positioned.fill(
            child: Image.asset(
              'assets/default-bg.png',
              fit: BoxFit.cover,
            ),
          ),

          // 2. Centered Logo: Tiny to Big (Scale & Fade Entrance)
          Center(
            child: FadeTransition(
              opacity: _fadeAnimation,
              child: ScaleTransition(
                key: const Key('logo_scale_transition'),
                scale: _scaleAnimation,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Brand Logo Container
                    _buildLogoCard(),

                    const SizedBox(height: 20),

                    // Brand Title: Rack AI
                    _buildBrandTitle(),
                  ],
                ),
              ),
            ),
          ),

          // 3. Loading Indicator at the bottom ("niche loding ka")
          Positioned(
            bottom: 48,
            left: 0,
            right: 0,
            child: Center(
              child: _buildBottomLoader(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLogoCard() {
    return Container(
      width: 124,
      height: 124,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: AppColors.borderLight,
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.umbra.withValues(alpha: 0.12),
            blurRadius: 28,
            spreadRadius: 2,
            offset: const Offset(0, 10),
          ),
          BoxShadow(
            color: Colors.white.withValues(alpha: 0.8),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(14),
      child: Image.asset(
        'assets/app-logo.png',
        fit: BoxFit.contain,
      ),
    );
  }

  Widget _buildBrandTitle() {
    return const Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(
          'Rack ',
          style: TextStyle(
            fontSize: 34,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.8,
            color: AppColors.umbra,
            fontFamily: 'Montserrat',
          ),
        ),
        Text(
          'AI',
          style: TextStyle(
            fontSize: 34,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.2,
            color: AppColors.umbra,
            fontFamily: 'Montserrat',
          ),
        ),
      ],
    );
  }

  Widget _buildBottomLoader() {
    return AnimatedBuilder(
      animation: _loaderController,
      builder: (context, _) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(3, (index) {
                final delay = index * 0.25;
                final phase = (_loaderController.value + delay) % 1.0;
                final sineVal = math.sin(phase * 2 * math.pi);
                final dy = sineVal * 4.0;
                final alpha =
                    (0.35 + 0.65 * ((sineVal + 1.0) / 2.0)).clamp(0.2, 1.0);

                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4.0),
                  child: Transform.translate(
                    offset: Offset(0, dy),
                    child: Container(
                      width: 8.0,
                      height: 8.0,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.umbra.withValues(alpha: alpha),
                        boxShadow: [
                          BoxShadow(
                            color:
                                AppColors.umbra.withValues(alpha: alpha * 0.25),
                            blurRadius: 4,
                            spreadRadius: 1,
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ),
          ],
        );
      },
    );
  }
}
