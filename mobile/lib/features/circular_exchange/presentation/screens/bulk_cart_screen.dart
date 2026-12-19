import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/utils/app_notification.dart';
import '../../../../core/widgets/adaptive_product_image.dart';
import '../../../../core/widgets/app_button.dart';
import '../../models/bulk_buyer_models.dart';
import '../../models/circular_material.dart';
import '../../services/circular_exchange_service.dart';
import '../widgets/circular_skeletons.dart';
import 'bulk_sourcing_requests_screen.dart';

class BulkCartScreen extends StatefulWidget {
  const BulkCartScreen({super.key, this.service});

  final CircularExchangeService? service;

  @override
  State<BulkCartScreen> createState() => _BulkCartScreenState();
}

class _BulkCartScreenState extends State<BulkCartScreen> {
  late final CircularExchangeService _service;
  BulkCartData _cart = const BulkCartData();
  bool _isLoading = true;
  bool _isSubmitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? CircularExchangeService();
    _loadCart();
  }

  Future<void> _loadCart() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final c = await _service.getBulkCart();
      if (!mounted) return;
      setState(() {
        _cart = c;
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
        _error = 'Could not load Bulk Cart.';
        _isLoading = false;
      });
    }
  }

  Future<void> _updateQty(BulkCartItem item, double newQty) async {
    if (newQty <= 0 || newQty > item.availableQuantity) return;
    try {
      final updated = await _service.updateBulkCartItem(
        itemId: item.id,
        requestedQuantity: newQty,
      );
      if (mounted) setState(() => _cart = updated);
    } on CircularExchangeException catch (e) {
      if (mounted) AppNotification.showError(context, e.message);
    }
  }

  Future<void> _removeItem(BulkCartItem item) async {
    try {
      final updated = await _service.deleteBulkCartItem(item.id);
      if (mounted) setState(() => _cart = updated);
    } on CircularExchangeException catch (e) {
      if (mounted) AppNotification.showError(context, e.message);
    }
  }

  Future<void> _submitAll() async {
    if (_isSubmitting || _cart.items.isEmpty) return;
    setState(() => _isSubmitting = true);
    try {
      await _service.submitBulkCart();
      if (!mounted) return;
      AppNotification.showSuccess(
        context,
        'Bulk sourcing requests sent independently to all selected sellers.',
      );
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => BulkSourcingRequestsScreen(service: _service),
        ),
      );
    } on CircularExchangeException catch (e) {
      if (mounted) AppNotification.showError(context, e.message);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasInvalid = _cart.items.any((i) => !i.isValid);
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Bulk Cart'),
        actions: [
          IconButton(
            tooltip: 'Refresh Availability',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loadCart,
          ),
        ],
      ),
      body: _isLoading
          ? const ListSkeletonView(itemCount: 3)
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
                          onPressed: _loadCart,
                        ),
                      ],
                    ),
                  ),
                )
              : _cart.groups.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(AppDimensions.xl),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.shopping_cart_outlined,
                              size: 48,
                              color: AppColors.textSecondary,
                            ),
                            const SizedBox(height: AppDimensions.md),
                            Text(
                              'Your Bulk Cart is empty.',
                              style: AppTextStyles.titleMedium.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: AppDimensions.xs),
                            Text(
                              'Open any Area Group and tap "Add to Bulk Cart" on compatible seller listings.',
                              style: AppTextStyles.bodySmall.copyWith(
                                color: AppColors.textSecondary,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    )
                  : Column(
                      children: [
                        Expanded(
                          child: RefreshIndicator(
                            color: AppColors.terracotta,
                            onRefresh: _loadCart,
                            child: ListView.separated(
                              padding: const EdgeInsets.all(AppDimensions.lg),
                              itemCount: _cart.groups.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: AppDimensions.md),
                              itemBuilder: (_, idx) =>
                                  _buildGroupCard(_cart.groups[idx]),
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.all(AppDimensions.lg),
                          decoration: const BoxDecoration(
                            color: AppColors.surface,
                            border: Border(
                              top: BorderSide(color: AppColors.borderLight),
                            ),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (hasInvalid)
                                Padding(
                                  padding: const EdgeInsets.only(
                                    bottom: AppDimensions.sm,
                                  ),
                                  child: Text(
                                    'Some listings changed availability. Please adjust quantities before submitting.',
                                    style: AppTextStyles.bodySmall.copyWith(
                                      color: AppColors.error,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              AppButton(
                                label: 'Send Bulk Sourcing Requests',
                                isLoading: _isSubmitting,
                                isEnabled: !hasInvalid && !_isSubmitting,
                                onPressed: _submitAll,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
    );
  }

  Widget _buildGroupCard(BulkCartAreaGroup group) {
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
            group.header,
            style: AppTextStyles.titleSmall.copyWith(
              color: AppColors.brown,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Combined Selected: ${group.formattedCombined} • ${group.sellerCount} seller${group.sellerCount == 1 ? '' : 's'}',
            style: AppTextStyles.bodySmall.copyWith(
              color: AppColors.oliveGreen,
              fontWeight: FontWeight.w700,
            ),
          ),
          const Divider(height: 16),
          ...group.items.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: AppDimensions.sm),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (item.imageUrl != null) ...[
                    ClipRRect(
                      borderRadius:
                          BorderRadius.circular(AppDimensions.radiusXS),
                      child: SizedBox(
                        width: 48,
                        height: 48,
                        child: AdaptiveProductImage(
                          imageUrl: item.imageUrl!,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppDimensions.sm),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.sellerName,
                          style: AppTextStyles.bodyMedium.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'Available: ${item.formattedAvailable} • ${item.condition}',
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                        if (item.colourType != null)
                          Text(
                            item.colours.isNotEmpty
                                ? '${item.colourType}: ${item.colours.join(', ')}'
                                : item.colourType!,
                            style: AppTextStyles.caption.copyWith(
                              color: AppColors.terracotta,
                            ),
                          ),
                        if (item.availabilityChanged)
                          Text(
                            'Availability changed! Adjust or remove.',
                            style: AppTextStyles.caption.copyWith(
                              color: AppColors.error,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                      ],
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.remove_circle_outline, size: 20),
                        onPressed: item.requestedQuantity > 1
                            ? () => _updateQty(item, item.requestedQuantity - 1)
                            : null,
                      ),
                      Text(
                        CircularMaterial.formatNumber(item.requestedQuantity),
                        style: AppTextStyles.bodyMedium.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.add_circle_outline, size: 20),
                        onPressed:
                            item.requestedQuantity + 1 <= item.availableQuantity
                                ? () => _updateQty(
                                      item,
                                      item.requestedQuantity + 1,
                                    )
                                : null,
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(
                          Icons.delete_outline,
                          size: 18,
                          color: AppColors.error,
                        ),
                        onPressed: () => _removeItem(item),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
