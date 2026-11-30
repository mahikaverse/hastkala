import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/localization/language_provider.dart';
import '../../../../core/models/marketplace_order.dart';
import '../../../../core/services/data_service.dart';
import '../../../../core/widgets/skeleton.dart';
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

  @override
  void initState() {
    super.initState();
    _loadOpportunities();
  }

  Future<void> _loadOpportunities() async {
    if (mounted) setState(() => _isLoading = true);
    final opportunities = await _service.getRequirements(status: 'active');
    opportunities.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    if (opportunities.isEmpty) {
      opportunities.addAll(_getSampleOpportunities());
    }
    if (!mounted) return;
    setState(() {
      _opportunities = opportunities;
      _isLoading = false;
    });
  }

  List<B2BRequirement> _getSampleOpportunities() {
    return [
      B2BRequirement(
        id: 'sample-b2b-1',
        buyerId: 'Heritage Crafts Export House (Delhi)',
        title: '50 Handcrafted Wooden Carved Jewelry Boxes',
        description: 'Need 50 units of seasoned Sheesham/Teak wood boxes with traditional brass inlay work for luxury corporate gifting hampers.',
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
        description: 'Requirement for 100 hand-moulded terracotta painted planters with traditional peacock and floral motifs for hotel suites.',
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
        description: 'Authentic handloom pure silk shawls with intricate zari border for an upcoming festive wedding exhibition.',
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
        description: '40 sets of heavy bell-metal/brass pooja thalis with engraved Gayatri mantra and matching temple bells.',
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
      B2BRequirement(
        id: 'sample-b2b-5',
        buyerId: 'Green Earth Home Decor (Bengaluru)',
        title: '60 Hand-painted Blue Pottery Dinner Plates',
        description: '60 pieces of authentic lead-free glazed Jaipur blue pottery dinner plates for a sustainable home boutique chain.',
        category: 'Pottery & Ceramics',
        craftType: 'Jaipur Blue Pottery',
        material: 'Quartz Stone & Glass Glaze',
        quantity: 60,
        budgetMin: 30000,
        budgetMax: 38000,
        deliveryLocation: 'Bengaluru, Karnataka',
        deadline: DateTime.now().add(const Duration(days: 40)),
        status: RequirementStatus.active,
        createdAt: DateTime.now().subtract(const Duration(days: 4)),
        updatedAt: DateTime.now().subtract(const Duration(days: 4)),
      ),
    ];
  }

  void _markAccepted(String id) {
    setState(() {
      _acceptedOpportunityIds.add(id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final lang = LanguageProvider.of(context);
    return Scaffold(
      backgroundColor: AppColors.frenchPorcelain,
      appBar: AppBar(
        backgroundColor: AppColors.brown,
        foregroundColor: AppColors.frenchPorcelain,
        title: Text(lang.t('opportunitiesForYou')),
      ),
      body: _isLoading
          ? _buildSkeletonLoading()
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
                          color: AppColors.farmersMarket.withValues(alpha: 0.6),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          lang.t('b2bNoRequirements'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: AppColors.umbra,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadOpportunities,
                  color: AppColors.farmersMarket,
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _opportunities.length,
                    itemBuilder: (context, index) {
                      final opportunity = _opportunities[index];
                      final isAccepted = _acceptedOpportunityIds.contains(opportunity.id);
                      return _OpportunityCard(
                        opportunity: opportunity,
                        index: index,
                        isAccepted: isAccepted,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => SellerBulkOpportunityDetailsScreen(
                              opportunity: opportunity,
                              isAccepted: isAccepted,
                              onAccept: () => _markAccepted(opportunity.id),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
    );
  }

  Widget _buildSkeletonLoading() {
    return Shimmer(
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: 4,
        itemBuilder: (context, index) {
          final color = AppColors.cardColors[index % AppColors.cardColors.length];
          return Card(
            margin: const EdgeInsets.only(bottom: 14),
            color: color,
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SkeletonBox(width: 44, height: 44, radius: 12),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: const [
                            SkeletonBox(width: 200, height: 16, radius: 4),
                            SizedBox(height: 6),
                            SkeletonBox(width: 130, height: 12, radius: 4),
                          ],
                        ),
                      ),
                      const SkeletonBox(width: 60, height: 22, radius: 8),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const SkeletonBox(width: double.infinity, height: 12, radius: 4),
                  const SizedBox(height: 6),
                  const SkeletonBox(width: 220, height: 12, radius: 4),
                  const SizedBox(height: 14),
                  Row(
                    children: const [
                      SkeletonBox(width: 80, height: 24, radius: 12),
                      SizedBox(width: 8),
                      SkeletonBox(width: 90, height: 24, radius: 12),
                      SizedBox(width: 8),
                      SkeletonBox(width: 70, height: 24, radius: 12),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _OpportunityCard extends StatelessWidget {
  const _OpportunityCard({
    required this.opportunity,
    required this.index,
    required this.isAccepted,
    required this.onTap,
  });

  final B2BRequirement opportunity;
  final int index;
  final bool isAccepted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final lang = LanguageProvider.of(context);
    final budget = _formatBudget(opportunity);
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      color: AppColors.cardColors[index % AppColors.cardColors.length],
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isAccepted ? const Color(0xFF2E7D32) : Colors.black.withValues(alpha: 0.05),
          width: isAccepted ? 1.5 : 1.0,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.umbra.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.handshake_rounded, color: AppColors.umbra, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          opportunity.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppColors.umbra,
                            height: 1.25,
                          ),
                        ),
                        if (opportunity.buyerId.isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(
                            opportunity.buyerId,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.umbra.withValues(alpha: 0.65),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (isAccepted)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE8F5E9),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFF2E7D32)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.check_circle_rounded, size: 13, color: Color(0xFF2E7D32)),
                          const SizedBox(width: 4),
                          Text(
                            lang.t('orderAccepted'),
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF2E7D32)),
                          ),
                        ],
                      ),
                    )
                  else
                    _StatusBadge(label: lang.t('b2bActive')),
                ],
              ),
              if (opportunity.description.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  opportunity.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.umbra.withValues(alpha: 0.8),
                    height: 1.35,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  if (opportunity.quantity > 0)
                    _InfoChip(
                      icon: Icons.inventory_2_outlined,
                      label: '${opportunity.quantity} pcs',
                    ),
                  if (budget != null)
                    _InfoChip(
                      icon: Icons.currency_rupee,
                      label: budget,
                      highlight: true,
                    ),
                  if (opportunity.deliveryLocation?.isNotEmpty == true)
                    _InfoChip(
                      icon: Icons.location_on_outlined,
                      label: opportunity.deliveryLocation!,
                    ),
                  if (opportunity.craftType?.isNotEmpty == true)
                    _InfoChip(
                      icon: Icons.brush_outlined,
                      label: opportunity.craftType!,
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  if (opportunity.deadline != null)
                    Row(
                      children: [
                        const Icon(Icons.timer_outlined, size: 14, color: AppColors.textSecondary),
                        const SizedBox(width: 4),
                        Text(
                          'Deadline: ${_formatDate(opportunity.deadline!)}',
                          style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: isAccepted ? const Color(0xFF2E7D32) : AppColors.umbra,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          isAccepted ? lang.t('orderAccepted') : lang.t('viewRequest'),
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.frenchPorcelain),
                        ),
                        const SizedBox(width: 4),
                        const Icon(Icons.arrow_forward_rounded, size: 13, color: AppColors.frenchPorcelain),
                      ],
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

class SellerBulkOpportunityDetailsScreen extends StatefulWidget {
  const SellerBulkOpportunityDetailsScreen({
    super.key,
    required this.opportunity,
    required this.isAccepted,
    required this.onAccept,
  });

  final B2BRequirement opportunity;
  final bool isAccepted;
  final VoidCallback onAccept;

  @override
  State<SellerBulkOpportunityDetailsScreen> createState() =>
      _SellerBulkOpportunityDetailsScreenState();
}

class _SellerBulkOpportunityDetailsScreenState
    extends State<SellerBulkOpportunityDetailsScreen> {
  late bool _accepted;

  @override
  void initState() {
    super.initState();
    _accepted = widget.isAccepted;
  }

  void _confirmAndAcceptOrder(BuildContext context, LanguageProvider lang) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.frenchPorcelain,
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
                      color: AppColors.umbra.withValues(alpha: 0.2),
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
                        color: AppColors.umbra.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.verified_rounded, color: AppColors.umbra, size: 24),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        lang.t('acceptOrder'),
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.umbra),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.hudson,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(opp.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.umbra)),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('${lang.t('b2bQty')}: ${opp.quantity} pcs', style: const TextStyle(fontSize: 13, color: AppColors.umbra)),
                          if (budget != null)
                            Text(budget, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.umbra)),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.check_circle_outline_rounded, color: Color(0xFF2E7D32), size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'By accepting, this bulk order will be assigned to your workshop. You agree to dispatch within the promised delivery deadline.',
                        style: TextStyle(fontSize: 12, color: AppColors.umbra.withValues(alpha: 0.8), height: 1.4),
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
                      backgroundColor: AppColors.umbra,
                      foregroundColor: AppColors.frenchPorcelain,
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

    // Add to DataService as an active accepted order
    final newOrder = MarketplaceOrder(
      id: 'b2b-ord-${DateTime.now().millisecondsSinceEpoch}',
      orderNumber: 'HK-B2B-${DateTime.now().millisecondsSinceEpoch % 100000}',
      buyerId: opp.buyerId,
      storeId: 'st_1',
      artisanId: 'ap_1',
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

    DataService().createOrder(newOrder);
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
        backgroundColor: const Color(0xFF2E7D32),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lang = LanguageProvider.of(context);
    final opp = widget.opportunity;
    final budget = _formatBudget(opp);

    return Scaffold(
      backgroundColor: AppColors.frenchPorcelain,
      appBar: AppBar(
        backgroundColor: AppColors.brown,
        foregroundColor: AppColors.frenchPorcelain,
        title: Text(lang.t('bulkOrderRequest')),
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        decoration: BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.borderLight)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, -3),
            ),
          ],
        ),
        child: _accepted
            ? Container(
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(
                  color: const Color(0xFFE8F5E9),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFF2E7D32), width: 1.5),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.check_circle_rounded, color: Color(0xFF2E7D32), size: 20),
                    const SizedBox(width: 8),
                    Text(
                      lang.t('orderAccepted'),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF2E7D32),
                      ),
                    ),
                  ],
                ),
              )
            : ElevatedButton.icon(
                onPressed: () => _confirmAndAcceptOrder(context, lang),
                icon: const Icon(Icons.done_all_rounded, size: 20),
                label: Text(
                  lang.t('acceptOrder'),
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.umbra,
                  foregroundColor: AppColors.frenchPorcelain,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Order Header Card
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.hudson,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        opp.title,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: AppColors.umbra,
                          height: 1.25,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (_accepted)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE8F5E9),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFF2E7D32)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.check_circle_rounded, size: 13, color: Color(0xFF2E7D32)),
                            const SizedBox(width: 4),
                            Text(
                              lang.t('orderAccepted'),
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF2E7D32)),
                            ),
                          ],
                        ),
                      )
                    else
                      _StatusBadge(label: lang.t('b2bActive')),
                  ],
                ),
                if (budget != null) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: AppColors.umbra.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          lang.t('estimatedEarnings'),
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.umbra),
                        ),
                        Text(
                          budget,
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.umbra),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Buyer Profile Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.penna.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.umbra,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.business_rounded, color: AppColors.frenchPorcelain, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        opp.buyerId.isNotEmpty ? opp.buyerId : 'Verified Corporate Buyer',
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.umbra),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: const [
                          Icon(Icons.verified_rounded, size: 13, color: Color(0xFF1976D2)),
                          SizedBox(width: 4),
                          Text('Verified Business Partner', style: TextStyle(fontSize: 12, color: Color(0xFF1976D2), fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Order Specifications
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.borderLight),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (opp.description.isNotEmpty) ...[
                  Text(
                    lang.t('b2bDescription'),
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.umbra),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    opp.description,
                    style: TextStyle(fontSize: 14, height: 1.45, color: AppColors.umbra.withValues(alpha: 0.85)),
                  ),
                  const SizedBox(height: 16),
                  const Divider(height: 1),
                  const SizedBox(height: 16),
                ],
                if (opp.quantity > 0)
                  _DetailRow(lang.t('b2bQty').trim(), '${opp.quantity} pieces'),
                if (budget != null)
                  _DetailRow(lang.t('b2bBudget').trim(), budget),
                if (opp.category.isNotEmpty)
                  _DetailRow(lang.t('b2bCategory'), opp.category),
                if (opp.craftType?.isNotEmpty == true)
                  _DetailRow(lang.t('b2bCraftType'), opp.craftType!),
                if (opp.material?.isNotEmpty == true)
                  _DetailRow(lang.t('b2bMaterial'), opp.material!),
                if (opp.deliveryLocation?.isNotEmpty == true)
                  _DetailRow(lang.t('b2bLocation'), opp.deliveryLocation!),
                if (opp.deadline != null)
                  _DetailRow(lang.t('b2bDeadline'), _formatDate(opp.deadline!)),
                if (opp.customization?.isNotEmpty == true)
                  _DetailRow(lang.t('b2bCustomization'), opp.customization!),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.verifiedBlue.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: AppColors.verifiedBlue,
        ),
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({
    required this.icon,
    required this.label,
    this.highlight = false,
  });

  final IconData icon;
  final String label;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: highlight
            ? AppColors.umbra.withValues(alpha: 0.12)
            : AppColors.surface.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: highlight ? AppColors.umbra.withValues(alpha: 0.3) : AppColors.borderLight,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: highlight ? AppColors.umbra : AppColors.textSecondary),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: highlight ? FontWeight.bold : FontWeight.w500,
              color: highlight ? AppColors.umbra : AppColors.umbra.withValues(alpha: 0.85),
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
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
                color: AppColors.umbra,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String? _formatBudget(B2BRequirement opportunity) {
  final min = opportunity.budgetMin;
  final max = opportunity.budgetMax;
  if (min == null && max == null) return null;
  if (min != null && max != null) {
    return '₹${min.toInt()} - ₹${max.toInt()}';
  }
  if (min != null) return '₹${min.toInt()}+';
  return 'Up to ₹${max!.toInt()}';
}

String _formatDate(DateTime date) => '${date.day}/${date.month}/${date.year}';
