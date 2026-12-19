import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/utils/app_notification.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../models/exchange_models.dart';
import '../../services/circular_exchange_service.dart';
import '../widgets/material_image_gallery.dart';

class NearbyMaterialDetailScreen extends StatefulWidget {
  const NearbyMaterialDetailScreen({
    super.key,
    required this.material,
    this.service,
  });

  final NearbyMaterial material;
  final CircularExchangeService? service;

  @override
  State<NearbyMaterialDetailScreen> createState() =>
      _NearbyMaterialDetailScreenState();
}

class _NearbyMaterialDetailScreenState
    extends State<NearbyMaterialDetailScreen> {
  late final CircularExchangeService _service;

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? CircularExchangeService();
  }

  Future<void> _openRequestSheet() async {
    final submitted = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppDimensions.radiusLG),
        ),
      ),
      builder: (_) => _RequestMaterialSheet(
        material: widget.material,
        service: _service,
      ),
    );

    if (submitted == true && mounted) {
      AppNotification.showSuccess(
        context,
        'Interest request sent! You can track it in My Requests.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.material;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Material Details'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppDimensions.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (m.imageUrls.isNotEmpty || m.imageUrl != null) ...[
                MaterialImageGallery(
                  imageUrls: m.imageUrls.isNotEmpty
                      ? m.imageUrls
                      : [m.imageUrl!],
                ),
                const SizedBox(height: AppDimensions.lg),
              ],
              Container(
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
                      m.materialCategory,
                      style: AppTextStyles.headlineSmall.copyWith(
                        color: AppColors.charcoal,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppDimensions.md),
                    _infoRow('Available Quantity', m.formattedAvailable),
                    _infoRow('Original Reported', m.formattedOriginal),
                    _infoRow('Condition', m.condition),
                    if (m.colourType != null && m.colourType!.isNotEmpty)
                      _infoRow('Colour Type', m.colourType!),
                    if (m.backgroundColour != null &&
                        m.backgroundColour!.isNotEmpty)
                      _infoRow('Background Colour', m.backgroundColour!),
                    if (m.colours.isNotEmpty && m.colourType != 'Pure White')
                      _infoRow('Colours', m.colours.join(', ')),
                    _infoRow('Locality', m.generalLocation),
                    _infoRow('Contributor', m.contributorName),
                    if (m.description != null) ...[
                      const SizedBox(height: AppDimensions.sm),
                      Text(
                        'Description',
                        style: AppTextStyles.labelLarge.copyWith(
                          color: AppColors.charcoal,
                        ),
                      ),
                      const SizedBox(height: AppDimensions.xs),
                      Text(
                        m.description!,
                        style: AppTextStyles.bodyMedium.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppDimensions.md),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppDimensions.md),
                decoration: BoxDecoration(
                  color: AppColors.warmBeige.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
                  border: Border.all(color: AppColors.borderLight),
                ),
                child: Text(
                  '${m.declarationNote} Physical handover arrangements are coordinated directly between artisans.',
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              const SizedBox(height: AppDimensions.xl),
              AppButton(
                label: 'Request Material',
                height: AppDimensions.buttonHeightLG,
                onPressed: _openRequestSheet,
              ),
            ],
          ),
        ),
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
            width: 140,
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

class _RequestMaterialSheet extends StatefulWidget {
  const _RequestMaterialSheet({
    required this.material,
    required this.service,
  });

  final NearbyMaterial material;
  final CircularExchangeService service;

  @override
  State<_RequestMaterialSheet> createState() => _RequestMaterialSheetState();
}

class _RequestMaterialSheetState extends State<_RequestMaterialSheet> {
  final _formKey = GlobalKey<FormState>();
  final _qtyCtrl = TextEditingController();
  final _msgCtrl = TextEditingController();
  bool _isSending = false;

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _msgCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppDimensions.lg,
        AppDimensions.lg,
        AppDimensions.lg,
        MediaQuery.of(context).viewInsets.bottom + AppDimensions.lg,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Request Material',
              style: AppTextStyles.headlineSmall.copyWith(
                color: AppColors.charcoal,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppDimensions.xs),
            Text(
              '${widget.material.materialCategory} • Available: ${widget.material.formattedAvailable}',
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: AppDimensions.lg),
            AppTextField(
              controller: _qtyCtrl,
              label: 'Quantity Required (${widget.material.unit})',
              hint: 'Max ${widget.material.formattedAvailable}',
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              validator: (val) {
                final raw = val?.trim() ?? '';
                if (raw.isEmpty) return 'Enter quantity required';
                final parsed = double.tryParse(raw);
                if (parsed == null || parsed <= 0) {
                  return 'Must be greater than 0';
                }
                if (parsed > widget.material.availableQuantity) {
                  return 'Cannot exceed ${widget.material.formattedAvailable}';
                }
                return null;
              },
            ),
            const SizedBox(height: AppDimensions.md),
            AppTextField(
              controller: _msgCtrl,
              label: 'Message (Optional)',
              hint: 'Share how you plan to reuse this material...',
              maxLines: 3,
              minLines: 2,
              maxLength: 300,
            ),
            const SizedBox(height: AppDimensions.md),
            AppButton(
              label: 'Send Request',
              isLoading: _isSending,
              onPressed: () async {
                if (_formKey.currentState?.validate() != true) return;
                final qty = double.parse(_qtyCtrl.text.trim());
                setState(() => _isSending = true);
                try {
                  await widget.service.sendExchangeRequest(
                    materialId: widget.material.id,
                    requestedQuantity: qty,
                    message: _msgCtrl.text.trim(),
                  );
                  if (context.mounted) Navigator.pop(context, true);
                } on CircularExchangeException catch (e) {
                  if (context.mounted) AppNotification.showError(context, e.message);
                } catch (_) {
                  if (context.mounted) {
                    AppNotification.showError(
                      context,
                      'Failed to send request.',
                    );
                  }
                } finally {
                  if (mounted) setState(() => _isSending = false);
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}
