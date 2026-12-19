import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/utils/app_notification.dart';
import '../../../../core/widgets/app_button.dart';
import '../../models/exchange_models.dart';
import '../../services/circular_exchange_service.dart';

class ExchangeDetailScreen extends StatefulWidget {
  const ExchangeDetailScreen({
    super.key,
    required this.exchange,
    this.service,
  });

  final MaterialExchange exchange;
  final CircularExchangeService? service;

  @override
  State<ExchangeDetailScreen> createState() => _ExchangeDetailScreenState();
}

class _ExchangeDetailScreenState extends State<ExchangeDetailScreen> {
  late final CircularExchangeService _service;
  late MaterialExchange _exchange;
  bool _isBusy = false;

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? CircularExchangeService();
    _exchange = widget.exchange;
  }

  Future<void> _runAction(
    Future<MaterialExchange> Function() action,
    String successMessage,
  ) async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    try {
      final updated = await action();
      if (!mounted) return;
      setState(() => _exchange = updated);
      AppNotification.showSuccess(context, successMessage);
    } on CircularExchangeException catch (e) {
      if (mounted) AppNotification.showError(context, e.message);
    } catch (_) {
      if (mounted) AppNotification.showError(context, 'Action failed.');
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _promptAndReportIssue() async {
    final ctrl = TextEditingController();
    final desc = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Report an Issue'),
        content: TextField(
          controller: ctrl,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText: 'Describe the issue with handover or material...',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Submit'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (desc == null || desc.isEmpty || !mounted) return;
    await _runAction(
      () => _service.reportExchangeIssue(_exchange.id, description: desc),
      'Issue reported. Automatic completion is paused.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final ex = _exchange;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, true);
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: const Text('Exchange Details'),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.pop(context, true),
          ),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppDimensions.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildSummaryCard(ex),
                const SizedBox(height: AppDimensions.lg),
                _buildTimelineCard(ex),
                const SizedBox(height: AppDimensions.lg),
                _buildActionsCard(ex),
                const SizedBox(height: AppDimensions.xl),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryCard(MaterialExchange ex) {
    return Container(
      width: double.infinity,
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
            ex.materialCategory,
            style: AppTextStyles.headlineSmall.copyWith(
              color: AppColors.charcoal,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppDimensions.sm),
          _infoRow('Reference ID', ex.id.length > 8 ? ex.id.substring(0, 8) : ex.id),
          _infoRow('Agreed Quantity', ex.formattedQuantity),
          _infoRow('Status', ex.statusLabel),
          _infoRow('Provider', ex.providerName),
          _infoRow('Requester', ex.requesterName),
          _infoRow('Locality', ex.generalLocation),
          if (ex.issueDescription != null && ex.issueDescription!.isNotEmpty)
            _infoRow('Reported Issue', ex.issueDescription!),
        ],
      ),
    );
  }

  Widget _buildTimelineCard(MaterialExchange ex) {
    return Container(
      width: double.infinity,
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
            'Exchange Timeline',
            style: AppTextStyles.titleMedium.copyWith(
              fontWeight: FontWeight.w700,
              color: AppColors.charcoal,
            ),
          ),
          const SizedBox(height: AppDimensions.md),
          if (ex.timeline.isEmpty)
            Text(
              'Request Accepted',
              style: AppTextStyles.bodyMedium.copyWith(color: AppColors.charcoal),
            )
          else
            ...ex.timeline.map(
              (ev) => Padding(
                padding: const EdgeInsets.only(bottom: AppDimensions.md),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      margin: const EdgeInsets.only(top: 4),
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: ev.status == 'disputed'
                            ? AppColors.error
                            : ev.status == 'cancelled'
                                ? AppColors.textSecondary
                                : AppColors.oliveGreen,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: AppDimensions.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            ev.label,
                            style: AppTextStyles.titleSmall.copyWith(
                              fontWeight: FontWeight.w700,
                              color: AppColors.charcoal,
                            ),
                          ),
                          if (ev.note != null && ev.note!.isNotEmpty)
                            Text(
                              ev.note!,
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
            ),
        ],
      ),
    );
  }

  Widget _buildActionsCard(MaterialExchange ex) {
    if (ex.isCompleted || ex.isCancelled) {
      return const SizedBox.shrink();
    }

    return Container(
      width: double.infinity,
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
            ex.isProvider ? 'Provider Actions' : 'Requester Actions',
            style: AppTextStyles.titleMedium.copyWith(
              fontWeight: FontWeight.w700,
              color: AppColors.charcoal,
            ),
          ),
          const SizedBox(height: AppDimensions.md),
          if (ex.status == 'request_accepted')
            Padding(
              padding: const EdgeInsets.only(bottom: AppDimensions.sm),
              child: AppButton(
                label: 'Confirm Handover Plan',
                variant: AppButtonVariant.outlined,
                isEnabled: !_isBusy,
                onPressed: () => _runAction(
                  () => _service.updateExchangeHandover(
                    ex.id,
                    action: 'plan_handover',
                  ),
                  'Handover plan confirmed.',
                ),
              ),
            ),
          if (ex.isProvider &&
              (ex.status == 'request_accepted' ||
                  ex.status == 'handover_planned'))
            Padding(
              padding: const EdgeInsets.only(bottom: AppDimensions.sm),
              child: AppButton(
                label: 'Mark Material Handed Over',
                isEnabled: !_isBusy,
                onPressed: () => _runAction(
                  () => _service.updateExchangeHandover(
                    ex.id,
                    action: 'mark_handed_over',
                  ),
                  'Marked as handed over. Waiting for requester confirmation.',
                ),
              ),
            ),
          if (!ex.isProvider &&
              ex.providerConfirmedHandover &&
              (ex.status == 'material_handed_over' ||
                  ex.status == 'awaiting_confirmation'))
            Padding(
              padding: const EdgeInsets.only(bottom: AppDimensions.sm),
              child: AppButton(
                label: 'Confirm Receipt',
                isEnabled: !_isBusy,
                onPressed: () => _runAction(
                  () => _service.confirmExchangeReceipt(ex.id),
                  'Receipt confirmed. Exchange completed!',
                ),
              ),
            ),
          if (!ex.providerConfirmedHandover && ex.status != 'disputed')
            Padding(
              padding: const EdgeInsets.only(bottom: AppDimensions.sm),
              child: AppButton(
                label: 'Cancel Exchange',
                variant: AppButtonVariant.outlined,
                foregroundColor: AppColors.error,
                isEnabled: !_isBusy,
                onPressed: () => _runAction(
                  () => _service.cancelExchange(ex.id),
                  'Exchange cancelled and reserved quantity released.',
                ),
              ),
            ),
          if (ex.status != 'disputed')
            AppButton(
              label: 'Report an Issue',
              variant: AppButtonVariant.text,
              foregroundColor: AppColors.error,
              isEnabled: !_isBusy,
              onPressed: _promptAndReportIssue,
            ),
        ],
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.charcoal,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
