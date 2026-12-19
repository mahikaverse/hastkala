import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/utils/app_notification.dart';
import '../../../../core/widgets/app_button.dart';
import '../../models/bulk_buyer_models.dart';
import '../../models/circular_material.dart';
import '../../services/circular_exchange_service.dart';
import '../widgets/circular_skeletons.dart';

class BulkNegotiationsScreen extends StatefulWidget {
  const BulkNegotiationsScreen({super.key, this.service});

  final CircularExchangeService? service;

  @override
  State<BulkNegotiationsScreen> createState() => _BulkNegotiationsScreenState();
}

class _BulkNegotiationsScreenState extends State<BulkNegotiationsScreen> {
  late final CircularExchangeService _service;
  List<BuyerNegotiation> _items = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? CircularExchangeService();
    _loadNegotiations();
  }

  Future<void> _loadNegotiations() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final list = await _service.getNegotiations();
      if (!mounted) return;
      setState(() {
        _items = list;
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
        _error = 'Could not load negotiations.';
        _isLoading = false;
      });
    }
  }

  Future<void> _doAction(
    BuyerNegotiation neg,
    String action, {
    double? quantity,
    double? price,
    String? message,
  }) async {
    try {
      await _service.updateNegotiation(
        negotiationId: neg.id,
        action: action,
        quantity: quantity,
        price: price,
        message: message,
      );
      if (!mounted) return;
      AppNotification.showSuccess(context, 'Negotiation updated ($action).');
      _loadNegotiations();
    } on CircularExchangeException catch (e) {
      if (mounted) AppNotification.showError(context, e.message);
    }
  }

  Future<void> _openCounterDialog(BuyerNegotiation neg) async {
    final qtyCtrl = TextEditingController(
      text: CircularMaterial.formatNumber(
        neg.counterQuantity ?? neg.requestedQuantity,
      ),
    );
    final priceCtrl = TextEditingController(
      text: neg.counterPrice?.toString() ?? neg.proposedPrice?.toString() ?? '',
    );
    final msgCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(neg.isBuyer ? 'Propose New Offer' : 'Send Counteroffer'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: qtyCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: 'Quantity (${neg.unit})'),
            ),
            const SizedBox(height: AppDimensions.sm),
            TextField(
              controller: priceCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Price (₹ optional)'),
            ),
            const SizedBox(height: AppDimensions.sm),
            TextField(
              controller: msgCtrl,
              decoration: const InputDecoration(labelText: 'Note (optional)'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Send'),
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

    if (ok == true) {
      await _doAction(
        neg,
        neg.isBuyer ? 'propose' : 'counteroffer',
        quantity: qty,
        price: price,
        message: msg.isEmpty ? null : msg,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Negotiations')),
      body: _isLoading
          ? const ListSkeletonView(itemCount: 3)
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AppDimensions.xl),
                    child: AppButton(
                      label: 'Retry',
                      width: 140,
                      onPressed: _loadNegotiations,
                    ),
                  ),
                )
              : _items.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(AppDimensions.xl),
                        child: Text(
                          'No active negotiations yet.',
                          style: AppTextStyles.bodyMedium.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    )
                  : RefreshIndicator(
                      color: AppColors.terracotta,
                      onRefresh: _loadNegotiations,
                      child: ListView.separated(
                        padding: const EdgeInsets.all(AppDimensions.lg),
                        itemCount: _items.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: AppDimensions.md),
                        itemBuilder: (_, idx) => _buildCard(_items[idx]),
                      ),
                    ),
    );
  }

  Widget _buildCard(BuyerNegotiation neg) {
    final isClosed = neg.status == 'accepted' ||
        neg.status == 'rejected' ||
        neg.status == 'withdrawn';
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
              Expanded(
                child: Text(
                  neg.materialCategory,
                  style: AppTextStyles.titleSmall.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.terracotta.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  neg.status.toUpperCase(),
                  style: AppTextStyles.labelSmall.copyWith(
                    color: AppColors.terracotta,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${neg.isBuyer ? 'Seller: ${neg.sellerName}' : 'Buyer: ${neg.buyerName}'} • ${neg.generalLocation}',
            style: AppTextStyles.bodySmall.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Requested: ${CircularMaterial.formatNumber(neg.requestedQuantity)} ${neg.unit}'
            '${neg.proposedPrice != null ? ' • ₹${CircularMaterial.formatNumber(neg.proposedPrice!)}' : ''}',
            style: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.brown,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (neg.counterQuantity != null || neg.counterPrice != null)
            Text(
              'Counteroffer: ${neg.counterQuantity != null ? '${CircularMaterial.formatNumber(neg.counterQuantity!)} ${neg.unit}' : ''}'
              '${neg.counterPrice != null ? ' • ₹${CircularMaterial.formatNumber(neg.counterPrice!)}' : ''}',
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.oliveGreen,
                fontWeight: FontWeight.w700,
              ),
            ),
          if (neg.messages.isNotEmpty) ...[
            const Divider(height: 16),
            ...neg.messages.take(3).map(
                  (m) => Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Text(
                      '${m.senderRole.toUpperCase()}: ${m.text}',
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ),
          ],
          if (!isClosed) ...[
            const SizedBox(height: AppDimensions.sm),
            Wrap(
              spacing: AppDimensions.sm,
              children: [
                TextButton(
                  onPressed: () => _openCounterDialog(neg),
                  child: Text(neg.isBuyer ? 'Propose Offer' : 'Counteroffer'),
                ),
                TextButton(
                  onPressed: () => _doAction(neg, 'accept'),
                  child: const Text('Accept'),
                ),
                TextButton(
                  onPressed: () => _doAction(neg, 'reject'),
                  child: const Text('Reject'),
                ),
                if (neg.isBuyer)
                  TextButton(
                    onPressed: () => _doAction(neg, 'withdraw'),
                    child: const Text('Withdraw'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
