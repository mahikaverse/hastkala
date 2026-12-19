import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/widgets/app_button.dart';
import '../../models/circular_material.dart';
import '../../models/material_pool.dart';
import '../../services/circular_exchange_service.dart';
import '../widgets/circular_skeletons.dart';
import 'pool_detail_screen.dart';

class MaterialPoolsScreen extends StatefulWidget {
  const MaterialPoolsScreen({super.key, this.service});

  final CircularExchangeService? service;

  @override
  State<MaterialPoolsScreen> createState() => _MaterialPoolsScreenState();
}

class _MaterialPoolsScreenState extends State<MaterialPoolsScreen> {
  late final CircularExchangeService _service;
  final TextEditingController _locationFilterController = TextEditingController();

  List<MaterialPool> _pools = [];
  bool _isLoading = true;
  bool _showFilters = false;
  String? _error;

  String? _selectedCategory;
  String? _selectedUnit;
  String? _selectedColourType;
  String? _selectedColour;

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? CircularExchangeService();
    _loadPools();
  }

  @override
  void dispose() {
    _locationFilterController.dispose();
    super.dispose();
  }

  Future<void> _loadPools() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final list = await _service.getMaterialPools(
        materialCategory: _selectedCategory,
        location: _locationFilterController.text.trim(),
        unit: _selectedUnit,
        colourType: _selectedColourType,
        colour: _selectedColour,
      );
      if (!mounted) return;
      setState(() {
        _pools = list;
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
        _error = 'Could not load material pools.';
        _isLoading = false;
      });
    }
  }

  void _clearFilters() {
    setState(() {
      _selectedCategory = null;
      _selectedUnit = null;
      _selectedColourType = null;
      _selectedColour = null;
      _locationFilterController.clear();
    });
    _loadPools();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Material Pools'),
      ),
      body: Column(
        children: [
          _buildDigitalPoolBanner(),
          _buildFilterBar(),
          Expanded(child: _buildBody()),
        ],
      ),
    );
  }

  Widget _buildDigitalPoolBanner() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(
        AppDimensions.lg,
        AppDimensions.md,
        AppDimensions.lg,
        0,
      ),
      padding: const EdgeInsets.all(AppDimensions.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(AppDimensions.sm),
            decoration: BoxDecoration(
              color: AppColors.oliveGreen.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(AppDimensions.radiusSM),
            ),
            child: const Icon(
              Icons.hub_outlined,
              color: AppColors.oliveGreen,
              size: 20,
            ),
          ),
          const SizedBox(width: AppDimensions.md),
          Expanded(
            child: Text(
              'Digital Pool: Combined available quantities grouped by material, area, and unit. Materials remain with their respective artisans.',
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  int get _activeFilterCount {
    var count = 0;
    if (_selectedCategory != null) count++;
    if (_selectedUnit != null) count++;
    if (_selectedColourType != null) count++;
    if (_selectedColour != null) count++;
    return count;
  }

  Widget _buildFilterBar() {
    final filterCount = _activeFilterCount;
    final hasFilters =
        filterCount > 0 || _locationFilterController.text.trim().isNotEmpty;

    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppDimensions.lg,
        AppDimensions.md,
        AppDimensions.lg,
        AppDimensions.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(
              horizontal: AppDimensions.md,
              vertical: AppDimensions.sm,
            ),
            decoration: BoxDecoration(
              color: AppColors.oliveGreen.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(AppDimensions.radiusSM),
              border: Border.all(
                color: AppColors.oliveGreen.withValues(alpha: 0.2),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.hub_outlined,
                  size: 18,
                  color: AppColors.oliveGreen,
                ),
                const SizedBox(width: AppDimensions.sm),
                Expanded(
                  child: Text(
                    'Bulk-Ready Material Lots • Grouped by fabric, colour & area (materials stay with artisans)',
                    style: AppTextStyles.labelSmall.copyWith(
                      color: AppColors.charcoal,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppDimensions.sm),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _locationFilterController,
                  decoration: InputDecoration(
                    hintText: 'Filter by area or city...',
                    prefixIcon: const Icon(
                      Icons.location_on_outlined,
                      size: 18,
                      color: AppColors.textSecondary,
                    ),
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.search_rounded, size: 20),
                      onPressed: _loadPools,
                    ),
                    fillColor: AppColors.surface,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: AppDimensions.md,
                      vertical: AppDimensions.sm,
                    ),
                  ),
                  onSubmitted: (_) => _loadPools(),
                ),
              ),
              const SizedBox(width: AppDimensions.sm),
              InkWell(
                onTap: () => setState(() => _showFilters = !_showFilters),
                borderRadius: BorderRadius.circular(AppDimensions.radiusSM),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppDimensions.md,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: (_showFilters || filterCount > 0)
                        ? AppColors.terracotta.withValues(alpha: 0.12)
                        : AppColors.surface,
                    borderRadius: BorderRadius.circular(AppDimensions.radiusSM),
                    border: Border.all(
                      color: (_showFilters || filterCount > 0)
                          ? AppColors.terracotta
                          : AppColors.borderLight,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.tune_rounded,
                        size: 18,
                        color: (_showFilters || filterCount > 0)
                            ? AppColors.terracotta
                            : AppColors.charcoal,
                      ),
                      if (filterCount > 0) ...[
                        const SizedBox(width: 4),
                        Text(
                          '$filterCount',
                          style: AppTextStyles.labelSmall.copyWith(
                            color: AppColors.terracotta,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (_showFilters) ...[
            const SizedBox(height: AppDimensions.sm),
            Row(
            children: [
              Expanded(
                flex: 3,
                child: DropdownButtonFormField<String?>(
                  initialValue: _selectedCategory,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    hintText: 'All Categories',
                    fillColor: AppColors.surface,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: AppDimensions.md,
                      vertical: AppDimensions.sm,
                    ),
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('All Categories'),
                    ),
                    ...CircularMaterial.categories.map(
                      (c) => DropdownMenuItem<String?>(
                        value: c,
                        child: Text(c, overflow: TextOverflow.ellipsis),
                      ),
                    ),
                  ],
                  onChanged: (val) {
                    setState(() => _selectedCategory = val);
                    _loadPools();
                  },
                ),
              ),
              const SizedBox(width: AppDimensions.sm),
              Expanded(
                flex: 2,
                child: DropdownButtonFormField<String?>(
                  initialValue: _selectedUnit,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    hintText: 'All Units',
                    fillColor: AppColors.surface,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: AppDimensions.md,
                      vertical: AppDimensions.sm,
                    ),
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('All Units'),
                    ),
                    ...CircularMaterial.units.map(
                      (u) => DropdownMenuItem<String?>(value: u, child: Text(u)),
                    ),
                  ],
                  onChanged: (val) {
                    setState(() => _selectedUnit = val);
                    _loadPools();
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: AppDimensions.sm),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String?>(
                  initialValue: _selectedColourType,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    fillColor: AppColors.surface,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: AppDimensions.md,
                      vertical: AppDimensions.sm,
                    ),
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('All Colour Types'),
                    ),
                    ...CircularMaterial.colourTypes.map(
                      (t) => DropdownMenuItem<String?>(value: t, child: Text(t)),
                    ),
                  ],
                  onChanged: (val) {
                    setState(() => _selectedColourType = val);
                    _loadPools();
                  },
                ),
              ),
              const SizedBox(width: AppDimensions.sm),
              Expanded(
                child: DropdownButtonFormField<String?>(
                  initialValue: _selectedColour,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    fillColor: AppColors.surface,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: AppDimensions.md,
                      vertical: AppDimensions.sm,
                    ),
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('All Colours'),
                    ),
                    const DropdownMenuItem<String?>(
                      value: 'Pure White',
                      child: Text('Pure White'),
                    ),
                    ...CircularMaterial.colourOptions.map(
                      (c) => DropdownMenuItem<String?>(value: c, child: Text(c)),
                    ),
                  ],
                  onChanged: (val) {
                    setState(() => _selectedColour = val);
                    _loadPools();
                  },
                ),
              ),
            ],
          ),
            if (hasFilters)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: _clearFilters,
                  child: const Text('Clear all filters'),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const ListSkeletonView(itemCount: 4);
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
                onPressed: _loadPools,
              ),
            ],
          ),
        ),
      );
    }

    if (_pools.isEmpty) {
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
                  Icons.hub_outlined,
                  size: 44,
                  color: AppColors.oliveGreen,
                ),
              ),
              const SizedBox(height: AppDimensions.lg),
              Text(
                'No matching material pools found',
                style: AppTextStyles.titleMedium.copyWith(
                  fontWeight: FontWeight.w600,
                  color: AppColors.charcoal,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppDimensions.sm),
              Text(
                'Active leftover materials with the same category, area, condition, and unit appear here automatically.',
                style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.textSecondary,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      color: AppColors.terracotta,
      onRefresh: _loadPools,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(
          AppDimensions.lg,
          AppDimensions.sm,
          AppDimensions.lg,
          AppDimensions.xxl,
        ),
        itemCount: _pools.length,
        separatorBuilder: (_, _) => const SizedBox(height: AppDimensions.md),
        itemBuilder: (_, index) {
          final pool = _pools[index];
          return _PoolCard(
            pool: pool,
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => PoolDetailScreen(
                    poolSummary: pool,
                    service: _service,
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _PoolCard extends StatelessWidget {
  const _PoolCard({required this.pool, required this.onTap});

  final MaterialPool pool;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final condText = pool.conditionDistribution.entries
        .map((e) => '${e.key}: ${e.value}')
        .join(', ');

    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
        child: Container(
          padding: const EdgeInsets.all(AppDimensions.lg),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
            border: Border.all(color: AppColors.borderLight),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      pool.title,
                      style: AppTextStyles.titleMedium.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.charcoal,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppDimensions.sm,
                      vertical: 3,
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
              const SizedBox(height: AppDimensions.sm),
              Text(
                'Combined Available Quantity: ${pool.formattedTotalQuantity}',
                style: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.brown,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (pool.formattedColourSummary.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  pool.formattedColourSummary,
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.terracotta,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: AppDimensions.xs),
              Text(
                'Contributors: ${pool.contributorCount} artisan${pool.contributorCount == 1 ? '' : 's'} • ${pool.listingCount} listing${pool.listingCount == 1 ? '' : 's'}',
                style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              if (condText.isNotEmpty) ...[
                const SizedBox(height: AppDimensions.xs),
                Text(
                  'Condition: $condText',
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
              if (pool.contributorsPreview.isNotEmpty) ...[
                const SizedBox(height: AppDimensions.sm),
                const Divider(),
                const SizedBox(height: AppDimensions.xs),
                ...pool.contributorsPreview.map(
                  (c) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          c.contributorLabel,
                          style: AppTextStyles.bodySmall.copyWith(
                            color: AppColors.charcoal,
                          ),
                        ),
                        Text(
                          c.formattedQuantity,
                          style: AppTextStyles.bodySmall.copyWith(
                            color: AppColors.brown,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
