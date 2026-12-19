import 'package:flutter/material.dart';

import '../../../../app/router.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/widgets/adaptive_product_image.dart';
import '../../../../core/widgets/app_button.dart';
import '../../models/circular_material.dart';
import '../../models/exchange_models.dart';
import '../../services/circular_exchange_service.dart';
import '../../services/circular_location_service.dart';
import '../widgets/circular_skeletons.dart';
import 'nearby_material_detail_screen.dart';

class NearbyMaterialsScreen extends StatefulWidget {
  const NearbyMaterialsScreen({
    super.key,
    this.service,
    this.locationService,
    this.useGpsOnStart = true,
  });

  final CircularExchangeService? service;
  final CircularLocationService? locationService;
  final bool useGpsOnStart;

  @override
  State<NearbyMaterialsScreen> createState() => _NearbyMaterialsScreenState();
}

class _NearbyMaterialsScreenState extends State<NearbyMaterialsScreen> {
  static const List<double> _radiusOptions = [2, 5, 10, 25, 50];

  late final CircularExchangeService _service;
  late final CircularLocationService _locationService;
  final TextEditingController _searchController = TextEditingController();

  List<NearbyMaterial> _materials = [];
  List<NearbyLocalityGroup> _groups = [];
  bool _isLoading = true;
  bool _groupByLocality = true;
  bool _showFilters = false;
  String? _error;

  CapturedLocation? _userLocation;
  double _selectedRadiusKm = 10;
  String? _selectedCategory;
  String? _selectedCondition;
  String? _selectedUnit;
  String? _selectedColourType;
  String? _selectedColour;

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? CircularExchangeService();
    _locationService = widget.locationService ?? CircularLocationService();
    _initAndLoad();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _initAndLoad() async {
    if (widget.useGpsOnStart) {
      final loc = await _locationService.captureCurrentLocation();
      if (mounted) {
        setState(() => _userLocation = loc);
      }
    }
    await _loadNearby();
  }

  Future<void> _loadNearby() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final loc = _userLocation;
      final res = await _service.getNearbyMaterialsWithGroups(
        lat: loc?.hasCoordinates == true ? loc!.latitude : null,
        lng: loc?.hasCoordinates == true ? loc!.longitude : null,
        radiusKm: _selectedRadiusKm,
        materialCategory: _selectedCategory,
        condition: _selectedCondition,
        unit: _selectedUnit,
        colourType: _selectedColourType,
        colour: _selectedColour,
        search: _searchController.text.trim(),
      );
      if (!mounted) return;
      setState(() {
        _materials = res.materials;
        _groups = res.groups;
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
        _error = 'Could not load nearby materials.';
        _isLoading = false;
      });
    }
  }

  void _clearFilters() {
    setState(() {
      _selectedCategory = null;
      _selectedCondition = null;
      _selectedUnit = null;
      _selectedColourType = null;
      _selectedColour = null;
      _searchController.clear();
    });
    _loadNearby();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Nearby Materials'),
        actions: [
          IconButton(
            tooltip: _groupByLocality ? 'List View' : 'Group by Locality',
            icon: Icon(
              _groupByLocality
                  ? Icons.view_list_rounded
                  : Icons.location_city_outlined,
            ),
            onPressed: () =>
                setState(() => _groupByLocality = !_groupByLocality),
          ),
          IconButton(
            tooltip: 'Requests',
            icon: const Icon(Icons.inbox_outlined),
            onPressed: () => Navigator.pushNamed(
              context,
              AppRoutes.circularExchangeRequests,
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          _buildLocationBanner(),
          _buildRadiusSelector(),
          _buildFilters(),
          Expanded(child: _buildBody()),
        ],
      ),
    );
  }

  Widget _buildLocationBanner() {
    final loc = _userLocation;
    if (loc == null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(
          AppDimensions.lg,
          AppDimensions.sm,
          AppDimensions.lg,
          0,
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppDimensions.md,
            vertical: AppDimensions.xs,
          ),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppDimensions.radiusSM),
            border: Border.all(color: AppColors.borderLight),
          ),
          child: Row(
            children: [
              const Icon(Icons.my_location_rounded,
                  size: 16, color: AppColors.oliveGreen),
              const SizedBox(width: AppDimensions.sm),
              Expanded(
                child: Text(
                  'Tap Detect GPS to sort materials by distance',
                  style: AppTextStyles.bodySmall
                      .copyWith(color: AppColors.textSecondary),
                ),
              ),
              TextButton(
                onPressed: _initAndLoad,
                style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                child: const Text('Detect GPS'),
              ),
            ],
          ),
        ),
      );
    }

    if (loc.hasError) {
      return Container(
        width: double.infinity,
        margin: const EdgeInsets.fromLTRB(
          AppDimensions.lg,
          AppDimensions.sm,
          AppDimensions.lg,
          0,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: AppDimensions.md,
          vertical: AppDimensions.xs,
        ),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppDimensions.radiusSM),
          border: Border.all(color: AppColors.error.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            const Icon(Icons.location_off_outlined,
                size: 18, color: AppColors.error),
            const SizedBox(width: AppDimensions.sm),
            Expanded(
              child: Text(
                loc.error!,
                style: AppTextStyles.bodySmall.copyWith(color: AppColors.brown),
              ),
            ),
            TextButton(
              onPressed: _initAndLoad,
              style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    if (loc.hasCoordinates) {
      return Container(
        width: double.infinity,
        margin: const EdgeInsets.fromLTRB(
          AppDimensions.lg,
          AppDimensions.sm,
          AppDimensions.lg,
          0,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: AppDimensions.md,
          vertical: AppDimensions.xs,
        ),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppDimensions.radiusSM),
          border: Border.all(
            color: AppColors.oliveGreen.withValues(alpha: 0.35),
          ),
        ),
        child: Row(
          children: [
            const Icon(Icons.my_location_rounded,
                size: 16, color: AppColors.oliveGreen),
            const SizedBox(width: AppDimensions.sm),
            Expanded(
              child: Text(
                'Near: ${loc.formattedLocalityAndPin}',
                style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.oliveGreen,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            TextButton(
              onPressed: _initAndLoad,
              style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
              child: const Text('Refresh'),
            ),
          ],
        ),
      );
    }

    return const SizedBox.shrink();
  }

  Widget _buildRadiusSelector() {
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(
          AppDimensions.lg,
          AppDimensions.sm,
          AppDimensions.lg,
          0,
        ),
        itemCount: _radiusOptions.length,
        separatorBuilder: (_, _) => const SizedBox(width: AppDimensions.xs),
        itemBuilder: (_, idx) {
          final r = _radiusOptions[idx];
          final selected = _selectedRadiusKm == r;
          return ChoiceChip(
            label: Text(
              'Within ${r.toInt()} km',
              style: AppTextStyles.labelSmall.copyWith(
                color: selected ? AppColors.textOnPrimary : AppColors.charcoal,
              ),
            ),
            selected: selected,
            selectedColor: AppColors.terracotta,
            backgroundColor: AppColors.surface,
            onSelected: (val) {
              if (val) {
                setState(() => _selectedRadiusKm = r);
                _loadNearby();
              }
            },
          );
        },
      ),
    );
  }

  int get _activeFilterCount {
    var count = 0;
    if (_selectedCategory != null) count++;
    if (_selectedCondition != null) count++;
    if (_selectedUnit != null) count++;
    if (_selectedColourType != null) count++;
    if (_selectedColour != null) count++;
    return count;
  }

  Widget _buildFilters() {
    final filterCount = _activeFilterCount;
    final hasFilter =
        filterCount > 0 || _searchController.text.trim().isNotEmpty;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppDimensions.lg,
        AppDimensions.sm,
        AppDimensions.lg,
        AppDimensions.sm,
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Search material, locality, or PIN...',
                    prefixIcon: const Icon(Icons.search_rounded, size: 20),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.close_rounded, size: 18),
                            onPressed: () {
                              _searchController.clear();
                              _loadNearby();
                            },
                          )
                        : null,
                    fillColor: AppColors.surface,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: AppDimensions.md,
                      vertical: AppDimensions.sm,
                    ),
                  ),
                  onSubmitted: (_) => _loadNearby(),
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
                    fillColor: AppColors.surface,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: AppDimensions.sm,
                      vertical: AppDimensions.xs,
                    ),
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('All Materials'),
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
                    _loadNearby();
                  },
                ),
              ),
              const SizedBox(width: AppDimensions.sm),
              Expanded(
                flex: 2,
                child: DropdownButtonFormField<String?>(
                  initialValue: _selectedCondition,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    fillColor: AppColors.surface,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: AppDimensions.sm,
                      vertical: AppDimensions.xs,
                    ),
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Condition'),
                    ),
                    ...CircularMaterial.conditions.map(
                      (c) => DropdownMenuItem<String?>(value: c, child: Text(c)),
                    ),
                  ],
                  onChanged: (val) {
                    setState(() => _selectedCondition = val);
                    _loadNearby();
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
                    fillColor: AppColors.surface,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: AppDimensions.sm,
                      vertical: AppDimensions.xs,
                    ),
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Unit'),
                    ),
                    ...CircularMaterial.units.map(
                      (u) => DropdownMenuItem<String?>(value: u, child: Text(u)),
                    ),
                  ],
                  onChanged: (val) {
                    setState(() => _selectedUnit = val);
                    _loadNearby();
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
                      horizontal: AppDimensions.sm,
                      vertical: AppDimensions.xs,
                    ),
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Colour Type'),
                    ),
                    ...CircularMaterial.colourTypes.map(
                      (t) => DropdownMenuItem<String?>(value: t, child: Text(t)),
                    ),
                  ],
                  onChanged: (val) {
                    setState(() => _selectedColourType = val);
                    _loadNearby();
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
                      horizontal: AppDimensions.sm,
                      vertical: AppDimensions.xs,
                    ),
                  ),
                  items: [
                    const DropdownMenuItem<String?>(
                      value: null,
                      child: Text('Colour'),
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
                    _loadNearby();
                  },
                ),
              ),
            ],
          ),
          ],
          if (_showFilters && hasFilter)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _clearFilters,
                child: const Text('Clear Filters'),
              ),
            ),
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
              const Icon(Icons.error_outline_rounded, size: 48, color: AppColors.error),
              const SizedBox(height: AppDimensions.md),
              Text(
                _error!,
                style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppDimensions.lg),
              AppButton(label: 'Retry', width: 140, onPressed: _loadNearby),
            ],
          ),
        ),
      );
    }

    if (_materials.isEmpty) {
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
                  Icons.explore_outlined,
                  size: 44,
                  color: AppColors.oliveGreen,
                ),
              ),
              const SizedBox(height: AppDimensions.lg),
              Text(
                'No nearby materials within ${_selectedRadiusKm.toInt()} km',
                style: AppTextStyles.titleMedium.copyWith(
                  fontWeight: FontWeight.w600,
                  color: AppColors.charcoal,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppDimensions.sm),
              Text(
                'Try increasing the search radius or clearing filters.',
                style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    if (_groupByLocality && _groups.isNotEmpty) {
      return RefreshIndicator(
        color: AppColors.terracotta,
        onRefresh: _loadNearby,
        child: ListView.separated(
          padding: const EdgeInsets.fromLTRB(
            AppDimensions.lg,
            AppDimensions.sm,
            AppDimensions.lg,
            AppDimensions.xxl,
          ),
          itemCount: _groups.length,
          separatorBuilder: (_, _) => const SizedBox(height: AppDimensions.md),
          itemBuilder: (_, idx) => _LocalityGroupCard(
            group: _groups[idx],
            onOpenMaterial: _openMaterialDetail,
          ),
        ),
      );
    }

    return RefreshIndicator(
      color: AppColors.terracotta,
      onRefresh: _loadNearby,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(
          AppDimensions.lg,
          AppDimensions.sm,
          AppDimensions.lg,
          AppDimensions.xxl,
        ),
        itemCount: _materials.length,
        separatorBuilder: (_, _) => const SizedBox(height: AppDimensions.md),
        itemBuilder: (_, index) => _NearbyMaterialCard(
          material: _materials[index],
          onView: () => _openMaterialDetail(_materials[index]),
        ),
      ),
    );
  }

  Future<void> _openMaterialDetail(NearbyMaterial mat) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => NearbyMaterialDetailScreen(
          material: mat,
          service: _service,
        ),
      ),
    );
    if (mounted) _loadNearby();
  }
}

class _LocalityGroupCard extends StatelessWidget {
  const _LocalityGroupCard({
    required this.group,
    required this.onOpenMaterial,
  });

  final NearbyLocalityGroup group;
  final void Function(NearbyMaterial) onOpenMaterial;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
      child: Container(
        padding: const EdgeInsets.all(AppDimensions.md),
        decoration: BoxDecoration(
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
                    group.title,
                    style: AppTextStyles.titleMedium.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.charcoal,
                    ),
                  ),
                ),
                if (group.distanceKm != null)
                  Text(
                    '${group.distanceKm!.toStringAsFixed(1)} km',
                    style: AppTextStyles.labelMedium.copyWith(
                      color: AppColors.oliveGreen,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppDimensions.xs),
            Text(
              'Total Available: ${group.formattedTotalsByUnit}',
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.brown,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '${group.contributorCount} artisan${group.contributorCount == 1 ? '' : 's'} • ${group.listingCount} listing${group.listingCount == 1 ? '' : 's'}',
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: AppDimensions.sm),
            const Divider(),
            ...group.materials.map(
              (m) => InkWell(
                onTap: () => onOpenMaterial(m),
                borderRadius: BorderRadius.circular(AppDimensions.radiusSM),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppDimensions.sm),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${m.materialCategory} – ${m.formattedAvailable}',
                              style: AppTextStyles.titleSmall.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              'Condition: ${m.condition} • ${m.contributorName}',
                              style: AppTextStyles.bodySmall.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded),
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
}

class _NearbyMaterialCard extends StatelessWidget {
  const _NearbyMaterialCard({required this.material, required this.onView});

  final NearbyMaterial material;
  final VoidCallback onView;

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
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (material.imageUrl != null) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppDimensions.radiusSM),
                  child: SizedBox(
                    width: 68,
                    height: 68,
                    child: AdaptiveProductImage(
                      imageUrl: material.imageUrl!,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                const SizedBox(width: AppDimensions.md),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      material.materialCategory,
                      style: AppTextStyles.titleMedium.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.charcoal,
                      ),
                    ),
                    const SizedBox(height: AppDimensions.xs),
                    Text(
                      'Available: ${material.formattedAvailable}',
                      style: AppTextStyles.bodyMedium.copyWith(
                        color: AppColors.brown,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Condition: ${material.condition}',
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    if (material.formattedColourSummary.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        material.formattedColourSummary,
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.terracotta,
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    const SizedBox(height: 2),
                    Text(
                      '${material.generalLocation}${material.formattedDistance.isNotEmpty ? ' • ${material.formattedDistance}' : (material.isDemo ? ' • Distance unavailable (locality/PIN)' : '')}',
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppDimensions.md),
          AppButton(
            label: 'View Material',
            height: AppDimensions.buttonHeightSM,
            onPressed: onView,
          ),
        ],
      ),
    );
  }
}
