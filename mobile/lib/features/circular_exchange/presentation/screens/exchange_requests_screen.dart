import 'package:flutter/material.dart';

import '../../../../app/router.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/utils/app_notification.dart';
import '../../../../core/widgets/app_button.dart';
import '../../models/exchange_models.dart';
import '../../services/circular_exchange_service.dart';
import '../widgets/circular_skeletons.dart';

class ExchangeRequestsScreen extends StatefulWidget {
  const ExchangeRequestsScreen({super.key, this.service});

  final CircularExchangeService? service;

  @override
  State<ExchangeRequestsScreen> createState() => _ExchangeRequestsScreenState();
}

class _ExchangeRequestsScreenState extends State<ExchangeRequestsScreen>
    with SingleTickerProviderStateMixin {
  late final CircularExchangeService _service;
  late final TabController _tabController;

  List<ExchangeRequest> _incoming = [];
  List<ExchangeRequest> _myRequests = [];
  bool _isLoading = true;
  String? _error;
  bool _isBusy = false;

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? CircularExchangeService();
    _tabController = TabController(length: 2, vsync: this);
    _loadAll();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final results = await Future.wait([
        _service.getIncomingRequests(),
        _service.getMyRequests(),
      ]);
      if (!mounted) return;
      setState(() {
        _incoming = results[0];
        _myRequests = results[1];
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
        _error = 'Could not load exchange requests.';
        _isLoading = false;
      });
    }
  }

  Future<void> _handleAction(
    Future<ExchangeRequest> Function() action,
    String successMessage,
  ) async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    try {
      await action();
      if (!mounted) return;
      AppNotification.showSuccess(context, successMessage);
      await _loadAll();
    } on CircularExchangeException catch (e) {
      if (mounted) AppNotification.showError(context, e.message);
    } catch (_) {
      if (mounted) AppNotification.showError(context, 'Action failed.');
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Exchange Requests'),
        actions: [
          IconButton(
            tooltip: 'My Exchanges',
            icon: const Icon(Icons.swap_horiz_rounded),
            onPressed: () => Navigator.pushNamed(
              context,
              AppRoutes.circularExchangeExchanges,
            ),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppColors.cream,
          unselectedLabelColor: AppColors.warmBeige,
          indicatorColor: AppColors.mustardGold,
          tabs: const [
            Tab(text: 'Incoming Requests'),
            Tab(text: 'My Requests'),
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
              AppButton(label: 'Retry', width: 140, onPressed: _loadAll),
            ],
          ),
        ),
      );
    }

    return TabBarView(
      controller: _tabController,
      children: [
        _buildRequestList(_incoming, isIncoming: true),
        _buildRequestList(_myRequests, isIncoming: false),
      ],
    );
  }

  Widget _buildRequestList(
    List<ExchangeRequest> items, {
    required bool isIncoming,
  }) {
    if (items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppDimensions.xl),
          child: Text(
            isIncoming
                ? 'No incoming requests yet.'
                : 'You have not sent any material requests yet.',
            style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return RefreshIndicator(
      color: AppColors.terracotta,
      onRefresh: _loadAll,
      child: ListView.separated(
        padding: const EdgeInsets.all(AppDimensions.lg),
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(height: AppDimensions.md),
        itemBuilder: (_, index) {
          final req = items[index];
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
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        req.materialCategory.isNotEmpty
                            ? req.materialCategory
                            : 'Material Request',
                        style: AppTextStyles.titleSmall.copyWith(
                          fontWeight: FontWeight.w700,
                          color: AppColors.charcoal,
                        ),
                      ),
                    ),
                    _RequestStatusBadge(status: req.status, label: req.statusLabel),
                  ],
                ),
                const SizedBox(height: AppDimensions.xs),
                Text(
                  'Requested: ${req.formattedQuantity}',
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: AppColors.brown,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  isIncoming
                      ? 'From: ${req.requesterName}'
                      : 'Provider: ${req.providerName}',
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                if (req.colourType != null || req.colours.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    req.colourType == 'Pure White'
                        ? 'Colour: Pure White'
                        : (req.colours.isNotEmpty
                            ? '${req.colourType ?? 'Colour'}: ${req.colours.join(', ')}'
                            : req.colourType!),
                    style: AppTextStyles.bodySmall.copyWith(
                      color: AppColors.terracotta,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                if (req.message != null) ...[
                  const SizedBox(height: AppDimensions.xs),
                  Text(
                    'Note: ${req.message!}',
                    style: AppTextStyles.bodySmall.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
                if (isIncoming && req.status == 'pending') ...[
                  const SizedBox(height: AppDimensions.md),
                  Row(
                    children: [
                      Expanded(
                        child: AppButton(
                          label: 'Accept',
                          height: AppDimensions.buttonHeightSM,
                          isEnabled: !_isBusy,
                          onPressed: () => _handleAction(
                            () => _service.acceptRequest(req.id),
                            'Request accepted and quantity reserved.',
                          ),
                        ),
                      ),
                      const SizedBox(width: AppDimensions.sm),
                      Expanded(
                        child: AppButton(
                          label: 'Reject',
                          variant: AppButtonVariant.outlined,
                          height: AppDimensions.buttonHeightSM,
                          isEnabled: !_isBusy,
                          onPressed: () => _handleAction(
                            () => _service.rejectRequest(req.id),
                            'Request rejected.',
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                if (!isIncoming && req.status == 'pending') ...[
                  const SizedBox(height: AppDimensions.md),
                  AppButton(
                    label: 'Cancel Request',
                    variant: AppButtonVariant.outlined,
                    foregroundColor: AppColors.error,
                    height: AppDimensions.buttonHeightSM,
                    isEnabled: !_isBusy,
                    onPressed: () => _handleAction(
                      () => _service.cancelRequest(req.id),
                      'Request cancelled.',
                    ),
                  ),
                ],
                if (req.status == 'accepted' && req.exchangeId != null) ...[
                  const SizedBox(height: AppDimensions.md),
                  AppButton(
                    label: 'Track Exchange',
                    variant: AppButtonVariant.outlined,
                    height: AppDimensions.buttonHeightSM,
                    onPressed: () => Navigator.pushNamed(
                      context,
                      AppRoutes.circularExchangeExchanges,
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _RequestStatusBadge extends StatelessWidget {
  const _RequestStatusBadge({required this.status, required this.label});

  final String status;
  final String label;

  @override
  Widget build(BuildContext context) {
    Color bg;
    Color fg;
    switch (status.toLowerCase()) {
      case 'accepted':
      case 'completed':
        bg = AppColors.oliveGreen.withValues(alpha: 0.12);
        fg = AppColors.oliveGreen;
        break;
      case 'pending':
        bg = AppColors.mustardGold.withValues(alpha: 0.15);
        fg = AppColors.mustardGoldDark;
        break;
      case 'rejected':
      case 'cancelled':
        bg = AppColors.warmBeige;
        fg = AppColors.textSecondary;
        break;
      default:
        bg = AppColors.warmBeige;
        fg = AppColors.brown;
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
