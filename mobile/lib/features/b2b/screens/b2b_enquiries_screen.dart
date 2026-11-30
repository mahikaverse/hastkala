import 'package:flutter/material.dart';
import '../../../core/services/auth_service.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/helpers/responsive.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/localization/language_provider.dart';
import '../models/b2b_models.dart';
import '../services/b2b_service.dart';

class B2BEnquiriesScreen extends StatefulWidget {
  const B2BEnquiriesScreen({super.key});

  @override
  State<B2BEnquiriesScreen> createState() => _B2BEnquiriesScreenState();
}

class _B2BEnquiriesScreenState extends State<B2BEnquiriesScreen> {
  final B2BService _service = B2BService();
  List<B2BEnquiry> _enquiries = [];
  bool _isLoading = true;
  String _filter = 'all';

  @override
  void initState() {
    super.initState();
    _loadEnquiries();
  }

  Future<void> _loadEnquiries() async {
    setState(() => _isLoading = true);
    final userId = AuthService().currentUser?.id ?? '';
    final enquiries = await _service.getEnquiries(buyerId: userId);
    setState(() {
      _enquiries = enquiries;
      _isLoading = false;
    });
  }

  List<B2BEnquiry> get _filteredEnquiries {
    if (_filter == 'all') return _enquiries;
    return _enquiries.where((e) => e.status.name == _filter).toList();
  }

  @override
  Widget build(BuildContext context) {
    final lang = LanguageProvider.of(context);
    return Scaffold(
      backgroundColor: AppColors.frenchPorcelain,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(context.hPadding, 16, context.hPadding, 0),
              child: Text(
                lang.t('b2bMyEnquiries'),
                style: TextStyle(
                  fontSize: context.fs(22),
                  fontWeight: FontWeight.bold,
                  color: AppColors.brown,
                ),
              ),
            ),

            // Filter chips
            Padding(
              padding: EdgeInsets.fromLTRB(context.hPadding, 12, context.hPadding, 0),
              child: SizedBox(
                height: 36,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    _buildFilter('all', lang.t('b2bAll')),
                    _buildFilter('pending', lang.t('b2bPending')),
                    _buildFilter('replied', lang.t('b2bReplied')),
                    _buildFilter('accepted', lang.t('b2bAccepted')),
                    _buildFilter('rejected', lang.t('b2bRejected')),
                  ],
                ),
              ),
            ),

            Expanded(
              child: _isLoading
                  ? _buildSkeletonList()
                  : _filteredEnquiries.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.forum_outlined, size: 64, color: AppColors.brown.withValues(alpha: 0.2)),
                              const SizedBox(height: 16),
                              Text(
                                lang.t('b2bNoEnquiries'),
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.brown.withValues(alpha: 0.5),
                                ),
                              ),
                            ],
                          ),
                        )
                      : RefreshIndicator(
                          onRefresh: _loadEnquiries,
                          color: AppColors.terracotta,
                          child: ListView.builder(
                            padding: EdgeInsets.all(context.hPadding),
                            itemCount: _filteredEnquiries.length,
                            itemBuilder: (context, index) {
                              return _buildEnquiryCard(_filteredEnquiries[index], index: index);
                            },
                          ),
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSkeletonList() {
    return SkeletonListView(
      count: 4,
      padding: EdgeInsets.all(context.hPadding),
      item: (_) => const Padding(
        padding: EdgeInsets.only(bottom: 12),
        child: SkeletonCard(
          child: SkeletonListTile(),
        ),
      ),
    );
  }

  Widget _buildFilter(String value, String label) {
    final selected = _filter == value;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: () => setState(() => _filter = value),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? AppColors.umbra : AppColors.hudson,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected ? AppColors.umbra : Colors.transparent,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: selected ? AppColors.frenchPorcelain : AppColors.umbra,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEnquiryCard(B2BEnquiry enquiry, {int index = 0}) {
    final lang = LanguageProvider.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardColors[index % AppColors.cardColors.length],
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.brown.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: AppColors.terracotta.withValues(alpha: 0.1),
                child: Text(
                  enquiry.buyerName.isNotEmpty ? enquiry.buyerName[0].toUpperCase() : '?',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: AppColors.terracotta,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      enquiry.buyerName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.brown,
                      ),
                    ),
                    Text(
                      _timeAgo(enquiry.createdAt),
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.brown.withValues(alpha: 0.4),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: enquiry.statusColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  enquiry.statusLabel,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: enquiry.statusColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            enquiry.message,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              color: AppColors.brown.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              if (enquiry.quantity > 0)
                Text(
                  '${lang.t('b2bQty')}${enquiry.quantity}',
                  style: TextStyle(fontSize: 11, color: AppColors.brown.withValues(alpha: 0.5)),
                ),
              if (enquiry.budget != null)
                Text(
                  '${lang.t('b2bBudget')}${enquiry.budget!.toInt()}${lang.t('b2bPerPiece')}',
                  style: TextStyle(fontSize: 11, color: AppColors.terracotta.withValues(alpha: 0.7)),
                ),
              if (enquiry.deliveryLocation != null)
                Text(
                  '📍 ${enquiry.deliveryLocation}',
                  style: TextStyle(fontSize: 11, color: AppColors.brown.withValues(alpha: 0.5)),
                ),
            ],
          ),
        ],
      ),
    );
  }

  String _timeAgo(DateTime date) {
    final diff = DateTime.now().difference(date);
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${(diff.inDays / 7).floor()}w ago';
  }
}
