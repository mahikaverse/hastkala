import 'package:flutter/material.dart';

import '../../../../app/router.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/utils/app_notification.dart';
import '../../../../core/widgets/app_button.dart';
import '../../models/bulk_buyer_models.dart';
import '../../models/circular_material.dart';
import '../../services/circular_exchange_service.dart';
import '../../services/circular_location_service.dart';
import '../widgets/circular_skeletons.dart';
import 'bulk_buyer_group_detail_screen.dart';
import 'bulk_cart_screen.dart';
import 'bulk_negotiations_screen.dart';
import 'bulk_sourcing_requests_screen.dart';

class BulkBuyerMarketplaceScreen extends StatefulWidget {
  const BulkBuyerMarketplaceScreen({
    super.key,
    this.service,
    this.locationService,
    this.useGpsOnStart = true,
  });

  final CircularExchangeService? service;
  final CircularLocationService? locationService;
  final bool useGpsOnStart;

  @override
  State<BulkBuyerMarketplaceScreen> createState() =>
      _BulkBuyerMarketplaceScreenState();
}

class _BulkBuyerMarketplaceScreenState
    extends State<BulkBuyerMarketplaceScreen> {
  late final CircularExchangeService _service;
  late final CircularLocationService _locationService;
  final _searchController = TextEditingController();
  final _pincodeController = TextEditingController();
  final _localityController = TextEditingController();
  final _minQtyController = TextEditingController();
  final _maxQtyController = TextEditingController();

  BuyerDashboardSummary _dashboard = const BuyerDashboardSummary();
  List<BuyerAreaGroupSummary> _groups = [];
  bool _isLoading = true;
  bool _showFilters = false;
  bool _savedOnly = false;
  String? _error;

  CapturedLocation? _userLocation;
  double? _selectedRadiusKm;
  String? _selectedCategory;
  String? _selectedColourType;
  String? _selectedColour;
  String? _selectedCondition;
  String? _selectedUnit;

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
    _pincodeController.dispose();
    _localityController.dispose();
    _minQtyController.dispose();
    _maxQtyController.dispose();
    super.dispose();
  }

  Future<void> _initAndLoad() async {
    if (widget.useGpsOnStart) {
      final loc = await _locationService.captureCurrentLocation();
      if (mounted && loc.hasCoordinates) {
        setState(() => _userLocation = loc);
      }
    }
    await _loadMarketplace();
  }

  Future<void> _loadMarketplace() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final res = await _service.getBuyerAreaGroups(
        lat: _userLocation?.hasCoordinates == true
            ? _userLocation!.latitude
            : null,
        lng: _userLocation?.hasCoordinates == true
            ? _userLocation!.longitude
            : null,
        radiusKm: _selectedRadiusKm,
        materialCategory: _selectedCategory,
        colourType: _selectedColourType,
        colour: _selectedColour,
        condition: _selectedCondition,
        unit: _selectedUnit,
        minQuantity: double.tryParse(_minQtyController.text.trim()),
        maxQuantity: double.tryParse(_maxQtyController.text.trim()),
        pincode: _pincodeController.text.trim(),
        locality: _localityController.text.trim(),
        search: _searchController.text.trim(),
      );
      if (!mounted) return;
      setState(() {
        _dashboard = res.dashboard;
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
        _error = 'Could not load Bulk Buyer marketplace.';
        _isLoading = false;
      });
    }
  }

  Future<void> _toggleSaveGroup(BuyerAreaGroupSummary group) async {
    try {
      if (group.isSaved) {
        await _service.removeSavedAreaGroup(group.groupKey);
        if (mounted) AppNotification.showSuccess(context, 'Removed from Saved Groups.');
      } else {
        await _service.saveAreaGroup(
          groupKey: group.groupKey,
          locality: group.locality,
          pincode: group.pincode,
        );
        if (mounted) AppNotification.showSuccess(context, 'Area group saved.');
      }
      _loadMarketplace();
    } on CircularExchangeException catch (e) {
      if (mounted) AppNotification.showError(context, e.message);
    }
  }

  void _clearFilters() {
    setState(() {
      _selectedCategory = null;
      _selectedColourType = null;
      _selectedColour = null;
      _selectedCondition = null;
      _selectedUnit = null;
      _selectedRadiusKm = null;
      _searchController.clear();
      _pincodeController.clear();
      _localityController.clear();
      _minQtyController.clear();
      _maxQtyController.clear();
    });
    _loadMarketplace();
  }

  int get _activeFilterCount {
    var count = 0;
    if (_selectedCategory != null) count++;
    if (_selectedColourType != null) count++;
    if (_selectedColour != null) count++;
    if (_selectedCondition != null) count++;
    if (_selectedUnit != null) count++;
    if (_selectedRadiusKm != null) count++;
    if (_pincodeController.text.trim().isNotEmpty) count++;
    if (_localityController.text.trim().isNotEmpty) count++;
    if (_minQtyController.text.trim().isNotEmpty) count++;
    if (_maxQtyController.text.trim().isNotEmpty) count++;
    return count;
  }

  @override
  Widget build(BuildContext context) {
    final visibleGroups =
        _savedOnly ? _groups.where((g) => g.isSaved).toList() : _groups;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Bulk Buyer – Textile Sourcing'),
        actions: [
          Stack(
            alignment: Alignment.center,
            children: [
              IconButton(
                tooltip: 'Bulk Cart',
                icon: const Icon(Icons.shopping_cart_outlined),
                onPressed: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => BulkCartScreen(service: _service),
                    ),
                  );
                  if (mounted) _loadMarketplace();
                },
              ),
              if (_dashboard.cartItemsCount > 0)
                Positioned(
                  right: 6,
                  top: 6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    decoration: BoxDecoration(
                      color: AppColors.terracotta,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${_dashboard.cartItemsCount}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
      body: _isLoading
          ? const ListSkeletonView(showOverview: true, itemCount: 4)
          : _error != null
              ? Center(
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
                          onPressed: _loadMarketplace,
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  color: AppColors.terracotta,
                  onRefresh: _loadMarketplace,
                  child: ListView(
                    padding: const EdgeInsets.all(AppDimensions.lg),
                    children: [
                      _buildQuickNavStrip(),
                      const SizedBox(height: AppDimensions.md),
                      _buildDashboard(),
                      const SizedBox(height: AppDimensions.md),
                      _buildSearchAndFilters(),
                      const SizedBox(height: AppDimensions.md),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              _savedOnly
                                  ? 'Saved Area Groups (${visibleGroups.length})'
                                  : 'Area-wise Material Groups (${visibleGroups.length})',
                              style: AppTextStyles.titleMedium.copyWith(
                                fontWeight: FontWeight.w700,
                                color: AppColors.charcoal,
                              ),
                            ),
                          ),
                          FilterChip(
                            label: const Text('Saved Only'),
                            selected: _savedOnly,
                            onSelected: (v) => setState(() => _savedOnly = v),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppDimensions.sm),
                      if (visibleGroups.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(AppDimensions.xl),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius:
                                BorderRadius.circular(AppDimensions.radiusMD),
                            border: Border.all(color: AppColors.borderLight),
                          ),
                          child: Column(
                            children: [
                              const Icon(
                                Icons.location_searching_rounded,
                                size: 40,
                                color: AppColors.textSecondary,
                              ),
                              const SizedBox(height: AppDimensions.sm),
                              Text(
                                _savedOnly
                                    ? 'No saved area groups yet.'
                                    : 'No matching area material groups found.',
                                style: AppTextStyles.bodyMedium.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        )
                      else
                        ...visibleGroups.map(
                          (group) => Padding(
                            padding:
                                const EdgeInsets.only(bottom: AppDimensions.md),
                            child: _AreaGroupCard(
                              group: group,
                              onToggleSave: () => _toggleSaveGroup(group),
                              onOpen: () async {
                                await Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        BulkBuyerGroupDetailScreen(
                                      groupId: group.groupId,
                                      initialTitle: group.title,
                                      service: _service,
                                    ),
                                  ),
                                );
                                if (mounted) _loadMarketplace();
                              },
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
    );
  }

  Widget _buildQuickNavStrip() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _NavChip(
            icon: Icons.shopping_cart_outlined,
            label: 'Bulk Cart (${_dashboard.cartItemsCount})',
            onTap: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => BulkCartScreen(service: _service),
                ),
              );
              if (mounted) _loadMarketplace();
            },
          ),
          const SizedBox(width: AppDimensions.sm),
          _NavChip(
            icon: Icons.assignment_outlined,
            label: 'My Sourcing Requests',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => BulkSourcingRequestsScreen(service: _service),
              ),
            ),
          ),
          const SizedBox(width: AppDimensions.sm),
          _NavChip(
            icon: Icons.forum_outlined,
            label: 'Negotiations (${_dashboard.activeNegotiationsCount})',
            onTap: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => BulkNegotiationsScreen(service: _service),
                ),
              );
              if (mounted) _loadMarketplace();
            },
          ),
          const SizedBox(width: AppDimensions.sm),
          _NavChip(
            icon: Icons.swap_horiz_rounded,
            label: 'Confirmed Exchanges (${_dashboard.confirmedExchangesCount})',
            onTap: () => Navigator.pushNamed(
              context,
              AppRoutes.circularExchangeExchanges,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDashboard() {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _DashMetricCard(
                label: 'Available Groups',
                value: '${_dashboard.availableGroupsCount}',
                color: AppColors.terracotta,
              ),
            ),
            const SizedBox(width: AppDimensions.sm),
            Expanded(
              child: _DashMetricCard(
                label: 'Nearby Areas',
                value: '${_dashboard.nearbyAreasCount}',
                color: AppColors.oliveGreen,
              ),
            ),
            const SizedBox(width: AppDimensions.sm),
            Expanded(
              child: _DashMetricCard(
                label: 'Negotiations',
                value: '${_dashboard.activeNegotiationsCount}',
                color: AppColors.mustardGoldDark,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppDimensions.sm),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppDimensions.md),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
            border: Border.all(color: AppColors.borderLight),
          ),
          child: Row(
            children: [
              const Icon(Icons.inventory_2_outlined,
                  size: 18, color: AppColors.oliveGreen),
              const SizedBox(width: AppDimensions.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Total Available Quantity',
                      style: AppTextStyles.labelSmall.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    Text(
                      _dashboard.formattedAvailableByUnit,
                      style: AppTextStyles.titleSmall.copyWith(
                        color: AppColors.oliveGreen,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '${_dashboard.pendingRequestsCount} Pending • ${_dashboard.confirmedExchangesCount} Confirmed',
                style: AppTextStyles.labelSmall.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSearchAndFilters() {
    final filterCount = _activeFilterCount;
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: 'Search textile materials, colours or locations...',
                  prefixIcon: const Icon(Icons.search_rounded, size: 20),
                  fillColor: AppColors.surface,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: AppDimensions.md,
                    vertical: AppDimensions.sm,
                  ),
                ),
                onSubmitted: (_) => _loadMarketplace(),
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
          Container(
            padding: const EdgeInsets.all(AppDimensions.md),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
              border: Border.all(color: AppColors.borderLight),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String?>(
                        initialValue: _selectedCategory,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Category'),
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('All'),
                          ),
                          ...CircularMaterial.categories.map(
                            (c) => DropdownMenuItem<String?>(
                              value: c,
                              child: Text(c, overflow: TextOverflow.ellipsis),
                            ),
                          ),
                        ],
                        onChanged: (v) => setState(() => _selectedCategory = v),
                      ),
                    ),
                    const SizedBox(width: AppDimensions.sm),
                    Expanded(
                      child: DropdownButtonFormField<String?>(
                        initialValue: _selectedCondition,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Condition'),
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('All'),
                          ),
                          ...CircularMaterial.conditions.map(
                            (c) => DropdownMenuItem<String?>(
                              value: c,
                              child: Text(c),
                            ),
                          ),
                        ],
                        onChanged: (v) => setState(() => _selectedCondition = v),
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
                        decoration: const InputDecoration(labelText: 'Colour Type'),
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('All'),
                          ),
                          ...CircularMaterial.colourTypes.map(
                            (t) => DropdownMenuItem<String?>(
                              value: t,
                              child: Text(t, overflow: TextOverflow.ellipsis),
                            ),
                          ),
                        ],
                        onChanged: (v) => setState(() => _selectedColourType = v),
                      ),
                    ),
                    const SizedBox(width: AppDimensions.sm),
                    Expanded(
                      child: DropdownButtonFormField<String?>(
                        initialValue: _selectedColour,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Colour'),
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('All'),
                          ),
                          const DropdownMenuItem<String?>(
                            value: 'Pure White',
                            child: Text('Pure White'),
                          ),
                          ...CircularMaterial.colourOptions.map(
                            (c) => DropdownMenuItem<String?>(
                              value: c,
                              child: Text(c),
                            ),
                          ),
                        ],
                        onChanged: (v) => setState(() => _selectedColour = v),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppDimensions.sm),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String?>(
                        initialValue: _selectedUnit,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Unit'),
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('All'),
                          ),
                          ...CircularMaterial.units.map(
                            (u) => DropdownMenuItem<String?>(
                              value: u,
                              child: Text(u),
                            ),
                          ),
                        ],
                        onChanged: (v) => setState(() => _selectedUnit = v),
                      ),
                    ),
                    const SizedBox(width: AppDimensions.sm),
                    Expanded(
                      child: DropdownButtonFormField<double?>(
                        initialValue: _selectedRadiusKm,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Distance'),
                        items: const [
                          DropdownMenuItem<double?>(
                            value: null,
                            child: Text('Any distance'),
                          ),
                          DropdownMenuItem<double?>(value: 5, child: Text('5 km')),
                          DropdownMenuItem<double?>(value: 10, child: Text('10 km')),
                          DropdownMenuItem<double?>(value: 25, child: Text('25 km')),
                          DropdownMenuItem<double?>(value: 50, child: Text('50 km')),
                        ],
                        onChanged: (v) => setState(() => _selectedRadiusKm = v),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppDimensions.sm),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _pincodeController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'PIN Code'),
                      ),
                    ),
                    const SizedBox(width: AppDimensions.sm),
                    Expanded(
                      child: TextField(
                        controller: _localityController,
                        decoration: const InputDecoration(labelText: 'Locality'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppDimensions.sm),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _minQtyController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(labelText: 'Min Qty'),
                      ),
                    ),
                    const SizedBox(width: AppDimensions.sm),
                    Expanded(
                      child: TextField(
                        controller: _maxQtyController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(labelText: 'Max Qty'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppDimensions.md),
                Row(
                  children: [
                    TextButton(
                      onPressed: _clearFilters,
                      child: const Text('Clear All'),
                    ),
                    const Spacer(),
                    AppButton(
                      label: 'Apply Filters',
                      width: 140,
                      height: AppDimensions.buttonHeightSM,
                      onPressed: _loadMarketplace,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _NavChip extends StatelessWidget {
  const _NavChip({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      avatar: Icon(icon, size: 16, color: AppColors.brown),
      label: Text(
        label,
        style: AppTextStyles.labelSmall.copyWith(
          color: AppColors.charcoal,
          fontWeight: FontWeight.w600,
        ),
      ),
      backgroundColor: AppColors.surface,
      side: const BorderSide(color: AppColors.borderLight),
      onPressed: onTap,
    );
  }
}

class _DashMetricCard extends StatelessWidget {
  const _DashMetricCard({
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
              color: color,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: AppTextStyles.labelSmall.copyWith(
              color: AppColors.textSecondary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _AreaGroupCard extends StatelessWidget {
  const _AreaGroupCard({
    required this.group,
    required this.onToggleSave,
    required this.onOpen,
  });

  final BuyerAreaGroupSummary group;
  final VoidCallback onToggleSave;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
        child: Container(
          padding: const EdgeInsets.all(AppDimensions.lg),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
            border: Border.all(color: AppColors.borderLight),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.location_on_outlined,
                    size: 18,
                    color: AppColors.terracotta,
                  ),
                  const SizedBox(width: 6),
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
                    Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: Text(
                        '${group.distanceKm!.toStringAsFixed(1)} km',
                        style: AppTextStyles.labelSmall.copyWith(
                          color: AppColors.oliveGreen,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  IconButton(
                    tooltip: group.isSaved ? 'Unsave' : 'Save Group',
                    visualDensity: VisualDensity.compact,
                    onPressed: onToggleSave,
                    icon: Icon(
                      group.isSaved
                          ? Icons.bookmark_rounded
                          : Icons.bookmark_border_rounded,
                      color: group.isSaved
                          ? AppColors.terracotta
                          : AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppDimensions.sm),
              ...group.categoryUnitBreakdown.take(4).map(
                    (cu) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              cu.materialCategory,
                              style: AppTextStyles.bodyMedium.copyWith(
                                color: AppColors.charcoal,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Text(
                            cu.formattedTotal,
                            style: AppTextStyles.bodyMedium.copyWith(
                              color: AppColors.brown,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              const SizedBox(height: AppDimensions.sm),
              Row(
                children: [
                  Text(
                    'Contributors: ${group.contributorCount} artisan${group.contributorCount == 1 ? '' : 's'}',
                    style: AppTextStyles.bodySmall.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    'View Breakdown →',
                    style: AppTextStyles.labelMedium.copyWith(
                      color: AppColors.terracotta,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
