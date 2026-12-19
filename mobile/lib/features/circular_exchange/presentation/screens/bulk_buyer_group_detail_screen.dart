import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/utils/app_notification.dart';
import '../../../../core/widgets/adaptive_product_image.dart';
import '../../../../core/widgets/app_button.dart';
import '../../models/bulk_buyer_models.dart';
import '../../models/circular_material.dart';
import '../../models/exchange_models.dart';
import '../../services/circular_exchange_service.dart';
import '../widgets/circular_skeletons.dart';
import 'bulk_cart_screen.dart';
import 'bulk_negotiations_screen.dart';
import 'nearby_material_detail_screen.dart';

class BulkBuyerGroupDetailScreen extends StatefulWidget {
  const BulkBuyerGroupDetailScreen({
    super.key,
    required this.groupId,
    required this.initialTitle,
    this.service,
  });

  final String groupId;
  final String initialTitle;
  final CircularExchangeService? service;

  @override
  State<BulkBuyerGroupDetailScreen> createState() =>
      _BulkBuyerGroupDetailScreenState();
}

class _BulkBuyerGroupDetailScreenState
    extends State<BulkBuyerGroupDetailScreen> {
  late final CircularExchangeService _service;
  BuyerAreaGroupDetail? _detail;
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
      final d = await _service.getBuyerAreaGroupDetail(widget.groupId);
      if (!mounted) return;
      setState(() {
        _detail = d;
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
        _error = 'Could not load area group details.';
        _isLoading = false;
      });
    }
  }

  Future<void> _addToCartDialog(NearbyMaterial mat) async {
    final ctrl = TextEditingController(
      text: CircularMaterial.formatNumber(mat.availableQuantity),
    );
    final qty = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add to Bulk Cart'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${mat.materialCategory} • ${mat.contributorName}',
              style: AppTextStyles.bodyMedium.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppDimensions.sm),
            TextField(
              controller: ctrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: 'Quantity (${mat.unit})',
                helperText: 'Available: ${mat.formattedAvailable}',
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
                  parsed <= 0 ||
                  parsed > mat.availableQuantity) {
                AppNotification.showError(
                  ctx,
                  'Enter a quantity between 0 and ${mat.formattedAvailable}.',
                );
                return;
              }
              Navigator.pop(ctx, parsed);
            },
            child: const Text('Add to Cart'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (qty == null || !mounted) return;

    try {
      await _service.addToBulkCart(
        materialId: mat.id,
        requestedQuantity: qty,
      );
      if (!mounted) return;
      AppNotification.showSuccess(
        context,
        'Added ${CircularMaterial.formatNumber(qty)} ${mat.unit} to Bulk Cart.',
      );
    } on CircularExchangeException catch (e) {
      if (mounted) AppNotification.showError(context, e.message);
    }
  }

  Future<void> _startNegotiationDialog(NearbyMaterial mat) async {
    final qtyCtrl = TextEditingController(
      text: CircularMaterial.formatNumber(mat.availableQuantity),
    );
    final priceCtrl = TextEditingController();
    final msgCtrl = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Start Negotiation / Enquiry'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: qtyCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: 'Requested Quantity (${mat.unit})',
                  helperText: 'Available: ${mat.formattedAvailable}',
                ),
              ),
              const SizedBox(height: AppDimensions.sm),
              TextField(
                controller: priceCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Proposed Price (Optional ₹)',
                ),
              ),
              const SizedBox(height: AppDimensions.sm),
              TextField(
                controller: msgCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Message to Artisan (Optional)',
                ),
              ),
            ],
          ),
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
            child: const Text('Send Enquiry'),
          ),
        ],
      ),
    );
    final qty = double.tryParse(qtyCtrl.text.trim());
    final price = double.tryParse(priceCtrl.text.trim());
    final msg = msgCtrl.text.trim();
    qtyCtrl.dispose();
    priceCtrl.dispose();
    msgCtrl.dispose();

    if (confirmed != true || !mounted) return;
    if (qty == null || qty <= 0 || qty > mat.availableQuantity) {
      AppNotification.showError(context, 'Invalid quantity.');
      return;
    }

    try {
      await _service.createNegotiation(
        materialId: mat.id,
        requestedQuantity: qty,
        proposedPrice: price,
        message: msg.isEmpty ? null : msg,
      );
      if (!mounted) return;
      AppNotification.showSuccess(context, 'Enquiry sent to ${mat.contributorName}.');
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => BulkNegotiationsScreen(service: _service),
        ),
      );
    } on CircularExchangeException catch (e) {
      if (mounted) AppNotification.showError(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(_detail?.group.title ?? widget.initialTitle),
        actions: [
          IconButton(
            tooltip: 'Open Bulk Cart',
            icon: const Icon(Icons.shopping_cart_outlined),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => BulkCartScreen(service: _service),
              ),
            ),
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
                        Text(_error!, style: AppTextStyles.bodyMedium),
                        const SizedBox(height: AppDimensions.md),
                        AppButton(
                          label: 'Retry',
                          width: 140,
                          onPressed: _loadDetail,
                        ),
                      ],
                    ),
                  ),
                )
              : _buildContent(_detail!),
    );
  }

  Widget _buildContent(BuyerAreaGroupDetail detail) {
    final g = detail.group;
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
                Text(
                  g.title,
                  style: AppTextStyles.headlineSmall.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.charcoal,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${g.contributorCount} contributors • ${g.listingCount} active listings',
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: AppDimensions.md),
                Text(
                  'Category Breakdown',
                  style: AppTextStyles.labelLarge.copyWith(
                    color: AppColors.brown,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppDimensions.xs),
                ...g.categoryUnitBreakdown.map(
                  (cu) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                cu.materialCategory,
                                style: AppTextStyles.bodyMedium.copyWith(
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
                        if (cu.conditionBreakdown.isNotEmpty)
                          Text(
                            'Condition: ${cu.conditionBreakdown.entries.map((e) => '${e.key} (${CircularMaterial.formatNumber(e.value)} ${cu.unit})').join(', ')}',
                            style: AppTextStyles.caption.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        if (cu.colourTypeBreakdown.isNotEmpty)
                          Text(
                            'Colours: ${cu.colourTypeBreakdown.entries.map((e) => '${e.key} (${CircularMaterial.formatNumber(e.value)} ${cu.unit})').join(', ')}',
                            style: AppTextStyles.caption.copyWith(
                              color: AppColors.terracotta,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppDimensions.sm),
                Text(
                  'Quantities and conditions are artisan-declared and not independently verified by HastKala.',
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppDimensions.lg),
          Text(
            'Seller Listings (${detail.materials.length})',
            style: AppTextStyles.titleMedium.copyWith(
              fontWeight: FontWeight.w700,
              color: AppColors.charcoal,
            ),
          ),
          const SizedBox(height: AppDimensions.sm),
          ...detail.materials.map(
            (m) => Padding(
              padding: const EdgeInsets.only(bottom: AppDimensions.md),
              child: Container(
                padding: const EdgeInsets.all(AppDimensions.md),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
                  border: Border.all(color: AppColors.borderLight),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    InkWell(
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => NearbyMaterialDetailScreen(
                            material: m,
                            service: _service,
                          ),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (m.imageUrl != null) ...[
                            ClipRRect(
                              borderRadius: BorderRadius.circular(
                                AppDimensions.radiusSM,
                              ),
                              child: SizedBox(
                                width: 68,
                                height: 68,
                                child: AdaptiveProductImage(
                                  imageUrl: m.imageUrl!,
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
                                  m.materialCategory,
                                  style: AppTextStyles.titleSmall.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  'Available: ${m.formattedAvailable} • ${m.condition}',
                                  style: AppTextStyles.bodyMedium.copyWith(
                                    color: AppColors.brown,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                if (m.formattedColourSummary.isNotEmpty)
                                  Text(
                                    m.formattedColourSummary,
                                    style: AppTextStyles.bodySmall.copyWith(
                                      color: AppColors.terracotta,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                Text(
                                  'Seller: ${m.contributorName} • ${m.generalLocation}',
                                  style: AppTextStyles.bodySmall.copyWith(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppDimensions.sm),
                    Row(
                      children: [
                        Expanded(
                          child: AppButton(
                            label: 'Add to Bulk Cart',
                            height: AppDimensions.buttonHeightSM,
                            onPressed: () => _addToCartDialog(m),
                          ),
                        ),
                        const SizedBox(width: AppDimensions.sm),
                        Expanded(
                          child: AppButton(
                            label: 'Negotiate',
                            variant: AppButtonVariant.outlined,
                            height: AppDimensions.buttonHeightSM,
                            onPressed: () => _startNegotiationDialog(m),
                          ),
                        ),
                      ],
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
}
