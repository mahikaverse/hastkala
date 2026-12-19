import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/widgets/app_button.dart';
import '../../models/exchange_models.dart';
import '../../services/circular_exchange_service.dart';
import '../widgets/circular_skeletons.dart';
import 'exchange_detail_screen.dart';

class MyExchangesScreen extends StatefulWidget {
  const MyExchangesScreen({super.key, this.service});

  final CircularExchangeService? service;

  @override
  State<MyExchangesScreen> createState() => _MyExchangesScreenState();
}

class _MyExchangesScreenState extends State<MyExchangesScreen>
    with SingleTickerProviderStateMixin {
  late final CircularExchangeService _service;
  late final TabController _tabController;

  List<MaterialExchange> _exchanges = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? CircularExchangeService();
    _tabController = TabController(length: 3, vsync: this);
    _loadExchanges();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadExchanges() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final list = await _service.getMyExchanges();
      if (!mounted) return;
      setState(() {
        _exchanges = list;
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
        _error = 'Could not load your exchanges.';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('My Exchanges'),
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppColors.cream,
          unselectedLabelColor: AppColors.warmBeige,
          indicatorColor: AppColors.mustardGold,
          tabs: const [
            Tab(text: 'Active'),
            Tab(text: 'Completed'),
            Tab(text: 'Cancelled'),
          ],
        ),
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const ListSkeletonView(itemCount: 4);
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppDimensions.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _error!,
                style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppDimensions.lg),
              AppButton(label: 'Retry', width: 140, onPressed: _loadExchanges),
            ],
          ),
        ),
      );
    }

    final active = _exchanges.where((e) => e.isActive).toList();
    final completed = _exchanges.where((e) => e.isCompleted).toList();
    final cancelled = _exchanges.where((e) => e.isCancelled).toList();

    return TabBarView(
      controller: _tabController,
      children: [
        _buildExchangeList(active, 'No active exchanges right now.'),
        _buildExchangeList(completed, 'No completed exchanges yet.'),
        _buildExchangeList(cancelled, 'No cancelled exchanges.'),
      ],
    );
  }

  Widget _buildExchangeList(List<MaterialExchange> items, String emptyText) {
    if (items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppDimensions.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(AppDimensions.lg),
                decoration: BoxDecoration(
                  color: AppColors.warmBeige.withValues(alpha: 0.6),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.swap_horiz_rounded,
                  size: 40,
                  color: AppColors.brown,
                ),
              ),
              const SizedBox(height: AppDimensions.md),
              Text(
                emptyText,
                style: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.textSecondary,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      color: AppColors.terracotta,
      onRefresh: _loadExchanges,
      child: ListView.separated(
        padding: const EdgeInsets.all(AppDimensions.lg),
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(height: AppDimensions.md),
        itemBuilder: (_, index) {
          final ex = items[index];
          return Material(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
            child: InkWell(
              onTap: () async {
                final changed = await Navigator.push<bool>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ExchangeDetailScreen(
                      exchange: ex,
                      service: _service,
                    ),
                  ),
                );
                if (changed == true && mounted) _loadExchanges();
              },
              borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
              child: Container(
                padding: const EdgeInsets.all(AppDimensions.md),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
                  border: Border.all(color: AppColors.borderLight),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: (ex.isProvider
                                ? AppColors.oliveGreen
                                : AppColors.terracotta)
                            .withValues(alpha: 0.12),
                        borderRadius:
                            BorderRadius.circular(AppDimensions.radiusSM),
                      ),
                      child: Icon(
                        ex.isProvider
                            ? Icons.upload_rounded
                            : Icons.download_rounded,
                        size: 20,
                        color: ex.isProvider
                            ? AppColors.oliveGreen
                            : AppColors.terracotta,
                      ),
                    ),
                    const SizedBox(width: AppDimensions.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  ex.materialCategory,
                                  style: AppTextStyles.titleSmall.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.charcoal,
                                  ),
                                ),
                              ),
                              _ExchangeStatusBadge(
                                status: ex.status,
                                label: ex.statusLabel,
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${ex.formattedQuantity} • ${ex.isProvider ? 'You are sharing' : 'You are receiving'}',
                            style: AppTextStyles.bodyMedium.copyWith(
                              color: AppColors.brown,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${ex.otherArtisanName} • ${ex.generalLocation}',
                            style: AppTextStyles.bodySmall.copyWith(
                              color: AppColors.textSecondary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppDimensions.xs),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: AppColors.textSecondary,
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ExchangeStatusBadge extends StatelessWidget {
  const _ExchangeStatusBadge({required this.status, required this.label});

  final String status;
  final String label;

  @override
  Widget build(BuildContext context) {
    Color bg;
    Color fg;
    switch (status) {
      case 'completed':
        bg = AppColors.oliveGreen.withValues(alpha: 0.12);
        fg = AppColors.oliveGreen;
        break;
      case 'cancelled':
        bg = AppColors.warmBeige;
        fg = AppColors.textSecondary;
        break;
      case 'disputed':
        bg = AppColors.error.withValues(alpha: 0.12);
        fg = AppColors.error;
        break;
      default:
        bg = AppColors.mustardGold.withValues(alpha: 0.15);
        fg = AppColors.mustardGoldDark;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppDimensions.sm, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppDimensions.radiusXS),
      ),
      child: Text(
        label,
        style: AppTextStyles.labelSmall.copyWith(
          color: fg,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
