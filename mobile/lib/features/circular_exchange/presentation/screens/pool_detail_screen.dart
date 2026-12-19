import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/widgets/app_button.dart';
import '../../models/material_pool.dart';
import '../../services/circular_exchange_service.dart';

class PoolDetailScreen extends StatefulWidget {
  const PoolDetailScreen({
    super.key,
    required this.poolSummary,
    this.service,
  });

  final MaterialPool poolSummary;
  final CircularExchangeService? service;

  @override
  State<PoolDetailScreen> createState() => _PoolDetailScreenState();
}

class _PoolDetailScreenState extends State<PoolDetailScreen> {
  late final CircularExchangeService _service;
  MaterialPoolDetail? _detail;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? CircularExchangeService();
    _loadDetail();
  }

  Future<void> _loadDetail() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final res = await _service.getMaterialPoolDetail(widget.poolSummary.poolId);
      if (!mounted) return;
      setState(() {
        _detail = res;
        _isLoading = false;
      });
    } on CircularExchangeException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load pool details.';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final pool = _detail?.pool ?? widget.poolSummary;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(pool.title),
      ),
      body: _buildBody(pool),
    );
  }

  Widget _buildBody(MaterialPool pool) {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.terracotta),
      );
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppDimensions.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline_rounded,
                size: 48,
                color: AppColors.error,
              ),
              const SizedBox(height: AppDimensions.md),
              Text(
                _error!,
                style: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.textSecondary,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppDimensions.lg),
              AppButton(
                label: 'Retry',
                width: 140,
                onPressed: _loadDetail,
              ),
            ],
          ),
        ),
      );
    }

    final contributors = _detail?.contributors ?? pool.contributorsPreview;

    return RefreshIndicator(
      color: AppColors.terracotta,
      onRefresh: _loadDetail,
      child: ListView(
        padding: const EdgeInsets.all(AppDimensions.lg),
        children: [
          Container(
            padding: const EdgeInsets.all(AppDimensions.lg),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
              border: Border.all(color: AppColors.borderLight),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        pool.materialCategory,
                        style: AppTextStyles.headlineSmall.copyWith(
                          color: AppColors.charcoal,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppDimensions.sm,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.oliveGreen.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(AppDimensions.radiusXS),
                      ),
                      child: Text(
                        'Digital Pool',
                        style: AppTextStyles.labelSmall.copyWith(
                          color: AppColors.oliveGreen,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppDimensions.md),
                _infoRow('Combined Available Quantity', pool.formattedTotalQuantity),
                _infoRow('Area', pool.area),
                _infoRow('Condition (Declared)', pool.condition),
                if (pool.formattedColourSummary.isNotEmpty)
                  _infoRow('Fabric Colour', pool.formattedColourSummary),
                _infoRow(
                  'Contributors',
                  '${pool.contributorCount} artisan${pool.contributorCount == 1 ? '' : 's'}',
                ),
                if (pool.lastUpdatedAt != null)
                  _infoRow('Last Updated', _formatDate(pool.lastUpdatedAt!)),
                const SizedBox(height: AppDimensions.sm),
                Text(
                  pool.aggregationNote,
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppDimensions.lg),
          Text(
            'Individual Contributions',
            style: AppTextStyles.titleMedium.copyWith(
              fontWeight: FontWeight.w700,
              color: AppColors.charcoal,
            ),
          ),
          const SizedBox(height: AppDimensions.sm),
          ...contributors.map(
            (c) => Padding(
              padding: const EdgeInsets.only(bottom: AppDimensions.sm),
              child: Container(
                padding: const EdgeInsets.all(AppDimensions.md),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
                  border: Border.all(color: AppColors.borderLight),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: AppColors.terracotta.withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.person_outline_rounded,
                        color: AppColors.terracotta,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: AppDimensions.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            c.contributorLabel,
                            style: AppTextStyles.titleSmall.copyWith(
                              fontWeight: FontWeight.w700,
                              color: AppColors.charcoal,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${c.generalLocation} • ${c.condition}',
                            style: AppTextStyles.bodySmall.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      c.formattedQuantity,
                      style: AppTextStyles.titleSmall.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.brown,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 170,
            child: Text(
              label,
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.charcoal,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime dt) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final local = dt.toLocal();
    return '${local.day} ${months[local.month - 1]} ${local.year}';
  }
}
