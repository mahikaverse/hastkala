import 'package:flutter/material.dart';

import '../../../../app/router.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/utils/app_notification.dart';
import '../../../../core/widgets/adaptive_product_image.dart';
import '../../../../core/widgets/app_button.dart';
import '../../models/circular_material.dart';
import '../../services/circular_exchange_service.dart';
import '../widgets/circular_skeletons.dart';
import 'material_detail_screen.dart';

enum _InventoryFilter { all, available, partiallyAvailable, closed }

class MaterialInventoryScreen extends StatefulWidget {
  const MaterialInventoryScreen({super.key, this.service});

  final CircularExchangeService? service;

  @override
  State<MaterialInventoryScreen> createState() =>
      _MaterialInventoryScreenState();
}

class _MaterialInventoryScreenState extends State<MaterialInventoryScreen> {
  late final CircularExchangeService _service;
  List<CircularMaterial> _materials = [];
  _InventoryFilter _filter = _InventoryFilter.all;
  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool _hasMore = false;
  String? _error;

  static const int _pageSize = 20;

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? CircularExchangeService();
    _loadMaterials();
  }

  Future<void> _loadMaterials({bool forceRefresh = false}) async {
    final cached = !forceRefresh ? _service.cachedMyMaterials : null;
    if (cached != null && cached.isNotEmpty) {
      setState(() {
        _materials = cached;
        _isLoading = false;
        _error = null;
      });
    } else {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }

    try {
      final page = await _service.getMyMaterialsPage(
        limit: _pageSize,
        offset: 0,
        forceRefresh: forceRefresh,
      );
      if (!mounted) return;
      setState(() {
        _materials = page.materials;
        _hasMore = page.hasMore;
        _isLoading = false;
      });
    } on CircularExchangeException catch (e) {
      if (!mounted) return;
      if (_materials.isEmpty) {
        setState(() {
          _error = e.message;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (!mounted) return;
      if (_materials.isEmpty) {
        setState(() {
          _error = 'Could not load your material inventory.';
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _loadMore() async {
    if (_isLoadingMore || !_hasMore) return;
    setState(() => _isLoadingMore = true);
    try {
      final page = await _service.getMyMaterialsPage(
        limit: _pageSize,
        offset: _materials.length,
        forceRefresh: true,
      );
      if (!mounted) return;
      setState(() {
        _materials.addAll(page.materials);
        _hasMore = page.hasMore;
        _isLoadingMore = false;
      });
    } catch (_) {
      if (mounted) setState(() => _isLoadingMore = false);
    }
  }

  List<String> _availableQuantityParts() {
    final byUnit = <String, double>{};
    for (final m in _materials) {
      if (m.availableQuantity > 0 && m.status != 'unavailable') {
        byUnit[m.unit] = (byUnit[m.unit] ?? 0) + m.availableQuantity;
      }
    }
    if (byUnit.isEmpty) return const ['0'];
    return byUnit.entries
        .map((e) => '${CircularMaterial.formatNumber(e.value)} ${e.key}')
        .toList();
  }

  int get _listedForExchangeCount =>
      _materials.where((m) => m.isListedForExchange).length;

  List<CircularMaterial> get _filteredMaterials {
    switch (_filter) {
      case _InventoryFilter.all:
        return _materials;
      case _InventoryFilter.available:
        return _materials
            .where((m) => m.status.toLowerCase() == 'available')
            .toList();
      case _InventoryFilter.partiallyAvailable:
        return _materials
            .where((m) => m.status.toLowerCase() == 'partially_available')
            .toList();
      case _InventoryFilter.closed:
        return _materials.where((m) {
          final s = m.status.toLowerCase();
          return s == 'fully_used' || s == 'unavailable';
        }).toList();
    }
  }

  Future<void> _openReportScreen() async {
    await Navigator.pushNamed(
      context,
      AppRoutes.circularExchangeReport,
    );
    if (mounted) _loadMaterials(forceRefresh: true);
  }

  Future<void> _quickUpdateQuantity(CircularMaterial material) async {
    final ctrl = TextEditingController(
      text: CircularMaterial.formatNumber(material.availableQuantity),
    );
    final newQty = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
        ),
        title: Text(
          'Update Quantity',
          style: AppTextStyles.titleMedium.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              material.materialCategory,
              style: AppTextStyles.bodyMedium.copyWith(
                fontWeight: FontWeight.w600,
                color: AppColors.brown,
              ),
            ),
            const SizedBox(height: AppDimensions.md),
            TextField(
              controller: ctrl,
              autofocus: true,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: 'Available (${material.unit})',
                helperText: 'Max reported: ${material.formattedOriginalQuantity}',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppDimensions.radiusSM),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.terracotta,
              foregroundColor: AppColors.textOnPrimary,
            ),
            onPressed: () {
              final parsed = double.tryParse(ctrl.text.trim());
              if (parsed == null ||
                  parsed < 0 ||
                  parsed > material.originalQuantity) {
                AppNotification.showError(
                  ctx,
                  'Enter a value between 0 and ${material.formattedOriginalQuantity}.',
                );
                return;
              }
              Navigator.pop(ctx, parsed);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (newQty == null || !mounted) return;

    try {
      await _service.updateMaterial(material.id, availableQuantity: newQty);
      if (!mounted) return;
      AppNotification.showSuccess(context, 'Quantity updated.');
      _loadMaterials(forceRefresh: true);
    } on CircularExchangeException catch (e) {
      if (mounted) AppNotification.showError(context, e.message);
    }
  }

  Future<void> _markUnavailable(CircularMaterial material) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
        ),
        title: const Text('Mark Unavailable'),
        content: Text(
          'Hide ${material.materialCategory} from nearby discovery and material pools?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.brown,
              foregroundColor: AppColors.textOnPrimary,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await _service.updateMaterial(material.id, status: 'unavailable');
      if (!mounted) return;
      AppNotification.showSuccess(context, 'Marked as unavailable.');
      _loadMaterials(forceRefresh: true);
    } on CircularExchangeException catch (e) {
      if (mounted) AppNotification.showError(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('My Material Inventory'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => _loadMaterials(forceRefresh: true),
          ),
        ],
      ),
      body: _buildBody(),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.terracotta,
        foregroundColor: AppColors.textOnPrimary,
        elevation: 2,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Report Material'),
        onPressed: _openReportScreen,
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const ListSkeletonView(showOverview: true, itemCount: 4);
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
                onPressed: () => _loadMaterials(forceRefresh: true),
              ),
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
                  Icons.inventory_2_outlined,
                  size: 44,
                  color: AppColors.oliveGreen,
                ),
              ),
              const SizedBox(height: AppDimensions.lg),
              Text(
                'No leftover materials yet',
                style: AppTextStyles.titleMedium.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.charcoal,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppDimensions.sm),
              Text(
                'Report leftover fabric, yarn, or craft material so nearby artisans can reuse it.',
                style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.textSecondary,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppDimensions.xl),
              AppButton(
                label: 'Report Leftover Material',
                onPressed: _openReportScreen,
              ),
            ],
          ),
        ),
      );
    }

    final filtered = _filteredMaterials;

    return RefreshIndicator(
      color: AppColors.terracotta,
      onRefresh: () => _loadMaterials(forceRefresh: true),
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(
          AppDimensions.lg,
          AppDimensions.md,
          AppDimensions.lg,
          96,
        ),
        itemCount: filtered.length + 2 + (_hasMore ? 1 : 0),
        itemBuilder: (_, index) {
          if (index == 0) {
            return Padding(
              padding: const EdgeInsets.only(bottom: AppDimensions.md),
              child: _buildOverviewSection(),
            );
          }
          if (index == 1) {
            return Padding(
              padding: const EdgeInsets.only(bottom: AppDimensions.md),
              child: _buildFilterChips(filtered.length),
            );
          }
          if (filtered.isEmpty) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: AppDimensions.xxl),
              child: Center(
                child: Text(
                  'No materials match this filter.',
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            );
          }
          if (_hasMore && index == filtered.length + 2) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: AppDimensions.md),
              child: AppButton(
                label: _isLoadingMore ? 'Loading...' : 'Load More',
                variant: AppButtonVariant.outlined,
                isLoading: _isLoadingMore,
                onPressed: _loadMore,
              ),
            );
          }
          final material = filtered[index - 2];
          return Padding(
            padding: const EdgeInsets.only(bottom: AppDimensions.md),
            child: _MaterialCard(
              material: material,
              onOpenDetail: () async {
                final changed = await Navigator.push<bool>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => MaterialDetailScreen(
                      material: material,
                      service: _service,
                    ),
                  ),
                );
                if (changed == true && mounted) {
                  _loadMaterials(forceRefresh: true);
                }
              },
              onUpdateQuantity: () => _quickUpdateQuantity(material),
              onMarkUnavailable: () => _markUnavailable(material),
            ),
          );
        },
      ),
    );
  }

  Widget _buildOverviewSection() {
    final unitParts = _availableQuantityParts();
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _OverviewStatCard(
                icon: Icons.inventory_2_outlined,
                label: 'Reported',
                value: '${_materials.length}',
                accentColor: AppColors.terracotta,
              ),
            ),
            const SizedBox(width: AppDimensions.sm),
            Expanded(
              child: _OverviewStatCard(
                icon: Icons.swap_horiz_rounded,
                label: 'Listed for Exchange',
                value: '$_listedForExchangeCount',
                accentColor: AppColors.mustardGoldDark,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppDimensions.sm),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(
            horizontal: AppDimensions.md,
            vertical: AppDimensions.sm + 2,
          ),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
            border: Border.all(color: AppColors.borderLight),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AppColors.oliveGreen.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppDimensions.radiusSM),
                ),
                child: const Icon(
                  Icons.scale_outlined,
                  size: 18,
                  color: AppColors.oliveGreen,
                ),
              ),
              const SizedBox(width: AppDimensions.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Total Available Quantity',
                      style: AppTextStyles.labelSmall.copyWith(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: unitParts
                          .map(
                            (part) => Text(
                              part,
                              style: AppTextStyles.titleSmall.copyWith(
                                color: AppColors.oliveGreen,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFilterChips(int shownCount) {
    final chips = <(_InventoryFilter, String)>[
      (_InventoryFilter.all, 'All (${_materials.length})'),
      (_InventoryFilter.available, 'Available'),
      (_InventoryFilter.partiallyAvailable, 'Partially Used'),
      (_InventoryFilter.closed, 'Used / Hidden'),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: chips.map((entry) {
          final selected = _filter == entry.$1;
          return Padding(
            padding: const EdgeInsets.only(right: AppDimensions.sm),
            child: ChoiceChip(
              label: Text(entry.$2),
              selected: selected,
              onSelected: (_) => setState(() => _filter = entry.$1),
              selectedColor: AppColors.terracotta.withValues(alpha: 0.15),
              backgroundColor: AppColors.surface,
              side: BorderSide(
                color: selected ? AppColors.terracotta : AppColors.borderLight,
              ),
              labelStyle: AppTextStyles.labelSmall.copyWith(
                color: selected ? AppColors.terracotta : AppColors.textSecondary,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _OverviewStatCard extends StatelessWidget {
  const _OverviewStatCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.accentColor,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppDimensions.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(AppDimensions.radiusSM),
            ),
            child: Icon(icon, size: 20, color: accentColor),
          ),
          const SizedBox(width: AppDimensions.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: AppTextStyles.titleMedium.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.charcoal,
                  ),
                ),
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
          ),
        ],
      ),
    );
  }
}

class _MaterialCard extends StatelessWidget {
  const _MaterialCard({
    required this.material,
    required this.onOpenDetail,
    required this.onUpdateQuantity,
    required this.onMarkUnavailable,
  });

  final CircularMaterial material;
  final VoidCallback onOpenDetail;
  final VoidCallback onUpdateQuantity;
  final VoidCallback onMarkUnavailable;

  @override
  Widget build(BuildContext context) {
    final canMarkUnavailable = material.status != 'unavailable' &&
        material.status != 'fully_used';
    final ratio = material.originalQuantity > 0
        ? (material.availableQuantity / material.originalQuantity)
            .clamp(0.0, 1.0)
        : 0.0;

    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
      child: InkWell(
        onTap: onOpenDetail,
        borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
            border: Border.all(color: AppColors.borderLight),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.all(AppDimensions.md),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildThumbnail(),
                    const SizedBox(width: AppDimensions.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Text(
                                  material.materialCategory,
                                  style: AppTextStyles.titleSmall.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.charcoal,
                                  ),
                                ),
                              ),
                              const SizedBox(width: AppDimensions.xs),
                              _StatusBadge(
                                status: material.status,
                                label: material.statusLabel,
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text(
                                material.formattedAvailableQuantity,
                                style: AppTextStyles.titleSmall.copyWith(
                                  color: AppColors.brown,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'of ${material.formattedOriginalQuantity}',
                                style: AppTextStyles.bodySmall.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: ratio,
                              minHeight: 5,
                              backgroundColor: AppColors.warmBeige,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                ratio > 0.5
                                    ? AppColors.oliveGreen
                                    : AppColors.mustardGoldDark,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              const Icon(
                                Icons.location_on_outlined,
                                size: 14,
                                color: AppColors.textSecondary,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  material.formattedLocalityAndPin,
                                  style: AppTextStyles.bodySmall.copyWith(
                                    color: AppColors.textSecondary,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              const Icon(
                                Icons.sell_outlined,
                                size: 14,
                                color: AppColors.textSecondary,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  '${material.condition}${material.createdAt != null ? ' • ${_formatDate(material.createdAt!)}' : ''}',
                                  style: AppTextStyles.bodySmall.copyWith(
                                    color: AppColors.textSecondary,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          if (material.hasColourInfo) ...[
                            const SizedBox(height: 3),
                            Row(
                              children: [
                                const Icon(
                                  Icons.palette_outlined,
                                  size: 14,
                                  color: AppColors.terracotta,
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    material.formattedColourSummary,
                                    style: AppTextStyles.bodySmall.copyWith(
                                      color: AppColors.charcoal,
                                      fontWeight: FontWeight.w500,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: AppColors.borderLight),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppDimensions.sm,
                  vertical: 4,
                ),
                child: Row(
                  children: [
                    TextButton.icon(
                      onPressed: onUpdateQuantity,
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.terracotta,
                        visualDensity: VisualDensity.compact,
                      ),
                      icon: const Icon(Icons.edit_outlined, size: 16),
                      label: const Text('Update Qty'),
                    ),
                    const SizedBox(width: AppDimensions.xs),
                    TextButton.icon(
                      onPressed: onOpenDetail,
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.brown,
                        visualDensity: VisualDensity.compact,
                      ),
                      icon: const Icon(Icons.visibility_outlined, size: 16),
                      label: const Text('Details'),
                    ),
                    const Spacer(),
                    if (canMarkUnavailable)
                      IconButton(
                        tooltip: 'Mark Unavailable',
                        onPressed: onMarkUnavailable,
                        icon: const Icon(
                          Icons.visibility_off_outlined,
                          size: 18,
                          color: AppColors.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildThumbnail() {
    final images = material.allImages;
    if (images.isNotEmpty) {
      return Stack(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppDimensions.radiusSM),
            child: SizedBox(
              width: 78,
              height: 78,
              child: AdaptiveProductImage(
                imageUrl: images.first,
                fit: BoxFit.cover,
              ),
            ),
          ),
          if (images.length > 1)
            Positioned(
              right: 4,
              bottom: 4,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  '+${images.length - 1}',
                  style: AppTextStyles.labelSmall.copyWith(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
        ],
      );
    }
    return Container(
      width: 78,
      height: 78,
      decoration: BoxDecoration(
        color: AppColors.warmBeige.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(AppDimensions.radiusSM),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: const Icon(
        Icons.inventory_2_outlined,
        color: AppColors.oliveGreen,
        size: 28,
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

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status, required this.label});

  final String status;
  final String label;

  @override
  Widget build(BuildContext context) {
    Color bgColor;
    Color fgColor;
    switch (status.toLowerCase()) {
      case 'available':
        bgColor = AppColors.oliveGreen.withValues(alpha: 0.12);
        fgColor = AppColors.oliveGreen;
        break;
      case 'partially_available':
        bgColor = AppColors.mustardGold.withValues(alpha: 0.16);
        fgColor = AppColors.mustardGoldDark;
        break;
      case 'fully_used':
      case 'unavailable':
        bgColor = AppColors.warmBeige;
        fgColor = AppColors.textSecondary;
        break;
      default:
        bgColor = AppColors.warmBeige;
        fgColor = AppColors.brown;
    }

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppDimensions.sm,
        vertical: 3,
      ),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(AppDimensions.radiusXS),
      ),
      child: Text(
        label,
        style: AppTextStyles.labelSmall.copyWith(
          color: fgColor,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
