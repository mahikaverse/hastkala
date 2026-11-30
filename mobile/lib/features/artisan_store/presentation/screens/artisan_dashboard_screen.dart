import 'dart:async';

import 'package:flutter/material.dart';
import '../../../../app/router.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/localization/language_provider.dart';
import '../../../../core/models/models.dart';
import '../../../../core/services/data_service.dart';
import '../../../../core/utils/app_notification.dart';
import '../../../../core/widgets/adaptive_product_image.dart';
import '../../../../core/widgets/catalogue_export_modal.dart';
import '../../../../core/widgets/dual_language_selector_sheet.dart';
import '../../../../core/widgets/rackai_bottom_nav.dart';
import '../../../../core/widgets/skeleton.dart';
import 'my_products_screen.dart';
import 'schemes_events_screen.dart';
import 'marketplace_hub_screen.dart';
import 'artisan_profile_new_screen.dart';
import 'seller_bulk_opportunities_screen.dart';

class ArtisanDashboardScreen extends StatefulWidget {
  const ArtisanDashboardScreen({super.key});

  @override
  State<ArtisanDashboardScreen> createState() => _ArtisanDashboardScreenState();
}

class _ArtisanDashboardScreenState extends State<ArtisanDashboardScreen> {
  final DataService _data = DataService();
  int _currentNavIndex = 0;
  bool _isLoading = true;

  // Scheme carousel
  final PageController _schemePageController = PageController();
  int _schemePage = 0;
  Timer? _schemeTimer;

  // Exhibition carousel
  final PageController _exhibitionPageController = PageController();
  int _exhibitionPage = 0;
  Timer? _exhibitionTimer;

  static const _schemeImages = [
    'assets/government1-img.png',
    'assets/government2-img.png',
    'assets/government3-img.png',
  ];

  static const _exhibitionImages = [
    'assets/exibitions-img.png',
    'assets/exibitions2-img.png',
  ];

  ArtisanStore? get _store =>
      _data.stores.isNotEmpty ? _data.stores.first : null;

  ArtisanProfile? get _profile =>
      _data.artisanProfiles.isNotEmpty ? _data.artisanProfiles.first : null;

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 600), () {
      if (mounted) setState(() => _isLoading = false);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _startSchemeTimer();
      _startExhibitionTimer();
    });
  }

  @override
  void dispose() {
    _schemeTimer?.cancel();
    _exhibitionTimer?.cancel();
    _schemePageController.dispose();
    _exhibitionPageController.dispose();
    super.dispose();
  }

  void _startSchemeTimer() {
    _schemeTimer?.cancel();
    _schemeTimer = Timer.periodic(const Duration(seconds: 3), (_) {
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

  void _startExhibitionTimer() {
    _exhibitionTimer?.cancel();
    _exhibitionTimer = Timer.periodic(const Duration(seconds: 3), (_) {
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: _currentNavIndex == 0
          ? _buildHomeTab()
          : _currentNavIndex == 1
              ? const MyProductsScreen()
              : _currentNavIndex == 2
                  ? const SchemesEventsScreen()
                  : const ArtisanProfileNewScreen(),
      bottomNavigationBar: _buildBottomNav(),
    );
  }

  // ─── HOME TAB ──────────────────────────────────────────────────────────────

  Widget _buildHomeTab() {
    if (_isLoading) return _buildSkeletonHome();
    final store = _store;
    final profile = _profile;
    if (store == null) return Center(child: Text(LanguageProvider.of(context).t('noStoreFound')));
    final products = _data.getProductsByStore(store.id);

    return ListView(
      padding: const EdgeInsets.only(bottom: 100),
      children: [
        _buildHeader(store, profile),
        _buildAICraftAssistant(),
        _buildStatsRow(products),
        _buildQuickActionsRow(store, products),
        _buildProductHubAction(),
        _buildRecentlyAddedProductsSection(products),
        _buildGovernmentSchemes(),
        _buildUpcomingExhibitions(),
      ],
    );
  }

  // ─── SKELETON LOADING ──────────────────────────────────────────────────────

  Widget _buildSkeletonHome() {
    return Shimmer(
      child: ListView(
        padding: const EdgeInsets.only(bottom: 100),
        children: [
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: AppColors.cream,
              border: Border(bottom: BorderSide(color: AppColors.borderLight)),
            ),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: const [
                        SkeletonBox(width: 120, height: 28, radius: 6),
                        Spacer(),
                        SkeletonCircle(size: 28),
                        SizedBox(width: 8),
                        SkeletonCircle(size: 28),
                        SizedBox(width: 6),
                        SkeletonCircle(size: 34),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const SkeletonBox(width: 90, height: 12, radius: 4),
                    const SizedBox(height: 6),
                    const SkeletonBox(width: 180, height: 22, radius: 6),
                    const SizedBox(height: 6),
                    const SkeletonBox(width: 140, height: 12, radius: 4),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
            child: SkeletonCard(
              padding: const EdgeInsets.all(16),
              radius: 20,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        SkeletonBox(width: 160, height: 16, radius: 4),
                        SizedBox(height: 10),
                        SkeletonText(lines: 2, width: double.infinity, height: 12),
                        SizedBox(height: 12),
                        SkeletonBox(width: 120, height: 34, radius: 17),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  const SkeletonBox(width: 96, height: 116, radius: 16),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 16, 12, 8),
            child: Row(
              children: List.generate(4, (_) => Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: const SkeletonBox(height: 74, radius: 12),
                ),
              )),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: SkeletonCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  SkeletonBox(width: 140, height: 16, radius: 4),
                  SizedBox(height: 14),
                  SkeletonBox(width: double.infinity, height: 84, radius: 12),
                  SizedBox(height: 12),
                  SkeletonBox(width: 110, height: 30, radius: 15),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 16, 14, 10),
            child: Row(
              children: const [
                SkeletonBox(width: 130, height: 16, radius: 4),
                Spacer(),
                SkeletonBox(width: 70, height: 14, radius: 4),
              ],
            ),
          ),
          SizedBox(
            height: 190,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              physics: const NeverScrollableScrollPhysics(),
              itemCount: 3,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (_, _) => const SkeletonBox(width: 140, height: 190, radius: 12),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: SkeletonBox(height: 88, radius: 20),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 20, 14, 10),
            child: Row(
              children: const [
                SkeletonBox(width: 170, height: 16, radius: 4),
                Spacer(),
                SkeletonBox(width: 70, height: 14, radius: 4),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 14),
            child: SkeletonBox(height: 180, radius: 16),
          ),
          const SizedBox(height: 20),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
            child: Row(
              children: const [
                SkeletonBox(width: 190, height: 16, radius: 4),
                Spacer(),
                SkeletonBox(width: 70, height: 14, radius: 4),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 14),
            child: SkeletonBox(height: 180, radius: 16),
          ),
        ],
      ),
    );
  }

  // ─── HEADER ────────────────────────────────────────────────────────────────

  Widget _buildHeader(ArtisanStore store, ArtisanProfile? profile) {
    final lang = LanguageProvider.of(context);
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.cream,
        border: Border(bottom: BorderSide(color: AppColors.borderLight)),
      ),
      child: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            Positioned(
              right: -2,
              top: 28,
              child: Opacity(
                opacity: 0.12,
                child: Image.asset(
                  'assets/app-logo.png',
                  width: 160,
                  height: 160,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Transform.translate(
                          offset: const Offset(-22, 0),
                          child: Image.asset(
                            'assets/horizontal-logo.png',
                            height: 60,
                            fit: BoxFit.contain,
                            alignment: Alignment.centerLeft,
                            errorBuilder: (_, __, ___) => Text(
                              'RackAI',
                              style: AppTextStyles.headlineMedium.copyWith(
                                color: AppColors.brown,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Builder(
                        builder: (ctx) {
                          final lang = LanguageProvider.of(ctx);
                          return GestureDetector(
                            onTap: () => _showLanguageSheet(ctx),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                              decoration: BoxDecoration(
                                color: AppColors.brown.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.language_rounded, size: 18, color: AppColors.brown),
                                  const SizedBox(width: 4),
                                  Text(
                                    lang.currentLanguage.nativeName,
                                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.brown),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(width: 6),
                      IconButton(
                        icon: const Icon(Icons.notifications_outlined, size: 24),
                        onPressed: () {},
                        color: AppColors.brown,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(lang.t('welcomeBack'), style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary, fontSize: 13)),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          store.name.isNotEmpty ? store.name : lang.t('artisan'),
                          style: AppTextStyles.headlineLarge.copyWith(color: AppColors.brown, fontSize: 22),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (store.isVerified) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.verifiedBlue.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.verified_rounded, size: 12, color: AppColors.verifiedBlue),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    lang.t('tagline'),
                    style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary, fontSize: 12),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── AI CRAFT ASSISTANT ─────────────────────────────────────────────────

  Widget _buildAICraftAssistant() {
    final lang = LanguageProvider.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFE5E8DD),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.farmersMarket.withValues(alpha: 0.25)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const Icon(
                  Icons.auto_awesome_rounded,
                  color: Colors.amber,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    lang.t('aiCraftAssistant'),
                    textAlign: TextAlign.left,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.umbra,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              lang.t('aiDescription'),
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.umbra.withValues(alpha: 0.8),
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                _featureChip(Icons.camera_alt_outlined, lang.t('addPhoto')),
                const SizedBox(width: 6),
                Flexible(child: _featureChip(Icons.mic, lang.t('speakLanguage'))),
                const SizedBox(width: 6),
                Flexible(child: _featureChip(Icons.auto_awesome, lang.t('aiDoesRest'))),
              ],
            ),
            const SizedBox(height: 16),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => Navigator.pushNamed(context, AppRoutes.artisanAddProduct),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 11),
                decoration: BoxDecoration(
                  color: AppColors.umbra,
                  borderRadius: BorderRadius.circular(25),
                ),
                child: Center(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.add_rounded, color: AppColors.frenchPorcelain, size: 18),
                      const SizedBox(width: 6),
                      Text(
                        lang.t('addProduct'),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppColors.frenchPorcelain,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _featureChip(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.frenchPorcelain.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.farmersMarket.withValues(alpha: 0.18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: AppColors.farmersMarket),
          const SizedBox(width: 3),
          Flexible(
            child: Text(
              text,
              softWrap: true,
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ─── STATISTICS (RACK V1 LISTING & CATALOGUE STATS) ──────────────────────

  Widget _buildStatsRow(List<MarketplaceProduct> products) {
    final lang = LanguageProvider.of(context);
    final totalProducts = products.length;
    final totalCatalogues = products.length;
    final draftCatalogues = products.where((p) => !p.isPublished).length;
    final publishedCatalogues = products.where((p) => p.isPublished).length;

    final items = [
      _StatItem(Icons.inventory_2_outlined, AppColors.umbra, '$totalProducts', lang.t('products'), AppColors.penna),
      _StatItem(Icons.collections_bookmark_outlined, AppColors.umbra, '$totalCatalogues', lang.t('totalCatalogues'), AppColors.hudson),
      _StatItem(Icons.edit_note_rounded, AppColors.umbra, '$draftCatalogues', lang.t('draftCatalogues'), AppColors.countryRubble),
      _StatItem(Icons.check_circle_outline_rounded, AppColors.umbra, '$publishedCatalogues', lang.t('published'), AppColors.farmersMarket),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 8),
      child: Row(
        children: items.map((item) => Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: _buildStatCard(item),
          ),
        )).toList(),
      ),
    );
  }

  // ─── QUICK ACTIONS ROW ───────────────────────────────────────────────────

  Widget _buildQuickActionsRow(ArtisanStore store, List<MarketplaceProduct> products) {
    final lang = LanguageProvider.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
      child: Row(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: _buildQuickActionCard(
                icon: Icons.add_circle_outline_rounded,
                label: lang.t('addProduct'),
                color: AppColors.terracotta,
                onTap: () => Navigator.pushNamed(context, AppRoutes.artisanAddProduct),
              ),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: _buildQuickActionCard(
                icon: Icons.grid_view_rounded,
                label: lang.t('myCatalogues'),
                color: AppColors.brown,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const MyProductsScreen()),
                ),
              ),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: _buildQuickActionCard(
                icon: Icons.file_download_outlined,
                label: lang.t('exportCatalogue'),
                color: AppColors.oliveGreen,
                onTap: () => CatalogueExportModal.show(
                  context,
                  products: products,
                  storeName: store.name,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProductHubAction() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
      child: InkWell(
        onTap: () => Navigator.pushNamed(context, AppRoutes.manageProducts),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.brown.withValues(alpha: 0.25)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              Icon(Icons.explore_rounded, color: AppColors.brown, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Explore Product Hub',
                  style: AppTextStyles.titleSmall.copyWith(color: AppColors.charcoal),
                ),
              ),
              Icon(Icons.arrow_forward_rounded, color: AppColors.brown, size: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildQuickActionCard({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 6),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.25)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(height: 5),
            Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: AppColors.charcoal,
              ),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  // ─── RECENTLY ADDED PRODUCTS SECTION ─────────────────────────────────────

  Widget _buildRecentlyAddedProductsSection(List<MarketplaceProduct> products) {
    final lang = LanguageProvider.of(context);
    final recentProducts = products.reversed.take(6).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 16, 14, 10),
          child: Row(
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    lang.t('recentlyAdded'),
                    maxLines: 1,
                    softWrap: false,
                    style: AppTextStyles.titleMedium.copyWith(
                      fontWeight: FontWeight.bold,
                      color: AppColors.charcoal,
                      fontSize: 16,
                    ),
                  ),
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const MyProductsScreen()),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      lang.t('viewAll'),
                      style: AppTextStyles.bodyMedium.copyWith(
                        color: AppColors.terracotta,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, size: 16, color: AppColors.terracotta),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (recentProducts.isEmpty)
          _buildEmptyProducts()
        else
          _buildHorizontalProductCards(recentProducts),
      ],
    );
  }

  Widget _buildHorizontalProductCards(List<MarketplaceProduct> products) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < products.length; i++) ...[
              if (i > 0) const SizedBox(width: 10),
              _buildProductHorizontalCard(
                products[i],
                index: i,
                showFullName: true,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildStatCard(_StatItem item) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
      decoration: BoxDecoration(
        color: item.cardColor,
        borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 6, offset: const Offset(0, 2)),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.4),
              shape: BoxShape.circle,
            ),
            child: Icon(item.icon, size: 16, color: item.color),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(item.value, style: AppTextStyles.titleSmall.copyWith(
              fontWeight: FontWeight.bold, color: AppColors.umbra, fontSize: 16,
            )),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(item.label, style: AppTextStyles.bodySmall.copyWith(
              color: AppColors.umbra.withValues(alpha: 0.8), fontSize: 10,
            ), textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis)),
        ],
      ),
    );
  }

  // ─── OPPORTUNITIES ────────────────────────────────────────────────────────

  Widget _buildOpportunities() {
    final lang = LanguageProvider.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: GestureDetector(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => const SellerBulkOpportunitiesScreen(),
          ),
        ),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.hudson,
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.06),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.umbra.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.handshake_rounded, color: AppColors.umbra, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        lang.t('opportunitiesForYou'),
                        maxLines: 1,
                        softWrap: false,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppColors.umbra,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      lang.t('b2bPostBannerDesc'),
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.umbra.withValues(alpha: 0.75),
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.umbra,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      lang.t('viewAll'),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.frenchPorcelain,
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(Icons.arrow_forward_rounded, size: 14, color: AppColors.frenchPorcelain),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyProducts() {
    final lang = LanguageProvider.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
          border: Border.all(color: AppColors.borderLight),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.inventory_2_outlined, size: 36, color: AppColors.textSecondary.withValues(alpha: 0.4)),
            const SizedBox(height: 10),
            Text(lang.t('noProductsYet'), style: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.textSecondary, fontWeight: FontWeight.w600, fontSize: 13,
            )),
            const SizedBox(height: 4),
            Text(
              lang.t('addFirstProduct'),
              style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary, fontSize: 12),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () => Navigator.pushNamed(context, AppRoutes.artisanAddProduct),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.terracotta,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppDimensions.radiusFull)),
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                textStyle: const TextStyle(fontSize: 12),
              ),
              child: Text(lang.t('addProduct')),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProductHorizontalCard(
    MarketplaceProduct product, {
    int index = 0,
    bool showFullName = false,
  }) {
    final lang = LanguageProvider.of(context);
    Widget buildProductImage() {
      return Stack(
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(AppDimensions.radiusMD)),
            child: SizedBox(
              width: double.infinity,
              child: AdaptiveProductImage(
                imageUrl: product.imageUrls.isNotEmpty ? product.imageUrls.first : '',
                fit: BoxFit.cover,
              ),
            ),
          ),
          if (!product.isPublished)
            Positioned(
              top: 6,
              left: 6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.orange.shade800,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  lang.t('draft'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          Positioned(
            top: 4,
            right: 4,
            child: PopupMenuButton<String>(
              padding: EdgeInsets.zero,
              icon: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.92),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.more_vert_rounded, size: 14, color: AppColors.charcoal),
              ),
              onSelected: (action) async {
                if (action == 'edit') {
                  final result = await Navigator.pushNamed(
                    context,
                    '/seller-product-detail',
                    arguments: {'productId': product.id},
                  );
                  if (result == true) setState(() {});
                } else if (action == 'delete') {
                  final confirmed = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      backgroundColor: AppColors.surface,
                      title: Text(lang.t('deleteProduct')),
                      content: Text(lang.t('deleteProductConfirmation')),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: Text(lang.t('cancel')),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: Text(
                            lang.t('delete'),
                            style: const TextStyle(
                              color: AppColors.error,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                  if (confirmed == true) {
                    _data.deleteProduct(product.id);
                    setState(() {});
                    if (mounted) {
                      AppNotification.showSuccess(
                        context,
                        lang.t('productDeleted'),
                      );
                    }
                  }
                }
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'edit',
                  child: Row(
                    children: [
                      const Icon(Icons.edit_outlined, size: 16),
                      const SizedBox(width: 8),
                      Text(lang.t('edit')),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'delete',
                  child: Row(
                    children: [
                      const Icon(Icons.delete_outline, size: 16, color: AppColors.error),
                      const SizedBox(width: 8),
                      Text(lang.t('delete'), style: const TextStyle(color: AppColors.error)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    return GestureDetector(
      onTap: () => Navigator.pushNamed(
        context,
        '/seller-product-detail',
        arguments: {'productId': product.id},
      ),
      child: Container(
        width: 140,
        decoration: BoxDecoration(
          color: AppColors.cardColors[index % AppColors.cardColors.length],
          borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
          border: Border.all(color: AppColors.borderLight),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 8, offset: const Offset(0, 2)),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (showFullName)
              SizedBox(height: 85, child: buildProductImage())
            else
              Expanded(flex: 3, child: buildProductImage()),
            if (showFullName)
              _buildProductCardDetails(product, lang, showFullName: true)
            else
              Expanded(
                flex: 2,
                child: _buildProductCardDetails(product, lang),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildProductCardDetails(
    MarketplaceProduct product,
    LanguageProvider lang, {
    bool showFullName = false,
  }) {
    return Padding(
      padding: EdgeInsets.fromLTRB(8, showFullName ? 4 : 6, 8, showFullName ? 6 : 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: showFullName ? MainAxisSize.min : MainAxisSize.max,
        children: [
          Text(
            product.name,
            style: AppTextStyles.titleSmall.copyWith(fontWeight: FontWeight.bold, fontSize: 12),
            maxLines: showFullName ? null : 1,
            overflow: showFullName ? null : TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            '₹${product.effectivePrice.toInt()}',
            style: AppTextStyles.bodyMedium.copyWith(color: AppColors.brown, fontWeight: FontWeight.bold, fontSize: 13),
          ),
          if (showFullName) const SizedBox(height: 4) else const Spacer(),
          Row(
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: product.stockQuantity > 0 ? AppColors.oliveGreen : AppColors.error,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 3),
              Expanded(
                child: Text(
                  product.stockQuantity > 0 ? '${lang.t('inStock')} (${product.stockQuantity})' : lang.t('outOfStock'),
                  style: AppTextStyles.bodySmall.copyWith(
                    color: product.stockQuantity > 0 ? AppColors.oliveGreen : AppColors.error,
                    fontSize: 10,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ─── GOVERNMENT SCHEMES CAROUSEL ─────────────────────────────────────────

  Widget _buildGovernmentSchemes() {
    final lang = LanguageProvider.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 16, 14, 10),
          child: Row(
            children: [
              const Icon(Icons.account_balance_rounded, color: AppColors.terracotta, size: 20),
              const SizedBox(width: 8),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    lang.t('schemesForYourArt'),
                    maxLines: 1,
                    softWrap: false,
                    style: AppTextStyles.titleMedium.copyWith(
                      fontWeight: FontWeight.bold,
                      color: AppColors.charcoal,
                      fontSize: 16,
                    ),
                  ),
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: () => Navigator.pushNamed(context, AppRoutes.schemesEvents),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(lang.t('viewAll'), style: AppTextStyles.bodyMedium.copyWith(
                      color: AppColors.terracotta, fontWeight: FontWeight.w600, fontSize: 13,
                    )),
                    const Icon(Icons.chevron_right_rounded, size: 16, color: AppColors.terracotta),
                  ],
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 180,
          child: PageView.builder(
            controller: _schemePageController,
            itemCount: _schemeImages.length,
            onPageChanged: (i) => setState(() => _schemePage = i),
            itemBuilder: (_, i) {
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: GestureDetector(
                  onTap: () => Navigator.pushNamed(context, AppRoutes.schemesEvents),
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
                        _schemeImages[i],
                        width: double.infinity,
                        height: 180,
                        fit: BoxFit.fitWidth,
                        errorBuilder: (_, __, ___) => Container(
                          width: double.infinity,
                          height: 180,
                          decoration: BoxDecoration(
                            color: AppColors.terracotta,
                            borderRadius: BorderRadius.circular(AppDimensions.radiusLG),
                          ),
                          child: Icon(
                            Icons.account_balance_rounded,
                            size: 48,
                            color: AppColors.cream.withValues(alpha: 0.6),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(_schemeImages.length, (i) {
            final active = i == _schemePage;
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
    );
  }

  // ─── UPCOMING EXHIBITIONS ─────────────────────────────────────────────────

  Widget _buildUpcomingExhibitions() {
    final lang = LanguageProvider.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 16, 14, 10),
          child: Row(
            children: [
              const Icon(Icons.event_rounded, color: AppColors.mustardGold, size: 20),
              const SizedBox(width: 8),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    lang.t('upcomingExhibitions'),
                    maxLines: 1,
                    softWrap: false,
                    style: AppTextStyles.titleMedium.copyWith(
                      fontWeight: FontWeight.bold,
                      color: AppColors.charcoal,
                      fontSize: 16,
                    ),
                  ),
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: () => Navigator.pushNamed(context, AppRoutes.schemesEvents, arguments: 1),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(lang.t('viewAll'), style: AppTextStyles.bodyMedium.copyWith(
                      color: AppColors.terracotta, fontWeight: FontWeight.w600, fontSize: 13,
                    )),
                    const Icon(Icons.chevron_right_rounded, size: 16, color: AppColors.terracotta),
                  ],
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 180,
          child: PageView.builder(
            controller: _exhibitionPageController,
            itemCount: _exhibitionImages.length,
            onPageChanged: (i) => setState(() => _exhibitionPage = i),
            itemBuilder: (_, i) {
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: GestureDetector(
                  onTap: () => Navigator.pushNamed(context, AppRoutes.schemesEvents, arguments: 1),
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
                        _exhibitionImages[i],
                        width: double.infinity,
                        height: 180,
                        fit: BoxFit.fitWidth,
                        errorBuilder: (_, __, ___) => Container(
                          width: double.infinity,
                          height: 180,
                          decoration: BoxDecoration(
                            color: AppColors.mustardGold,
                            borderRadius: BorderRadius.circular(AppDimensions.radiusLG),
                          ),
                          child: Icon(
                            Icons.event_rounded,
                            size: 48,
                            color: AppColors.cream.withValues(alpha: 0.6),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(_exhibitionImages.length, (i) {
            final active = i == _exhibitionPage;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              margin: const EdgeInsets.symmetric(horizontal: 4),
              width: active ? 20 : 8,
              height: 8,
              decoration: BoxDecoration(
                color: active ? AppColors.mustardGold : AppColors.border,
                borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
              ),
            );
          }),
        ),
      ],
    );
  }

  // ─── LANGUAGE SHEET ──────────────────────────────────────────────────────

  void _showLanguageSheet(BuildContext ctx) {
    DualLanguageSelectorSheet.show(ctx);
  }

  // ─── BOTTOM NAV ────────────────────────────────────────────────────────────

  Widget _buildBottomNav() {
    final lang = LanguageProvider.of(context);
    return RackAIBottomNavigation(
      currentIndex: _currentNavIndex,
      onTap: (index) {
        setState(() => _currentNavIndex = index);
      },
      items: [
        RackAIBottomNavItem(
          icon: Icons.dashboard_outlined,
          activeIcon: Icons.dashboard_rounded,
          label: lang.t('navHome'),
        ),
        RackAIBottomNavItem(
          icon: Icons.inventory_2_outlined,
          activeIcon: Icons.inventory_2_rounded,
          label: lang.t('myCatalogues'),
        ),
        RackAIBottomNavItem(
          icon: Icons.lightbulb_outline,
          activeIcon: Icons.lightbulb_rounded,
          label: lang.t('schemes'),
        ),
        RackAIBottomNavItem(
          icon: Icons.person_outline,
          activeIcon: Icons.person_rounded,
          label: lang.t('navProfile'),
        ),
      ],
      centerButton: RackAICenterButton(
        icon: Icons.camera_alt_rounded,
        label: lang.t('add'),
        onTap: () => Navigator.pushNamed(context, AppRoutes.artisanAddProduct),
      ),
    );
  }
}

class _StatItem {
  final IconData icon;
  final Color color;
  final String value;
  final String label;
  final Color cardColor;
  const _StatItem(this.icon, this.color, this.value, this.label, this.cardColor);
}
