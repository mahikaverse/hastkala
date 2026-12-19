import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimensions.dart';

class SkeletonBox extends StatelessWidget {
  const SkeletonBox({
    super.key,
    this.width,
    required this.height,
    this.borderRadius = AppDimensions.radiusSM,
  });

  final double? width;
  final double height;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: AppColors.warmBeige.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(borderRadius),
      ),
    );
  }
}

class OverviewCardsSkeleton extends StatelessWidget {
  const OverviewCardsSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: List.generate(
        3,
        (i) => Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: i < 2 ? AppDimensions.sm : 0),
            child: Container(
              padding: const EdgeInsets.all(AppDimensions.md),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
                border: Border.all(color: AppColors.borderLight),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonBox(width: 48, height: 18),
                  SizedBox(height: AppDimensions.sm),
                  SkeletonBox(width: 72, height: 12),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class MaterialCardSkeleton extends StatelessWidget {
  const MaterialCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppDimensions.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SkeletonBox(width: 68, height: 68),
          SizedBox(width: AppDimensions.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonBox(width: 140, height: 16),
                SizedBox(height: AppDimensions.sm),
                SkeletonBox(width: 180, height: 14),
                SizedBox(height: AppDimensions.xs),
                SkeletonBox(width: 120, height: 12),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class ListSkeletonView extends StatelessWidget {
  const ListSkeletonView({
    super.key,
    this.showOverview = false,
    this.itemCount = 4,
  });

  final bool showOverview;
  final int itemCount;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(AppDimensions.lg),
      children: [
        if (showOverview) ...[
          const OverviewCardsSkeleton(),
          const SizedBox(height: AppDimensions.lg),
        ],
        ...List.generate(
          itemCount,
          (_) => const Padding(
            padding: EdgeInsets.only(bottom: AppDimensions.md),
            child: MaterialCardSkeleton(),
          ),
        ),
      ],
    );
  }
}
