import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../core/localization/language_provider.dart';

class HastKalaBottomNavItem {
  const HastKalaBottomNavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
}

class HastKalaCenterButton {
  const HastKalaCenterButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
}

class HastKalaBottomNavigation extends StatelessWidget {
  const HastKalaBottomNavigation({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.items,
    this.centerButton,
    this.selectedNavIndex,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;
  final List<HastKalaBottomNavItem> items;
  final HastKalaCenterButton? centerButton;

  /// When set, this index is used for highlighting nav items instead of [currentIndex].
  /// Useful when a center button occupies a screen slot that doesn't correspond to any nav item.
  /// Pass -1 or null to deselect all nav items (e.g. when center button screen is active).
  final int? selectedNavIndex;

  bool get hasCenterButton => centerButton != null;

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.of(context).viewPadding.bottom;
    final centerOverhang = hasCenterButton ? 20.0 : 0.0;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 8 + bottomPadding),
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.bottomCenter,
        children: [
          Container(
            margin: EdgeInsets.only(top: centerOverhang),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border, width: 1.4),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.22),
                  blurRadius: 26,
                  spreadRadius: 1,
                  offset: const Offset(0, 10),
                ),
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.10),
                  blurRadius: 6,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: _buildItems(),
            ),
          ),
          if (hasCenterButton) _buildFloatingCenterButton(),
        ],
      ),
    );
  }

  List<Widget> _buildItems() {
    if (!hasCenterButton) {
      return List.generate(items.length, (index) {
        return Expanded(child: _buildNavItem(index));
      });
    }

    final half = items.length ~/ 2;
    final leftItems = <Widget>[];
    for (var i = 0; i < half; i++) {
      leftItems.add(Expanded(child: _buildNavItem(i)));
    }

    final rightItems = <Widget>[];
    for (var i = half; i < items.length; i++) {
      rightItems.add(Expanded(child: _buildNavItem(i)));
    }

    return [
      ...leftItems,
      const SizedBox(width: 78),
      ...rightItems,
    ];
  }

  Widget _buildNavItem(int index) {
    final effectiveIndex = selectedNavIndex ?? currentIndex;
    final isSelected = effectiveIndex == index;
    final item = items[index];

    return GestureDetector(
      onTap: () => onTap(index),
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.all(7),
            decoration: isSelected
                ? BoxDecoration(
                    color: AppColors.terracotta.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  )
                : null,
            child: Icon(
              isSelected ? item.activeIcon : item.icon,
              size: item.icon == Icons.home_outlined ? 28 : 25,
              color: isSelected ? AppColors.terracotta : AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            item.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              color: isSelected ? AppColors.terracotta : AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFloatingCenterButton() {
    final btn = centerButton!;
    final isCameraButton = btn.icon == Icons.camera_alt_rounded;
    return Positioned(
      top: -4,
      child: GestureDetector(
        onTap: btn.onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: isCameraButton ? 58 : 54,
              height: isCameraButton ? 58 : 54,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [AppColors.terracotta, AppColors.brown],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: AppColors.terracotta.withValues(alpha: 0.45),
                    blurRadius: 20,
                    spreadRadius: 1,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Icon(btn.icon, size: isCameraButton ? 30 : 26, color: Colors.white),
            ),
            const SizedBox(height: 3),
            Text(
              btn.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: AppColors.terracotta,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

abstract class HastKalaNavItems {
  static List<HastKalaBottomNavItem> artisan(BuildContext context) {
    final lang = LanguageProvider.of(context);
    return [
      HastKalaBottomNavItem(
        icon: Icons.home_outlined,
        activeIcon: Icons.home_rounded,
        label: lang.t('navHome'),
      ),
      HastKalaBottomNavItem(
        icon: Icons.festival_outlined,
        activeIcon: Icons.festival_rounded,
        label: lang.t('navSchemes'),
      ),
      HastKalaBottomNavItem(
        icon: Icons.inventory_2_outlined,
        activeIcon: Icons.inventory_2_rounded,
        label: lang.t('navProducts'),
      ),
      HastKalaBottomNavItem(
        icon: Icons.person_outline,
        activeIcon: Icons.person_rounded,
        label: lang.t('navProfile'),
      ),
    ];
  }

  static List<HastKalaBottomNavItem> artisanLegacy(BuildContext context) {
    final lang = LanguageProvider.of(context);
    return [
      HastKalaBottomNavItem(
        icon: Icons.home_outlined,
        activeIcon: Icons.home_rounded,
        label: lang.t('navHome'),
      ),
      HastKalaBottomNavItem(
        icon: Icons.inventory_2_outlined,
        activeIcon: Icons.inventory_2_rounded,
        label: lang.t('navProducts'),
      ),
      HastKalaBottomNavItem(
        icon: Icons.receipt_long_outlined,
        activeIcon: Icons.receipt_long_rounded,
        label: lang.t('navOrders'),
      ),
      HastKalaBottomNavItem(
        icon: Icons.person_outline,
        activeIcon: Icons.person_rounded,
        label: lang.t('navProfile'),
      ),
    ];
  }

  static List<HastKalaBottomNavItem> b2b(BuildContext context) {
    final lang = LanguageProvider.of(context);
    return [
      HastKalaBottomNavItem(
        icon: Icons.home_outlined,
        activeIcon: Icons.home_rounded,
        label: lang.t('navHome'),
      ),
      HastKalaBottomNavItem(
        icon: Icons.explore_outlined,
        activeIcon: Icons.explore_rounded,
        label: lang.t('navExplore'),
      ),
      HastKalaBottomNavItem(
        icon: Icons.forum_outlined,
        activeIcon: Icons.forum_rounded,
        label: lang.t('navEnquiries'),
      ),
      HastKalaBottomNavItem(
        icon: Icons.person_outline,
        activeIcon: Icons.person_rounded,
        label: lang.t('navProfile'),
      ),
    ];
  }

  static List<HastKalaBottomNavItem> buyer(BuildContext context) {
    final lang = LanguageProvider.of(context);
    return [
      HastKalaBottomNavItem(
        icon: Icons.home_outlined,
        activeIcon: Icons.home_rounded,
        label: lang.t('navHome'),
      ),
      HastKalaBottomNavItem(
        icon: Icons.explore_outlined,
        activeIcon: Icons.explore_rounded,
        label: lang.t('navExplore'),
      ),
      HastKalaBottomNavItem(
        icon: Icons.shopping_cart_outlined,
        activeIcon: Icons.shopping_cart_rounded,
        label: lang.t('navCart'),
      ),
      HastKalaBottomNavItem(
        icon: Icons.receipt_long_outlined,
        activeIcon: Icons.receipt_long_rounded,
        label: lang.t('navOrders'),
      ),
      HastKalaBottomNavItem(
        icon: Icons.person_outline,
        activeIcon: Icons.person_rounded,
        label: lang.t('navProfile'),
      ),
    ];
  }
}
