import 'package:flutter/material.dart';

import '../../../core/helpers/responsive.dart';
import '../../../core/localization/language_provider.dart';
import '../../../core/widgets/rackai_bottom_nav.dart';
import '../../../core/widgets/skeleton.dart';
import 'b2b_home_screen.dart';
import 'b2b_explore_screen.dart';
import 'b2b_requirements_screen.dart';
import 'b2b_enquiries_screen.dart';
import 'b2b_profile_screen.dart';

class B2BShellScreen extends StatefulWidget {
  const B2BShellScreen({super.key});

  @override
  State<B2BShellScreen> createState() => _B2BShellScreenState();
}

class _B2BShellScreenState extends State<B2BShellScreen> {
  int _currentIndex = 0;
  bool _isLoading = true;
  late final PageController _pageController;

  late final List<Widget> _screens;

  // Screen indices
  static const int _screenHome = 0;
  static const int _screenExplore = 1;
  static const int _screenRequirements = 2;
  static const int _screenEnquiries = 3;
  static const int _screenProfile = 4;

  // Nav item indices → screen index mapping
  // Nav items: Home(0), Explore(1), Enquiries(2), Profile(3)
  static const List<int> _navToScreen = [
    _screenHome,
    _screenExplore,
    _screenEnquiries,
    _screenProfile,
  ];

  /// Returns the nav item index to highlight for a given screen index.
  /// Returns -1 when no nav item should be highlighted (e.g. center button screen).
  int _screenToNav(int screenIndex) {
    switch (screenIndex) {
      case _screenHome:
        return 0;
      case _screenExplore:
        return 1;
      case _screenEnquiries:
        return 2;
      case _screenProfile:
        return 3;
      default:
        return -1;
    }
  }

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: _currentIndex);
    _screens = [
      const B2BHomeScreen(),
      const B2BExploreScreen(),
      B2BRequirementsScreen(onBackToHome: () => _switchScreen(_screenHome)),
      const B2BEnquiriesScreen(),
      const B2BProfileScreen(),
    ];
    Future.delayed(const Duration(milliseconds: 600), () {
      if (mounted) setState(() => _isLoading = false);
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  /// Switch to a screen by screen index.
  void _switchScreen(int screenIndex) {
    if (screenIndex == _currentIndex) return;
    setState(() {
      _currentIndex = screenIndex;
    });
    _pageController.jumpToPage(screenIndex);
  }

  /// Called when a nav item is tapped. [navIndex] is the nav item index (0-3).
  void _onNavTapped(int navIndex) {
    final screenIndex = _navToScreen[navIndex];
    _switchScreen(screenIndex);
  }

  // ─── SKELETON LOADING ──────────────────────────────────────────────────────

  Widget _buildShellSkeleton() {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(context.hPadding, 16, context.hPadding, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const SkeletonCircle(size: 40),
                const SizedBox(width: 12),
                const Expanded(child: SkeletonBox(width: 150, height: 18, radius: 6)),
                const SizedBox(width: 12),
                const SkeletonBox(width: 40, height: 40, radius: 12),
              ],
            ),
            const SizedBox(height: 16),
            const SkeletonBox(width: double.infinity, height: 46, radius: 12),
            const SizedBox(height: 16),
            const SkeletonBox(width: double.infinity, height: 132, radius: 16),
            const SizedBox(height: 20),
            const SkeletonBox(width: 140, height: 16, radius: 6),
            const SizedBox(height: 12),
            const Expanded(
              child: SkeletonProductGrid(count: 4, childAspectRatio: 0.78),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lang = LanguageProvider.of(context);
    return PopScope(
      canPop: _currentIndex == _screenHome,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _currentIndex != _screenHome) {
          _switchScreen(_screenHome);
        }
      },
      child: Scaffold(
        body: _isLoading
            ? _buildShellSkeleton()
            : PageView(
                controller: _pageController,
                physics: const NeverScrollableScrollPhysics(),
                children: _screens,
              ),
        bottomNavigationBar: RackAIBottomNavigation(
          currentIndex: _currentIndex,
          selectedNavIndex: _screenToNav(_currentIndex),
          onTap: _onNavTapped,
          items: RackAINavItems.b2b(context),
          centerButton: RackAICenterButton(
            icon: Icons.add_rounded,
            label: lang.t('postRequirement'),
            onTap: () => _switchScreen(_screenRequirements),
          ),
        ),
      ),
    );
  }
}
