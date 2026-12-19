import 'package:flutter/material.dart';

import '../../../../app/router.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/widgets/app_button.dart';
import '../../services/circular_exchange_service.dart';

class CircularExchangeHomeScreen extends StatelessWidget {
  const CircularExchangeHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    CircularExchangeService().warmUpInventory();
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Circular Exchange'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppDimensions.lg),
          children: [
            _buildPrimaryReportCard(context),
            const SizedBox(height: AppDimensions.xl),
            Text(
              'Manage & Discover Materials',
              style: AppTextStyles.titleMedium.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColors.charcoal,
              ),
            ),
            const SizedBox(height: AppDimensions.md),
            _ActionTile(
              icon: Icons.inventory_2_outlined,
              iconColor: AppColors.terracotta,
              title: 'My Inventory',
              subtitle: 'View and update your reported leftover materials',
              onTap: () => Navigator.pushNamed(
                context,
                AppRoutes.circularExchangeInventory,
              ),
            ),
            const SizedBox(height: AppDimensions.sm),
            _ActionTile(
              icon: Icons.explore_outlined,
              iconColor: AppColors.oliveGreen,
              title: 'Nearby Materials',
              subtitle: 'Find leftover materials near your current location',
              onTap: () => Navigator.pushNamed(
                context,
                AppRoutes.circularExchangeNearby,
              ),
            ),
            const SizedBox(height: AppDimensions.sm),
            _ActionTile(
              icon: Icons.hub_outlined,
              iconColor: AppColors.brown,
              title: 'Material Pool',
              subtitle: 'See combined material availability by area',
              onTap: () => Navigator.pushNamed(
                context,
                AppRoutes.circularExchangePools,
              ),
            ),
            const SizedBox(height: AppDimensions.sm),
            _ActionTile(
              icon: Icons.swap_horiz_rounded,
              iconColor: AppColors.mustardGoldDark,
              title: 'My Exchanges',
              subtitle: 'Track handovers and confirm material receipts',
              onTap: () => Navigator.pushNamed(
                context,
                AppRoutes.circularExchangeExchanges,
              ),
            ),
            const SizedBox(height: AppDimensions.sm),
            _ActionTile(
              icon: Icons.inbox_outlined,
              iconColor: AppColors.terracotta,
              title: 'Requests',
              subtitle: 'Accept incoming requests or check your sent requests',
              onTap: () => Navigator.pushNamed(
                context,
                AppRoutes.circularExchangeRequests,
              ),
            ),
            const SizedBox(height: AppDimensions.sm),
            _ActionTile(
              icon: Icons.eco_outlined,
              iconColor: AppColors.oliveGreen,
              title: 'My Circular Impact',
              subtitle: 'See how much textile material you have reused',
              onTap: () => Navigator.pushNamed(
                context,
                AppRoutes.circularExchangeImpact,
              ),
            ),
            const SizedBox(height: AppDimensions.sm),
            _ActionTile(
              icon: Icons.business_center_outlined,
              iconColor: AppColors.brown,
              title: 'Bulk Buyer – Textile Sourcing',
              subtitle: 'Source leftover fabric in bulk by area & PIN code',
              onTap: () => Navigator.pushNamed(
                context,
                AppRoutes.circularExchangeBulkBuyer,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPrimaryReportCard(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppDimensions.lg),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppDimensions.radiusLG),
        border: Border.all(
          color: AppColors.terracotta.withValues(alpha: 0.35),
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.brown.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppColors.terracotta.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
                ),
                child: const Icon(
                  Icons.mic_rounded,
                  color: AppColors.terracotta,
                  size: 26,
                ),
              ),
              const SizedBox(width: AppDimensions.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Report Leftover Material',
                      style: AppTextStyles.titleLarge.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.charcoal,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Speak in Hindi or English, or fill in simple steps',
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppDimensions.lg),
          AppButton(
            label: 'Report Leftover Material',
            icon: Icons.add_circle_outline_rounded,
            height: AppDimensions.buttonHeightLG,
            onPressed: () => Navigator.pushNamed(
              context,
              AppRoutes.circularExchangeReport,
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
        child: Container(
          padding: const EdgeInsets.all(AppDimensions.md),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
            border: Border.all(color: AppColors.borderLight),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppDimensions.radiusSM),
                ),
                child: Icon(icon, color: iconColor, size: 22),
              ),
              const SizedBox(width: AppDimensions.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTextStyles.titleSmall.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.charcoal,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
