import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/widgets/app_button.dart';
import '../../models/bulk_buyer_models.dart';
import '../../models/circular_material.dart';
import '../../services/circular_exchange_service.dart';
import '../widgets/circular_skeletons.dart';

class BulkSourcingRequestsScreen extends StatefulWidget {
  const BulkSourcingRequestsScreen({super.key, this.service});

  final CircularExchangeService? service;

  @override
  State<BulkSourcingRequestsScreen> createState() =>
      _BulkSourcingRequestsScreenState();
}

class _BulkSourcingRequestsScreenState
    extends State<BulkSourcingRequestsScreen> {
  late final CircularExchangeService _service;
  List<BulkSourcingRequest> _requests = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? CircularExchangeService();
    _loadRequests();
  }

  Future<void> _loadRequests() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final list = await _service.getMyBulkRequests();
      if (!mounted) return;
      setState(() {
        _requests = list;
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
        _error = 'Could not load sourcing requests.';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('My Sourcing Requests')),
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
                          onPressed: _loadRequests,
                        ),
                      ],
                    ),
                  ),
                )
              : _requests.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(AppDimensions.xl),
                        child: Text(
                          'No bulk sourcing requests yet. Add seller listings to your Bulk Cart to send requests.',
                          style: AppTextStyles.bodyMedium.copyWith(
                            color: AppColors.textSecondary,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  : RefreshIndicator(
                      color: AppColors.terracotta,
                      onRefresh: _loadRequests,
                      child: ListView.separated(
                        padding: const EdgeInsets.all(AppDimensions.lg),
                        itemCount: _requests.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: AppDimensions.md),
                        itemBuilder: (_, idx) =>
                            _buildRequestCard(_requests[idx]),
                      ),
                    ),
    );
  }

  Widget _buildRequestCard(BulkSourcingRequest req) {
    final areaLabel = req.locality ?? 'Area';
    final pinLabel = req.pincode != null ? ' – ${req.pincode}' : '';

    return Container(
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
              Text(
                req.referenceCode,
                style: AppTextStyles.labelLarge.copyWith(
                  color: AppColors.terracotta,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: AppDimensions.sm),
              Expanded(
                child: Text(
                  req.materialCategory,
                  style: AppTextStyles.titleSmall.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.oliveGreen.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  req.status.replaceAll('_', ' ').toUpperCase(),
                  style: AppTextStyles.labelSmall.copyWith(
                    color: AppColors.oliveGreen,
                    fontWeight: FontWeight.w700,
                    fontSize: 10,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '$areaLabel$pinLabel • ${req.sellersContactedCount} seller${req.sellersContactedCount == 1 ? '' : 's'} contacted',
            style: AppTextStyles.bodySmall.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: AppDimensions.sm),
          Wrap(
            spacing: AppDimensions.md,
            runSpacing: 4,
            children: [
              _statChip(
                'Required',
                '${CircularMaterial.formatNumber(req.requiredQuantity)} ${req.unit}',
                AppColors.charcoal,
              ),
              _statChip(
                'Accepted',
                '${CircularMaterial.formatNumber(req.totalAcceptedQuantity)} ${req.unit}',
                AppColors.oliveGreen,
              ),
              _statChip(
                'Pending',
                '${CircularMaterial.formatNumber(req.pendingQuantity)} ${req.unit}',
                AppColors.mustardGoldDark,
              ),
              _statChip(
                'Remaining',
                '${CircularMaterial.formatNumber(req.remainingQuantity)} ${req.unit}',
                AppColors.brown,
              ),
            ],
          ),
          const Divider(height: 16),
          ...req.items.map(
            (it) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      it.sellerName,
                      style: AppTextStyles.bodySmall.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Text(
                    'Req: ${CircularMaterial.formatNumber(it.requestedQuantity)} ${it.unit}',
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(width: AppDimensions.sm),
                  Text(
                    it.negotiationStatus == 'accepted' ||
                            it.negotiationStatus == 'completed'
                        ? 'Acc: ${CircularMaterial.formatNumber(it.acceptedQuantity)} ${it.unit}'
                        : it.negotiationStatus.toUpperCase(),
                    style: AppTextStyles.caption.copyWith(
                      color: it.negotiationStatus == 'accepted' ||
                              it.negotiationStatus == 'completed'
                          ? AppColors.oliveGreen
                          : AppColors.brown,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statChip(String label, String value, Color color) {
    return Text(
      '$label: $value',
      style: AppTextStyles.labelSmall.copyWith(
        color: color,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}
