import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/widgets/app_button.dart';
import '../../models/exchange_models.dart';
import '../../services/circular_exchange_service.dart';
import '../widgets/circular_skeletons.dart';

class CircularImpactScreen extends StatefulWidget {
  const CircularImpactScreen({super.key, this.service});

  final CircularExchangeService? service;

  @override
  State<CircularImpactScreen> createState() => _CircularImpactScreenState();
}

class _CircularImpactScreenState extends State<CircularImpactScreen> {
  late final CircularExchangeService _service;
  ArtisanImpact? _impact;
  List<MonthlyImpactItem> _monthly = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? CircularExchangeService();
    _loadImpact();
  }

  Future<void> _loadImpact() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        _service.getMyImpact(),
        _service.getMonthlyImpact(),
      ]);
      if (!mounted) return;
      setState(() {
        _impact = results[0] as ArtisanImpact;
        _monthly = results[1] as List<MonthlyImpactItem>;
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
        _error = 'Could not load circular impact metrics.';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('My Circular Impact')),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const ListSkeletonView(showOverview: true, itemCount: 3);
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppDimensions.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _error!,
                style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppDimensions.lg),
              AppButton(label: 'Retry', width: 140, onPressed: _loadImpact),
            ],
          ),
        ),
      );
    }

    final impact = _impact!;
    if (impact.completedExchanges == 0) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppDimensions.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(AppDimensions.lg),
                decoration: BoxDecoration(
                  color: AppColors.oliveGreen.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.eco_outlined,
                  size: 44,
                  color: AppColors.oliveGreen,
                ),
              ),
              const SizedBox(height: AppDimensions.lg),
              Text(
                'No completed exchanges yet',
                style: AppTextStyles.titleMedium.copyWith(
                  fontWeight: FontWeight.w600,
                  color: AppColors.charcoal,
                ),
              ),
              const SizedBox(height: AppDimensions.sm),
              Text(
                'Your impact metrics update automatically once an exchange is confirmed as Completed.',
                style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      color: AppColors.terracotta,
      onRefresh: _loadImpact,
      child: ListView(
        padding: const EdgeInsets.all(AppDimensions.lg),
        children: [
          Row(
            children: [
              Expanded(
                child: _MetricCard(
                  label: 'Completed Exchanges',
                  value: '${impact.completedExchanges}',
                  color: AppColors.oliveGreen,
                ),
              ),
              const SizedBox(width: AppDimensions.sm),
              Expanded(
                child: _MetricCard(
                  label: 'Materials Reused',
                  value: ArtisanImpact.formatUnitTotals(impact.materialsReused),
                  color: AppColors.terracotta,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppDimensions.sm),
          Row(
            children: [
              Expanded(
                child: _MetricCard(
                  label: 'Materials Shared',
                  value: ArtisanImpact.formatUnitTotals(impact.materialsShared),
                  color: AppColors.brown,
                ),
              ),
              const SizedBox(width: AppDimensions.sm),
              Expanded(
                child: _MetricCard(
                  label: 'Materials Received',
                  value: ArtisanImpact.formatUnitTotals(impact.materialsReceived),
                  color: AppColors.mustardGoldDark,
                ),
              ),
            ],
          ),
          if (impact.categories.isNotEmpty) ...[
            const SizedBox(height: AppDimensions.lg),
            _SectionCard(
              title: 'By Material Category',
              children: impact.categories
                  .map(
                    (c) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '${c.materialCategory} (${c.exchangeCount})',
                            style: AppTextStyles.bodyMedium.copyWith(
                              color: AppColors.charcoal,
                            ),
                          ),
                          Text(
                            c.formatted,
                            style: AppTextStyles.bodyMedium.copyWith(
                              color: AppColors.brown,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
          if (_monthly.isNotEmpty) ...[
            const SizedBox(height: AppDimensions.lg),
            _SectionCard(
              title: 'Monthly Completed Quantity',
              children: _monthly
                  .map(
                    (m) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '${m.month} (${m.exchangeCount} exchange${m.exchangeCount == 1 ? '' : 's'})',
                            style: AppTextStyles.bodyMedium.copyWith(
                              color: AppColors.charcoal,
                            ),
                          ),
                          Text(
                            m.formatted,
                            style: AppTextStyles.bodyMedium.copyWith(
                              color: AppColors.oliveGreen,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
          const SizedBox(height: AppDimensions.lg),
          Container(
            padding: const EdgeInsets.all(AppDimensions.md),
            decoration: BoxDecoration(
              color: AppColors.warmBeige.withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
              border: Border.all(color: AppColors.borderLight),
            ),
            child: Text(
              impact.methodologyNote,
              style: AppTextStyles.caption.copyWith(color: AppColors.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppDimensions.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: AppTextStyles.titleMedium.copyWith(
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          const SizedBox(height: AppDimensions.xs),
          Text(
            label,
            style: AppTextStyles.labelSmall.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppDimensions.lg),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: AppTextStyles.titleMedium.copyWith(
              fontWeight: FontWeight.w700,
              color: AppColors.charcoal,
            ),
          ),
          const SizedBox(height: AppDimensions.sm),
          ...children,
        ],
      ),
    );
  }
}
