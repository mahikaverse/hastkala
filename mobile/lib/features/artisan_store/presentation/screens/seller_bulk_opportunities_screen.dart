import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/guidance/guidance.dart';
import '../../../../core/localization/language_provider.dart';
import '../../../../core/models/marketplace_order.dart';
import '../../../../core/services/data_service.dart';
import '../../../b2b/models/b2b_requirement.dart';
import '../../../b2b/services/b2b_service.dart';

class SellerBulkOpportunitiesScreen extends StatefulWidget {
  const SellerBulkOpportunitiesScreen({super.key});

  @override
  State<SellerBulkOpportunitiesScreen> createState() =>
      _SellerBulkOpportunitiesScreenState();
}

class _SellerBulkOpportunitiesScreenState
    extends State<SellerBulkOpportunitiesScreen> {
  final B2BService _service = B2BService();
  List<B2BRequirement> _opportunities = [];
  bool _isLoading = true;
  final Set<String> _acceptedOpportunityIds = {};
  final Set<String> _rejectedOpportunityIds = {};

  @override
  void initState() {
    super.initState();
    _loadOpportunities();
  }

  Future<void> _loadOpportunities() async {
    if (mounted) setState(() => _isLoading = true);
    final acceptedIds = await _service.getAcceptedIds();
    final rejectedIds = await _service.getRejectedIds();
    final opportunities = await _service.getRequirements(status: 'active');
    opportunities.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    if (opportunities.isEmpty) {
      opportunities.addAll(_getSampleOpportunities());
    }
    if (!mounted) return;
    setState(() {
      _acceptedOpportunityIds
        ..clear()
        ..addAll(acceptedIds);
      _rejectedOpportunityIds
        ..clear()
        ..addAll(rejectedIds);
      _opportunities = opportunities
          .where((o) => !_rejectedOpportunityIds.contains(o.id))
          .toList();
      _isLoading = false;
    });
  }

  List<B2BRequirement> _getSampleOpportunities() {
    return [
      B2BRequirement(
        id: 'sample-b2b-1',
        buyerId: 'Heritage Crafts House (Delhi)',
        title: '50 Handcrafted Wooden Carved Jewelry Boxes',
        description:
            'Need 50 units of seasoned Sheesham/Teak wood boxes with traditional brass inlay work for corporate gifting hampers.',
        category: 'Woodwork',
        craftType: 'Wood Carving & Brass Inlay',
        material: 'Teak / Sheesham Wood',
        quantity: 50,
        budgetMin: 22500,
        budgetMax: 27500,
        deliveryLocation: 'New Delhi, Delhi',
        deadline: DateTime.now().add(const Duration(days: 25)),
        status: RequirementStatus.active,
        createdAt: DateTime.now().subtract(const Duration(hours: 3)),
        updatedAt: DateTime.now().subtract(const Duration(hours: 3)),
      ),
      B2BRequirement(
        id: 'sample-b2b-2',
        buyerId: 'The Oberoi Luxury Hotels (Jaipur)',
        title: '100 Terracotta Festive Decorative Planters',
        description:
            'Requirement for 100 hand-moulded terracotta painted planters with traditional peacock and floral motifs for hotel suites.',
        category: 'Pottery & Ceramics',
        craftType: 'Terracotta Pottery',
        material: 'Clay',
        quantity: 100,
        budgetMin: 18000,
        budgetMax: 24000,
        deliveryLocation: 'Jaipur, Rajasthan',
        deadline: DateTime.now().add(const Duration(days: 35)),
        status: RequirementStatus.active,
        createdAt: DateTime.now().subtract(const Duration(days: 1)),
        updatedAt: DateTime.now().subtract(const Duration(days: 1)),
      ),
      B2BRequirement(
        id: 'sample-b2b-3',
        buyerId: 'Ananya Ethnic Boutique (Mumbai)',
        title: '30 Handwoven Banarasi Silk Shawls & Stoles',
        description:
            'Authentic handloom pure silk shawls with intricate zari border for an upcoming festive wedding exhibition.',
        category: 'Textiles & Handloom',
        craftType: 'Handloom Weaving',
        material: 'Pure Silk & Zari',
        quantity: 30,
        budgetMin: 38000,
        budgetMax: 48000,
        deliveryLocation: 'Mumbai, Maharashtra',
        deadline: DateTime.now().add(const Duration(days: 20)),
        status: RequirementStatus.active,
        createdAt: DateTime.now().subtract(const Duration(days: 2)),
        updatedAt: DateTime.now().subtract(const Duration(days: 2)),
      ),
      B2BRequirement(
        id: 'sample-b2b-4',
        buyerId: 'Spiritual Living Home Decor (Varanasi)',
        title: '40 Handcrafted Brass Pooja Bell & Thali Sets',
        description:
            '40 sets of heavy bell-metal/brass pooja thalis with engraved motifs and matching temple bells.',
        category: 'Metalwork',
        craftType: 'Brass Casting & Engraving',
        material: 'Solid Brass',
        quantity: 40,
        budgetMin: 28000,
        budgetMax: 34000,
        deliveryLocation: 'Varanasi, Uttar Pradesh',
        deadline: DateTime.now().add(const Duration(days: 30)),
        status: RequirementStatus.active,
        createdAt: DateTime.now().subtract(const Duration(days: 3)),
        updatedAt: DateTime.now().subtract(const Duration(days: 3)),
      ),
    ];
  }

  void _markAccepted(String id) {
    setState(() {
      _acceptedOpportunityIds.add(id);
    });
  }

  void _markRejected(String id) {
    setState(() {
      _rejectedOpportunityIds.add(id);
      _opportunities.removeWhere((o) => o.id == id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final lang = LanguageProvider.of(context);
    return ScreenGuidanceScope(
      contextData: ScreenContextData(
        route: '/seller-bulk-opportunities',
        screenId: 'seller_bulk_opportunities',
        title: lang.t('opportunitiesForYou'),
        purpose: 'Review and accept or reject active B2B bulk buyer requirements.',
        formState: {'opportunitiesCount': _opportunities.length},
      ),
      child: Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.brown,
        foregroundColor: AppColors.cream,
        title: Text(lang.t('opportunitiesForYou')),
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.terracotta),
            )
          : _opportunities.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.work_outline_rounded,
                          size: 48,
                          color: AppColors.oliveGreen.withValues(alpha: 0.6),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          lang.t('b2bNoRequirements'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: AppColors.charcoal,
                          ),
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: _loadOpportunities,
                          icon: const Icon(Icons.refresh_rounded, size: 18),
                          label: Text(lang.t('refresh')),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.terracotta,
                            side: const BorderSide(color: AppColors.terracotta),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadOpportunities,
                  color: AppColors.terracotta,
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                    itemCount: _opportunities.length,
                    itemBuilder: (context, index) {
                      final opp = _opportunities[index];
                      final isAccepted = _acceptedOpportunityIds.contains(opp.id);
                      return _OpportunityCard(
                        opportunity: opp,
                        isAccepted: isAccepted,
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => BulkOpportunityDetailScreen(
                                opportunity: opp,
                                isAccepted: isAccepted,
                                onAccept: () => _markAccepted(opp.id),
                                onReject: () => _markRejected(opp.id),
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
      ),
    );
  }
}

class _OpportunityCard extends StatelessWidget {
  final B2BRequirement opportunity;
  final bool isAccepted;
  final VoidCallback onTap;

  const _OpportunityCard({
    required this.opportunity,
    required this.isAccepted,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final lang = LanguageProvider.of(context);
    final budget = _formatBudget(opportunity);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isAccepted ? AppColors.oliveGreen : AppColors.borderLight,
            width: isAccepted ? 1.5 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.terracotta.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.handshake_rounded,
                    color: AppColors.terracotta,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        opportunity.title,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.charcoal,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        opportunity.category,
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.charcoal.withValues(alpha: 0.65),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                if (isAccepted)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.oliveGreen.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      lang.t('orderAccepted'),
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: AppColors.oliveGreen,
                      ),
                    ),
                  )
                else
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.warmBeige.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      lang.t('b2bActive'),
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: AppColors.brown,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              opportunity.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                color: AppColors.charcoal.withValues(alpha: 0.8),
                height: 1.4,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                _InfoPill(
                  icon: Icons.inventory_2_outlined,
                  label: '${lang.t('b2bQty')}: ${opportunity.quantity} pcs',
                ),
                if (budget != null)
                  _InfoPill(
                    icon: Icons.currency_rupee_rounded,
                    label: budget,
                    highlight: true,
                  ),
                if (opportunity.deliveryLocation != null &&
                    opportunity.deliveryLocation!.isNotEmpty)
                  _InfoPill(
                    icon: Icons.location_on_outlined,
                    label: opportunity.deliveryLocation!,
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                if (opportunity.deadline != null)
                  Row(
                    children: [
                      const Icon(Icons.timer_outlined, size: 14, color: AppColors.textSecondary),
                      const SizedBox(width: 4),
                      Text(
                        '${lang.t('b2bDeadline')}: ${_formatDate(opportunity.deadline!)}',
                        style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                      ),
                    ],
                  )
                else
                  const SizedBox.shrink(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: isAccepted ? AppColors.oliveGreen : AppColors.terracotta,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        isAccepted ? lang.t('orderAccepted') : lang.t('viewRequest'),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(Icons.arrow_forward_rounded, size: 13, color: Colors.white),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class BulkOpportunityDetailScreen extends StatefulWidget {
  final B2BRequirement opportunity;
  final bool isAccepted;
  final VoidCallback onAccept;
  final VoidCallback? onReject;

  const BulkOpportunityDetailScreen({
    super.key,
    required this.opportunity,
    required this.isAccepted,
    required this.onAccept,
    this.onReject,
  });

  @override
  State<BulkOpportunityDetailScreen> createState() =>
      _BulkOpportunityDetailScreenState();
}

class _BulkOpportunityDetailScreenState extends State<BulkOpportunityDetailScreen> {
  late bool _accepted;

  @override
  void initState() {
    super.initState();
    _accepted = widget.isAccepted;
  }

  void _confirmAndAcceptOrder(BuildContext context, LanguageProvider lang) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        final opp = widget.opportunity;
        final budget = _formatBudget(opp);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.terracotta.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.verified_rounded, color: AppColors.terracotta, size: 24),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        lang.t('acceptOrder'),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppColors.charcoal,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.warmBeige.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        opp.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          color: AppColors.charcoal,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '${lang.t('b2bQty')}: ${opp.quantity} pcs',
                            style: const TextStyle(fontSize: 13, color: AppColors.charcoal),
                          ),
                          if (budget != null)
                            Text(
                              budget,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: AppColors.brown,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.check_circle_outline_rounded, color: AppColors.oliveGreen, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'By accepting, this bulk order will be assigned to your workshop. You agree to dispatch within the promised delivery deadline.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.charcoal.withValues(alpha: 0.8),
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.pop(sheetContext);
                      _executeAcceptOrder(context, lang);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.terracotta,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    child: Text(
                      lang.t('confirmAcceptOrder'),
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _executeAcceptOrder(BuildContext context, LanguageProvider lang) {
    final opp = widget.opportunity;
    final totalAmount = (opp.budgetMax ?? opp.budgetMin ?? 25000).toDouble();

    final data = DataService();
    final artisanId = data.artisanProfiles.isNotEmpty ? data.artisanProfiles.first.id : 'ap_1';
    final artisanName = data.artisanProfiles.isNotEmpty ? data.artisanProfiles.first.name : 'Artisan Seller';
    final storeId = data.stores.isNotEmpty ? data.stores.first.id : 'st_1';

    final newOrder = MarketplaceOrder(
      id: 'b2b-ord-${DateTime.now().millisecondsSinceEpoch}',
      orderNumber: 'HK-B2B-${DateTime.now().millisecondsSinceEpoch % 100000}',
      buyerId: opp.buyerId,
      storeId: storeId,
      artisanId: artisanId,
      items: [
        OrderItem(
          id: 'item-${opp.id}',
          productId: opp.id,
          productName: opp.title,
          price: opp.quantity > 0 ? (totalAmount / opp.quantity) : totalAmount,
          quantity: opp.quantity > 0 ? opp.quantity : 1,
        ),
      ],
      subtotal: totalAmount,
      shippingCost: 0,
      total: totalAmount,
      status: OrderStatus.confirmed,
      shippingAddress: opp.deliveryLocation ?? 'Delivery address on record',
      paymentMethod: 'Escrow B2B Transfer',
      notes: opp.description,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    data.createOrder(newOrder);
    B2BService().acceptOpportunity(
      opp,
      artisanId: artisanId,
      artisanName: artisanName,
    );
    HapticFeedback.mediumImpact();

    setState(() {
      _accepted = true;
    });
    widget.onAccept();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle_rounded, color: Colors.white, size: 22),
            const SizedBox(width: 10),
            Expanded(child: Text(lang.t('orderAcceptedSuccess'))),
          ],
        ),
        backgroundColor: AppColors.oliveGreen,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  Future<void> _confirmAndRejectOrder(BuildContext context, LanguageProvider lang) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reject Bulk Request?'),
        content: const Text('This bulk order request will be removed from your opportunities list.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(lang.t('cancel')),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error, foregroundColor: Colors.white),
            child: const Text('Reject'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await B2BService().rejectOpportunity(widget.opportunity.id);
    widget.onReject?.call();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Bulk order request rejected'),
        backgroundColor: AppColors.charcoal,
      ),
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final lang = LanguageProvider.of(context);
    final opp = widget.opportunity;
    final budget = _formatBudget(opp);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.brown,
        foregroundColor: AppColors.cream,
        title: Text(lang.t('bulkOrderRequest')),
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.borderLight)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            width: double.infinity,
            child: _accepted
                ? Container(
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    decoration: BoxDecoration(
                      color: AppColors.oliveGreen.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.oliveGreen),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.check_circle_rounded, color: AppColors.oliveGreen, size: 20),
                        const SizedBox(width: 8),
                        Text(
                          lang.t('orderAccepted'),
                          style: const TextStyle(
                            color: AppColors.oliveGreen,
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  )
                : Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _confirmAndRejectOrder(context, lang),
                          icon: const Icon(Icons.close_rounded, size: 18),
                          label: const Text(
                            'Reject',
                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.error,
                            side: const BorderSide(color: AppColors.error, width: 1.5),
                            padding: const EdgeInsets.symmetric(vertical: 15),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton.icon(
                          onPressed: () => _confirmAndAcceptOrder(context, lang),
                          icon: const Icon(Icons.check_circle_outline_rounded),
                          label: Text(
                            lang.t('acceptOrder'),
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.terracotta,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 15),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 30),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.warmBeige.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.borderLight),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.terracotta,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        'B2B',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    if (_accepted)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.oliveGreen.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          lang.t('orderAccepted'),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: AppColors.oliveGreen,
                          ),
                        ),
                      )
                    else
                      Text(
                        lang.t('b2bActive'),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: AppColors.oliveGreen,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  opp.title,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.charcoal,
                    height: 1.25,
                  ),
                ),
                if (budget != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          lang.t('estimatedEarnings'),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.charcoal,
                          ),
                        ),
                        Text(
                          budget,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppColors.terracotta,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),

          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.borderLight),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: AppColors.brown,
                  child: const Icon(Icons.business_rounded, color: AppColors.cream, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        opp.buyerId,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: AppColors.charcoal,
                        ),
                      ),
                      const Text(
                        'Verified B2B Buyer',
                        style: TextStyle(fontSize: 12, color: AppColors.oliveGreen, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.borderLight),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  lang.t('b2bDescription'),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.charcoal,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  opp.description,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.45,
                    color: AppColors.charcoal.withValues(alpha: 0.85),
                  ),
                ),
                const SizedBox(height: 14),
                _DetailRow(lang.t('b2bQty').trim(), '${opp.quantity} pieces'),
                if (budget != null) _DetailRow(lang.t('b2bBudget').trim(), budget),
                _DetailRow(lang.t('b2bCategory'), opp.category),
                if (opp.craftType != null) _DetailRow(lang.t('b2bCraftType'), opp.craftType!),
                if (opp.material != null) _DetailRow(lang.t('b2bMaterial'), opp.material!),
                if (opp.deliveryLocation != null)
                  _DetailRow(lang.t('b2bLocation'), opp.deliveryLocation!),
                if (opp.deadline != null)
                  _DetailRow(lang.t('b2bDeadline'), _formatDate(opp.deadline!)),
                if (opp.customization != null && opp.customization!.isNotEmpty)
                  _DetailRow(lang.t('b2bCustomization'), opp.customization!),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool highlight;

  const _InfoPill({
    required this.icon,
    required this.label,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: highlight
            ? AppColors.terracotta.withValues(alpha: 0.1)
            : AppColors.warmBeige.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: highlight
              ? AppColors.terracotta.withValues(alpha: 0.35)
              : AppColors.borderLight,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: highlight ? AppColors.terracotta : AppColors.textSecondary),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: highlight ? FontWeight.bold : FontWeight.w600,
              color: highlight ? AppColors.terracotta : AppColors.charcoal,
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;

  const _DetailRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 115,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.charcoal,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String? _formatBudget(B2BRequirement r) {
  if (r.budgetMin == null && r.budgetMax == null) return null;
  if (r.budgetMin != null && r.budgetMax != null) {
    return '₹${r.budgetMin!.round()} – ₹${r.budgetMax!.round()}';
  }
  if (r.budgetMax != null) return 'Up to ₹${r.budgetMax!.round()}';
  return 'From ₹${r.budgetMin!.round()}';
}

String _formatDate(DateTime dt) {
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
}
