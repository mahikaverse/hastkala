import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_dimensions.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/localization/language_provider.dart';
import '../../../core/models/models.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/services/data_service.dart';
import '../../../core/widgets/adaptive_product_image.dart';
import '../../b2b/screens/b2b_enquiries_screen.dart';
import '../../b2b/screens/b2b_orders_screen.dart';
import '../../b2b/screens/b2b_requirement_form_screen.dart';
import '../../b2b/screens/b2b_requirements_screen.dart';

class OrderTrackingScreen extends StatefulWidget {
  final bool embeddedInShell;
  final MarketplaceOrder? order;

  const OrderTrackingScreen({
    super.key,
    this.embeddedInShell = false,
    this.order,
  });

  @override
  State<OrderTrackingScreen> createState() => _OrderTrackingScreenState();
}

class _OrderTrackingScreenState extends State<OrderTrackingScreen> {
  String _filter = 'All'; // All, Arriving, History

  bool _isArriving(MarketplaceOrder o) =>
      o.status == OrderStatus.pending ||
      o.status == OrderStatus.confirmed ||
      o.status == OrderStatus.processing ||
      o.status == OrderStatus.shipped;

  String _formatDate(DateTime dt) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
  }

  @override
  Widget build(BuildContext context) {
    if (widget.order != null) {
      return _buildSingleOrderDetail(context, widget.order!);
    }

    final lang = LanguageProvider.of(context);
    final allOrders = DataService().orders;
    final arrivingOrders = allOrders.where(_isArriving).toList();
    final historyOrders = allOrders.where((o) => !_isArriving(o)).toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(lang.t('myOrders'), style: AppTextStyles.headlineSmall.copyWith(color: AppColors.cream)),
        backgroundColor: AppColors.brown,
        foregroundColor: AppColors.cream,
        automaticallyImplyLeading: !widget.embeddedInShell,
        leading: widget.embeddedInShell
            ? null
            : IconButton(
                icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
                onPressed: () => Navigator.pop(context),
              ),
        centerTitle: widget.embeddedInShell,
      ),
      body: Column(
        children: [
          _buildBulkQuickBar(context),
          _buildFilterChips(arrivingOrders.length, historyOrders.length),
          Expanded(
            child: allOrders.isEmpty
                ? _buildEmptyOrders()
                : ListView(
                    padding: const EdgeInsets.fromLTRB(AppDimensions.lg, AppDimensions.sm, AppDimensions.lg, 100),
                    children: [
                      if ((_filter == 'All' || _filter == 'Arriving') && arrivingOrders.isNotEmpty) ...[
                        _buildSectionHeading(
                          'Arriving (${arrivingOrders.length})',
                          Icons.local_shipping_outlined,
                          AppColors.terracotta,
                        ),
                        const SizedBox(height: AppDimensions.sm),
                        ...arrivingOrders.map((o) => _buildOrderCard(o, isArriving: true)),
                        const SizedBox(height: AppDimensions.lg),
                      ],
                      if ((_filter == 'All' || _filter == 'History') && historyOrders.isNotEmpty) ...[
                        _buildSectionHeading(
                          'Order History (${historyOrders.length})',
                          Icons.history_rounded,
                          AppColors.oliveGreen,
                        ),
                        const SizedBox(height: AppDimensions.sm),
                        ...historyOrders.map((o) => _buildOrderCard(o, isArriving: false)),
                      ],
                      if (_filter == 'Arriving' && arrivingOrders.isEmpty)
                        _buildEmptyFiltered('No orders currently arriving.'),
                      if (_filter == 'History' && historyOrders.isEmpty)
                        _buildEmptyFiltered('No past order history yet.'),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildBulkQuickBar(BuildContext context) {
    return Container(
      color: AppColors.cream.withValues(alpha: 0.65),
      padding: const EdgeInsets.fromLTRB(AppDimensions.lg, 10, AppDimensions.lg, 6),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            ActionChip(
              avatar: const Icon(Icons.assignment_turned_in_outlined, size: 16, color: AppColors.terracotta),
              label: const Text('Bulk Requirements & Status', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              backgroundColor: AppColors.surface,
              side: BorderSide(color: AppColors.terracotta.withValues(alpha: 0.3)),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const B2BRequirementsScreen())),
            ),
            const SizedBox(width: 8),
            ActionChip(
              avatar: const Icon(Icons.post_add_rounded, size: 16, color: AppColors.brown),
              label: const Text('Post Bulk', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              backgroundColor: AppColors.surface,
              side: const BorderSide(color: AppColors.borderLight),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const B2BRequirementFormScreen())),
            ),
            const SizedBox(width: 8),
            ActionChip(
              avatar: const Icon(Icons.mark_chat_read_outlined, size: 16, color: AppColors.oliveGreen),
              label: const Text('Bulk Enquiries', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              backgroundColor: AppColors.surface,
              side: const BorderSide(color: AppColors.borderLight),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const B2BEnquiriesScreen())),
            ),
            const SizedBox(width: 8),
            ActionChip(
              avatar: const Icon(Icons.local_shipping_outlined, size: 16, color: AppColors.mustardGold),
              label: const Text('Bulk Orders', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              backgroundColor: AppColors.surface,
              side: const BorderSide(color: AppColors.borderLight),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const B2BOrdersScreen())),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterChips(int arrivingCount, int historyCount) {
    final tabs = [
      ('All', 'All (${arrivingCount + historyCount})'),
      ('Arriving', 'Arriving ($arrivingCount)'),
      ('History', 'History ($historyCount)'),
    ];
    return Container(
      color: AppColors.surface,
      padding: const EdgeInsets.symmetric(horizontal: AppDimensions.lg, vertical: 10),
      child: Row(
        children: tabs.map((t) {
          final selected = _filter == t.$1;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(t.$2),
              selected: selected,
              selectedColor: AppColors.terracotta.withValues(alpha: 0.14),
              labelStyle: TextStyle(
                color: selected ? AppColors.terracotta : AppColors.charcoal,
                fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                fontSize: 12,
              ),
              side: BorderSide(color: selected ? AppColors.terracotta : AppColors.borderLight),
              onSelected: (_) => setState(() => _filter = t.$1),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildSectionHeading(String title, IconData icon, Color color) {
    return Row(
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 6),
        Text(
          title,
          style: AppTextStyles.titleSmall.copyWith(fontWeight: FontWeight.bold, color: AppColors.charcoal),
        ),
      ],
    );
  }

  Widget _buildOrderCard(MarketplaceOrder order, {required bool isArriving}) {
    final firstItem = order.items.isNotEmpty ? order.items.first : null;
    final linkedProduct = firstItem != null ? DataService().getProduct(firstItem.productId) : null;
    final imageUrl = linkedProduct != null && linkedProduct.imageUrls.isNotEmpty
        ? linkedProduct.imageUrls.first
        : '';

    Color badgeColor;
    String statusText;
    switch (order.status) {
      case OrderStatus.shipped:
        badgeColor = AppColors.terracotta;
        statusText = 'Arriving • Shipped';
        break;
      case OrderStatus.processing:
        badgeColor = AppColors.mustardGold;
        statusText = 'Arriving • Preparing';
        break;
      case OrderStatus.confirmed:
      case OrderStatus.pending:
        badgeColor = AppColors.brown;
        statusText = 'Arriving • Confirmed';
        break;
      case OrderStatus.delivered:
        badgeColor = AppColors.oliveGreen;
        statusText = 'Delivered';
        break;
      case OrderStatus.cancelled:
        badgeColor = AppColors.error;
        statusText = 'Cancelled';
        break;
      case OrderStatus.returned:
        badgeColor = AppColors.textSecondary;
        statusText = 'Returned';
        break;
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => OrderTrackingScreen(order: order)),
        ),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(AppDimensions.md),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isArriving ? AppColors.terracotta.withValues(alpha: 0.3) : AppColors.borderLight,
            ),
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
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('#${order.orderNumber}', style: AppTextStyles.titleSmall.copyWith(fontWeight: FontWeight.bold)),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: badgeColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      statusText,
                      style: TextStyle(color: badgeColor, fontSize: 11, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: SizedBox(
                      width: 60,
                      height: 60,
                      child: AdaptiveProductImage(
                        imageUrl: imageUrl,
                        category: linkedProduct?.category,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          firstItem?.productName ?? 'Handcrafted Order',
                          style: AppTextStyles.titleSmall.copyWith(color: AppColors.charcoal),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (order.items.length > 1)
                          Text(
                            '+${order.items.length - 1} more item(s)',
                            style: AppTextStyles.caption.copyWith(color: AppColors.textSecondary),
                          ),
                        const SizedBox(height: 4),
                        Text(
                          '₹${order.total.toInt()} • ${order.paymentMethod} • ${_formatDate(order.createdAt)}',
                          style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyOrders() {
    return Center(
      child: Text('No orders placed yet.', style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary)),
    );
  }

  Widget _buildEmptyFiltered(String message) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48),
      child: Center(
        child: Text(message, style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary)),
      ),
    );
  }

  Widget _buildSingleOrderDetail(BuildContext context, MarketplaceOrder initialOrder) {
    final lang = LanguageProvider.of(context);
    final order = DataService().getOrder(initialOrder.id) ?? initialOrder;
    final firstItem = order.items.isNotEmpty ? order.items.first : null;
    final linkedProduct = firstItem != null ? DataService().getProduct(firstItem.productId) : null;
    final imageUrl = linkedProduct != null && linkedProduct.imageUrls.isNotEmpty
        ? linkedProduct.imageUrls.first
        : '';

    final canCancel = order.status == OrderStatus.pending ||
        order.status == OrderStatus.confirmed ||
        order.status == OrderStatus.processing;
    final canReturnOrReview = order.status == OrderStatus.delivered;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(lang.t('orderDetails'), style: AppTextStyles.headlineSmall.copyWith(color: AppColors.cream)),
        backgroundColor: AppColors.brown,
        foregroundColor: AppColors.cream,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppDimensions.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('#${order.orderNumber}', style: AppTextStyles.headlineMedium),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.terracotta.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    order.status.name.toUpperCase(),
                    style: const TextStyle(color: AppColors.terracotta, fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text('Placed on ${_formatDate(order.createdAt)}', style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary)),
            if ((order.shippingAddress ?? '').isNotEmpty) ...[
              const SizedBox(height: 4),
              Text('Delivery: ${order.shippingAddress}', style: AppTextStyles.caption.copyWith(color: AppColors.textSecondary)),
            ],
            const SizedBox(height: AppDimensions.xxl),
            _buildTimeline(context, order),
            const SizedBox(height: AppDimensions.xxl),
            Container(
              padding: const EdgeInsets.all(AppDimensions.md),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 4, offset: const Offset(0, 1))],
              ),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppDimensions.radiusSM),
                    child: SizedBox(
                      width: 64,
                      height: 64,
                      child: AdaptiveProductImage(
                        imageUrl: imageUrl,
                        category: linkedProduct?.category,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppDimensions.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(firstItem?.productName ?? 'Handcrafted Item', style: AppTextStyles.titleSmall),
                        const SizedBox(height: 2),
                        Text('Qty: ${firstItem?.quantity ?? 1} • ${order.paymentMethod}', style: AppTextStyles.caption),
                      ],
                    ),
                  ),
                  Text('₹${order.total.toInt()}', style: AppTextStyles.titleMedium.copyWith(color: AppColors.terracotta)),
                ],
              ),
            ),
            const SizedBox(height: AppDimensions.xl),
            if (canReviewButton(canReturnOrReview)) ...[
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () => _showReviewSheet(order),
                  icon: const Icon(Icons.star_outline_rounded, size: 18),
                  label: const Text('Rate & Review Product'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.terracotta,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => _showReturnSheet(order),
                  icon: const Icon(Icons.assignment_return_outlined, size: 18),
                  label: const Text('Request Return / Refund'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.brown,
                    side: const BorderSide(color: AppColors.brown),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
            if (canCancel) ...[
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => _confirmCancelOrder(order),
                  icon: const Icon(Icons.cancel_outlined, size: 18),
                  label: const Text('Cancel Order'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.error,
                    side: const BorderSide(color: AppColors.error),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => _showSupportSheet(order),
                icon: const Icon(Icons.support_agent_outlined, size: 18),
                label: const Text('Raise Complaint / Support'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.charcoal,
                  side: const BorderSide(color: AppColors.borderLight),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  bool canReviewButton(bool canReview) => canReview;

  Future<void> _confirmCancelOrder(MarketplaceOrder order) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel Order?'),
        content: Text('Are you sure you want to cancel order #${order.orderNumber}?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('No')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Yes, Cancel', style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
    if (confirm == true) {
      DataService().updateOrderStatus(order.id, OrderStatus.cancelled);
      if (mounted) {
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Order cancelled successfully.')),
        );
      }
    }
  }

  void _showReturnSheet(MarketplaceOrder order) {
    String reason = 'Damaged / Defective item';
    final reasons = ['Damaged / Defective item', 'Wrong item received', 'Quality not as expected', 'Changed my mind'];
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Request Return / Refund', style: AppTextStyles.titleMedium.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              ...reasons.map((r) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      reason == r ? Icons.radio_button_checked : Icons.radio_button_off,
                      color: AppColors.terracotta,
                    ),
                    title: Text(r),
                    onTap: () => setModalState(() => reason = r),
                  )),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    DataService().updateOrderStatus(order.id, OrderStatus.returned);
                    Navigator.pop(ctx);
                    if (mounted) {
                      setState(() {});
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Return requested for #${order.orderNumber} ($reason).')),
                      );
                    }
                  },
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.terracotta, foregroundColor: Colors.white),
                  child: const Text('Submit Return Request'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showReviewSheet(MarketplaceOrder order) {
    int stars = 5;
    final commentCtrl = TextEditingController();
    final firstItem = order.items.isNotEmpty ? order.items.first : null;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Rate ${firstItem?.productName ?? "Product"}', style: AppTextStyles.titleMedium.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              Row(
                children: List.generate(5, (i) {
                  final val = i + 1;
                  return IconButton(
                    onPressed: () => setModalState(() => stars = val),
                    icon: Icon(
                      val <= stars ? Icons.star_rounded : Icons.star_border_rounded,
                      color: AppColors.mustardGold,
                      size: 32,
                    ),
                  );
                }),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: commentCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  hintText: 'Share your experience with craftsmanship & quality...',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    DataService().addReview(
                      Review(
                        id: 'rev_${DateTime.now().millisecondsSinceEpoch}',
                        buyerId: AuthService().userEmail ?? 'b_1',
                        buyerName: AuthService().userName == 'Artisan' ? 'Raju' : AuthService().userName,
                        storeId: order.storeId,
                        productId: firstItem?.productId ?? 'p_1',
                        rating: stars.toDouble(),
                        comment: commentCtrl.text.trim().isNotEmpty ? commentCtrl.text.trim() : 'Great handcrafted quality!',
                        createdAt: DateTime.now(),
                      ),
                    );
                    Navigator.pop(ctx);
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Thank you! Your review has been submitted.'), backgroundColor: AppColors.oliveGreen),
                      );
                    }
                  },
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.terracotta, foregroundColor: Colors.white),
                  child: const Text('Submit Review'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showSupportSheet(MarketplaceOrder order) {
    final ctrl = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Support / Complaint (#${order.orderNumber})', style: AppTextStyles.titleMedium.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            TextField(
              controller: ctrl,
              maxLines: 3,
              decoration: const InputDecoration(
                hintText: 'Describe your issue (delivery delay, item query, refund status)...',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Support ticket raised for #${order.orderNumber}. Our team will contact you shortly.'),
                        backgroundColor: AppColors.oliveGreen,
                      ),
                    );
                  }
                },
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.brown, foregroundColor: Colors.white),
                child: const Text('Submit Ticket'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTimeline(BuildContext context, MarketplaceOrder order) {
    final lang = LanguageProvider.of(context);
    final stage = switch (order.status) {
      OrderStatus.pending || OrderStatus.confirmed => 1,
      OrderStatus.processing => 2,
      OrderStatus.shipped => 3,
      OrderStatus.delivered => 5,
      OrderStatus.cancelled || OrderStatus.returned => 1,
    };

    final steps = [
      _TimelineStep(lang.t('orderPlaced'), _formatDate(order.createdAt), stage >= 1),
      _TimelineStep(lang.t('packed'), stage >= 2 ? 'Packed by artisan' : 'Pending', stage >= 2),
      _TimelineStep(lang.t('shipped'), stage >= 3 ? 'In transit' : 'Awaiting dispatch', stage >= 3),
      _TimelineStep(lang.t('outForDelivery'), stage >= 4 ? 'Arriving soon' : 'Upcoming', stage >= 4),
      _TimelineStep(lang.t('delivered'), stage >= 5 ? _formatDate(order.updatedAt) : 'Expected soon', stage >= 5),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(lang.t('tracking'), style: AppTextStyles.titleMedium),
        const SizedBox(height: AppDimensions.lg),
        ...List.generate(steps.length, (i) {
          final step = steps[i];
          final isLast = i == steps.length - 1;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: step.completed ? AppColors.oliveGreen : AppColors.warmBeige,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      step.completed ? Icons.check : Icons.circle,
                      size: 14,
                      color: step.completed ? AppColors.cream : AppColors.textSecondary,
                    ),
                  ),
                  if (!isLast)
                    Container(width: 2, height: 40, color: step.completed ? AppColors.oliveGreen : AppColors.borderLight),
                ],
              ),
              const SizedBox(width: AppDimensions.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(step.title, style: AppTextStyles.titleSmall.copyWith(
                      color: step.completed ? AppColors.charcoal : AppColors.textSecondary,
                    )),
                    Text(step.time, style: AppTextStyles.caption),
                  ],
                ),
              ),
            ],
          );
        }),
      ],
    );
  }
}

class _TimelineStep {
  final String title;
  final String time;
  final bool completed;
  const _TimelineStep(this.title, this.time, this.completed);
}
