import 'package:flutter/material.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/guidance/guidance.dart';
import '../../../core/localization/language_provider.dart';
import '../../../core/widgets/hastkala_bottom_nav.dart';
import '../../cart/presentation/cart_screen.dart';
import '../../orders/presentation/order_tracking_screen.dart';
import 'b2b_home_screen.dart';
import 'b2b_explore_screen.dart';
import 'b2b_requirements_screen.dart';
import 'b2b_requirement_form_screen.dart';
import 'b2b_enquiries_screen.dart';
import 'b2b_orders_screen.dart';
import 'b2b_profile_screen.dart';

class B2BShellScreen extends StatefulWidget {
  const B2BShellScreen({super.key});

  @override
  State<B2BShellScreen> createState() => _B2BShellScreenState();
}

class _B2BShellScreenState extends State<B2BShellScreen> {
  int _currentIndex = 0;
  late final PageController _pageController;

  late final List<Widget> _screens;

  // Screen indices
  static const int _screenHome = 0;
  static const int _screenExplore = 1;
  static const int _screenRequirements = 2;
  static const int _screenCart = 3;
  static const int _screenActivity = 4;

  // Nav indices (excluding center button): 0=Home, 1=Explore, 2=Cart, 3=Activity
  static const List<int> _navToScreen = [
    _screenHome,
    _screenExplore,
    _screenCart,
    _screenActivity,
  ];

  /// Returns the nav item index to highlight for a given screen index.
  /// Returns -1 when no nav item should be highlighted (e.g. center button screen).
  int _screenToNav(int screenIndex) {
    switch (screenIndex) {
      case _screenHome:
        return 0;
      case _screenExplore:
        return 1;
      case _screenCart:
        return 2;
      case _screenActivity:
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
      const CartScreen(embeddedInShell: true),
      _BuyerActivityScreen(onBackToHome: () => _switchScreen(_screenHome)),
    ];
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final lang = LanguageProvider.of(context);
      InteractiveWelcomeSheet.showIfNeeded(
        context: context,
        isSeller: false,
        options: [
          WelcomeOption(
            icon: Icons.explore_outlined,
            label: lang.t('navExplore'),
            onTap: () => _switchScreen(_screenExplore),
          ),
          WelcomeOption(
            icon: Icons.add_circle_outline_rounded,
            label: lang.t('postRequirement'),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const B2BRequirementFormScreen(),
              ),
            ),
          ),
          WelcomeOption(
            icon: Icons.assignment_outlined,
            label: lang.t('b2bMyRequirements'),
            onTap: () => _switchScreen(_screenRequirements),
          ),
          WelcomeOption(
            icon: Icons.shopping_cart_outlined,
            label: lang.t('myCart'),
            onTap: () => _switchScreen(_screenCart),
          ),
          WelcomeOption(
            icon: Icons.receipt_long_outlined,
            label: lang.t('myOrders'),
            onTap: () => _switchScreen(_screenActivity),
          ),
        ],
      );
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

  @override
  Widget build(BuildContext context) {
    final lang = LanguageProvider.of(context);
    final tabScreenIds = [
      'b2b_home',
      'b2b_explore',
      'b2b_requirements',
      'cart',
      'order_tracking',
    ];
    final tabTitles = [
      'B2B & Buyer Home',
      'Explore Crafts',
      lang.t('b2bMyRequirements'),
      lang.t('myCart'),
      'Activity & Orders',
    ];
    final activeId = tabScreenIds[_currentIndex.clamp(0, 4)];
    final activeTitle = tabTitles[_currentIndex.clamp(0, 4)];

    return ScreenGuidanceScope(
      speakOnEnter:
          ScreenContextController().welcomeShownThisSession || _currentIndex != 0,
      contextData: ScreenContextData(
        route: AppRoutes.b2bHome,
        screenId: activeId,
        title: activeTitle,
        purpose: GuidanceScripts.screenIntro(activeId, lang.aiVoiceLangCode),
        currentStep: activeTitle,
      ),
      child: PopScope(
      canPop: _currentIndex == _screenHome,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _currentIndex != _screenHome) {
          _switchScreen(_screenHome);
        }
      },
      child: Scaffold(
        body: PageView(
          controller: _pageController,
          physics: const NeverScrollableScrollPhysics(),
          children: _screens,
        ),
        bottomNavigationBar: HastKalaBottomNavigation(
          currentIndex: _currentIndex,
          selectedNavIndex: _screenToNav(_currentIndex),
          onTap: _onNavTapped,
          items: HastKalaNavItems.b2b(context),
          centerButton: HastKalaCenterButton(
            icon: Icons.add_rounded,
            label: lang.t('postRequirement'),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const B2BRequirementFormScreen(),
                ),
              );
            },
          ),
        ),
      ),
      ),
    );
  }
}

class _BuyerActivityScreen extends StatelessWidget {
  final VoidCallback onBackToHome;

  const _BuyerActivityScreen({required this.onBackToHome});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 5,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          automaticallyImplyLeading: false,
          backgroundColor: AppColors.background,
          elevation: 0,
          title: const Text(
            'My Activity',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.bold,
              fontSize: 18,
            ),
          ),
          bottom: const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            labelColor: AppColors.terracotta,
            unselectedLabelColor: AppColors.textSecondary,
            indicatorColor: AppColors.terracotta,
            tabs: [
              Tab(text: 'Orders & Reviews'),
              Tab(text: 'Requirements'),
              Tab(text: 'Quotations'),
              Tab(text: 'Bulk Deals'),
              Tab(text: 'Profile'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            const OrderTrackingScreen(embeddedInShell: true),
            B2BRequirementsScreen(onBackToHome: onBackToHome),
            const B2BEnquiriesScreen(),
            const B2BOrdersScreen(),
            const B2BProfileScreen(),
          ],
        ),
      ),
    );
  }
}
