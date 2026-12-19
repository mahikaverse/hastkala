import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimensions.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../core/utils/app_notification.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../models/circular_material.dart';
import '../../services/circular_exchange_service.dart';
import '../widgets/material_image_gallery.dart';

class MaterialDetailScreen extends StatefulWidget {
  const MaterialDetailScreen({
    super.key,
    required this.material,
    this.service,
  });

  final CircularMaterial material;
  final CircularExchangeService? service;

  @override
  State<MaterialDetailScreen> createState() => _MaterialDetailScreenState();
}

class _MaterialDetailScreenState extends State<MaterialDetailScreen> {
  final _formKey = GlobalKey<FormState>();
  late final CircularExchangeService _service;
  late CircularMaterial _material;
  late final TextEditingController _availableQtyController;
  late final TextEditingController _descriptionController;

  bool _isSaving = false;
  bool _isDeleting = false;
  String? _editColourType;
  final List<String> _editColours = [];

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? CircularExchangeService();
    _material = widget.material;
    _availableQtyController = TextEditingController(
      text: CircularMaterial.formatNumber(_material.availableQuantity),
    );
    _descriptionController = TextEditingController(
      text: _material.description ?? '',
    );
    _editColourType = _material.colourType;
    _editColours.addAll(_material.colours);
  }

  @override
  void dispose() {
    _availableQtyController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  bool get _isBusy => _isSaving || _isDeleting;

  Future<void> _saveChanges() async {
    if (_isBusy) return;
    final form = _formKey.currentState;
    if (form == null || !form.validate()) return;

    final newAvailable = double.tryParse(_availableQtyController.text.trim());
    if (newAvailable == null ||
        newAvailable < 0 ||
        newAvailable > _material.originalQuantity) {
      AppNotification.showError(
        context,
        'Available quantity must be between 0 and ${_material.formattedOriginalQuantity}.',
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final updated = await _service.updateMaterial(
        _material.id,
        description: _descriptionController.text.trim(),
        availableQuantity: newAvailable,
        colourType: _editColourType,
        colours: _editColourType == 'Pure White'
            ? const ['Pure White']
            : List<String>.from(_editColours),
        dominantColour: _editColourType == 'Pure White'
            ? 'Pure White'
            : (_editColours.isNotEmpty ? _editColours.first : null),
      );
      if (!mounted) return;
      _applyUpdatedMaterial(updated);
      AppNotification.showSuccess(context, 'Material updated successfully.');
    } on CircularExchangeException catch (e) {
      if (mounted) AppNotification.showError(context, e.message);
    } catch (_) {
      if (mounted) {
        AppNotification.showError(context, 'Failed to update material.');
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _updateStatus(String targetStatus) async {
    if (_isBusy) return;

    if (targetStatus == 'fully_used' || targetStatus == 'unavailable') {
      final label = targetStatus == 'fully_used'
          ? 'Mark as Fully Used'
          : 'Mark as Unavailable';
      final body = targetStatus == 'fully_used'
          ? 'This will set the remaining available quantity to 0.'
          : 'This material will be hidden from active exchanges until marked available again.';

      final confirmed = await _confirmAction(
        title: label,
        message: body,
        confirmLabel: 'Confirm',
      );
      if (!confirmed || !mounted) return;
    }

    setState(() => _isSaving = true);
    try {
      final updated = await _service.updateMaterial(
        _material.id,
        status: targetStatus,
      );
      if (!mounted) return;
      _applyUpdatedMaterial(updated);
      AppNotification.showSuccess(
        context,
        'Status updated to ${updated.statusLabel}.',
      );
    } on CircularExchangeException catch (e) {
      if (mounted) AppNotification.showError(context, e.message);
    } catch (_) {
      if (mounted) {
        AppNotification.showError(context, 'Failed to update material status.');
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _deleteMaterial() async {
    if (_isBusy) return;
    if (!_material.canDelete) {
      AppNotification.showError(
        context,
        'Cannot delete a material report with an active exchange or reservation.',
      );
      return;
    }

    final confirmed = await _confirmAction(
      title: 'Delete Material Report',
      message:
          'Are you sure you want to delete this ${_material.materialCategory} report? This action cannot be undone.',
      confirmLabel: 'Delete',
      isDestructive: true,
    );
    if (!confirmed || !mounted) return;

    setState(() => _isDeleting = true);
    try {
      await _service.deleteMaterial(_material.id);
      if (!mounted) return;
      AppNotification.showSuccess(context, 'Material report deleted.');
      Navigator.pop(context, true);
    } on CircularExchangeException catch (e) {
      if (mounted) AppNotification.showError(context, e.message);
    } catch (_) {
      if (mounted) {
        AppNotification.showError(context, 'Failed to delete material report.');
      }
    } finally {
      if (mounted) setState(() => _isDeleting = false);
    }
  }

  Future<bool> _confirmAction({
    required String title,
    required String message,
    required String confirmLabel,
    bool isDestructive = false,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(
              foregroundColor:
                  isDestructive ? AppColors.error : AppColors.terracotta,
            ),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    return result == true;
  }

  void _applyUpdatedMaterial(CircularMaterial updated) {
    setState(() {
      _material = updated;
      _availableQtyController.text =
          CircularMaterial.formatNumber(updated.availableQuantity);
      _descriptionController.text = updated.description ?? '';
      _editColourType = updated.colourType;
      _editColours
        ..clear()
        ..addAll(updated.colours);
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, true);
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: const Text('Material Details'),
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
                if (_material.allImages.isNotEmpty) ...[
                  MaterialImageGallery(imageUrls: _material.allImages),
                  const SizedBox(height: AppDimensions.lg),
                ],
                _buildSummaryCard(),
                const SizedBox(height: AppDimensions.lg),
                _buildManageForm(),
                const SizedBox(height: AppDimensions.lg),
                _buildStatusActionsCard(),
                const SizedBox(height: AppDimensions.lg),
                AppButton(
                  label: 'Delete Material Report',
                  variant: AppButtonVariant.outlined,
                  foregroundColor: AppColors.error,
                  icon: Icons.delete_outline_rounded,
                  isLoading: _isDeleting,
                  isEnabled: !_isBusy && _material.canDelete,
                  onPressed: _deleteMaterial,
                ),
                if (!_material.canDelete) ...[
                  const SizedBox(height: AppDimensions.sm),
                  Text(
                    'This report has an active reservation or exchange and cannot be deleted.',
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
                const SizedBox(height: AppDimensions.xl),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryCard() {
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
          Row(
            children: [
              Expanded(
                child: Text(
                  _material.materialCategory,
                  style: AppTextStyles.headlineSmall.copyWith(
                    color: AppColors.charcoal,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              _DetailStatusBadge(status: _material.status, label: _material.statusLabel),
            ],
          ),
          const SizedBox(height: AppDimensions.md),
          _infoRow('Original Quantity', _material.formattedOriginalQuantity),
          _infoRow('Available Quantity', _material.formattedAvailableQuantity),
          _infoRow('Condition', _material.condition),
          if (_material.colourType != null && _material.colourType!.isNotEmpty)
            _infoRow('Colour Type', _material.colourType!),
          if (_material.backgroundColour != null &&
              _material.backgroundColour!.isNotEmpty)
            _infoRow('Background Colour', _material.backgroundColour!),
          if (_material.colours.isNotEmpty &&
              _material.colourType != 'Pure White')
            _infoRow('Colours', _material.colours.join(', ')),
          _infoRow('Location', _material.location),
          if (_material.createdAt != null)
            _infoRow('Reported On', _formatDate(_material.createdAt!)),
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

  Widget _buildManageForm() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppDimensions.lg),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppDimensions.radiusMD),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Update Quantity & Description',
              style: AppTextStyles.titleMedium.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColors.charcoal,
              ),
            ),
            const SizedBox(height: AppDimensions.md),
            Text(
              'Fabric Colour Type',
              style: AppTextStyles.labelLarge.copyWith(color: AppColors.charcoal),
            ),
            const SizedBox(height: AppDimensions.sm),
            DropdownButtonFormField<String?>(
              initialValue: CircularMaterial.colourTypes.contains(_editColourType)
                  ? _editColourType
                  : null,
              decoration: const InputDecoration(fillColor: AppColors.background),
              items: [
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('Not specified'),
                ),
                ...CircularMaterial.colourTypes.map(
                  (t) => DropdownMenuItem<String?>(value: t, child: Text(t)),
                ),
              ],
              onChanged: _isBusy
                  ? null
                  : (val) {
                      setState(() {
                        _editColourType = val;
                        if (val == 'Pure White') {
                          _editColours
                            ..clear()
                            ..add('Pure White');
                        } else if (val == null ||
                            val == 'Natural / Unbleached' ||
                            val == 'Not Sure') {
                          _editColours.clear();
                        }
                      });
                    },
            ),
            if (_editColourType == 'Single Colour' ||
                _editColourType == 'Multiple Colours / Mixed' ||
                _editColourType == 'Printed / Patterned') ...[
              const SizedBox(height: AppDimensions.sm),
              Wrap(
                spacing: AppDimensions.xs,
                runSpacing: AppDimensions.xs,
                children: CircularMaterial.colourOptions.map((c) {
                  final selected = _editColours.contains(c);
                  return FilterChip(
                    label: Text(c),
                    selected: selected,
                    onSelected: _isBusy
                        ? null
                        : (_) {
                            setState(() {
                              if (_editColourType == 'Single Colour') {
                                _editColours
                                  ..clear()
                                  ..add(c);
                              } else if (selected) {
                                _editColours.remove(c);
                              } else {
                                _editColours.add(c);
                              }
                            });
                          },
                  );
                }).toList(),
              ),
            ],
            const SizedBox(height: AppDimensions.md),
            Text(
              'Available Quantity (${_material.unit})',
              style: AppTextStyles.labelLarge.copyWith(color: AppColors.charcoal),
            ),
            const SizedBox(height: AppDimensions.sm),
            AppTextField(
              controller: _availableQtyController,
              hint: '0 to ${CircularMaterial.formatNumber(_material.originalQuantity)}',
              helperText:
                  'Max: ${_material.formattedOriginalQuantity} (original reported)',
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              enabled: !_isBusy,
              validator: (val) {
                final raw = val?.trim() ?? '';
                if (raw.isEmpty) return 'Enter available quantity';
                final parsed = double.tryParse(raw);
                if (parsed == null || parsed < 0) return 'Must be 0 or greater';
                if (parsed > _material.originalQuantity) {
                  return 'Cannot exceed ${_material.formattedOriginalQuantity}';
                }
                return null;
              },
            ),
            const SizedBox(height: AppDimensions.md),
            Text(
              'Fabric Colour Type',
              style: AppTextStyles.labelLarge.copyWith(color: AppColors.charcoal),
            ),
            const SizedBox(height: AppDimensions.sm),
            DropdownButtonFormField<String?>(
              initialValue: CircularMaterial.colourTypes.contains(_editColourType)
                  ? _editColourType
                  : null,
              decoration: const InputDecoration(fillColor: AppColors.background),
              items: [
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('Not specified'),
                ),
                ...CircularMaterial.colourTypes.map(
                  (t) => DropdownMenuItem<String?>(value: t, child: Text(t)),
                ),
              ],
              onChanged: _isBusy
                  ? null
                  : (val) {
                      setState(() {
                        _editColourType = val;
                        if (val == 'Pure White') {
                          _editColours
                            ..clear()
                            ..add('Pure White');
                        } else if (val == null ||
                            val == 'Natural / Unbleached' ||
                            val == 'Not Sure') {
                          _editColours.clear();
                        }
                      });
                    },
            ),
            if (_editColourType == 'Single Colour' ||
                _editColourType == 'Multiple Colours / Mixed' ||
                _editColourType == 'Printed / Patterned') ...[
              const SizedBox(height: AppDimensions.sm),
              Wrap(
                spacing: AppDimensions.xs,
                runSpacing: AppDimensions.xs,
                children: CircularMaterial.colourOptions.map((c) {
                  final selected = _editColours.contains(c);
                  return FilterChip(
                    label: Text(c),
                    selected: selected,
                    onSelected: _isBusy
                        ? null
                        : (_) {
                            setState(() {
                              if (_editColourType == 'Single Colour') {
                                _editColours
                                  ..clear()
                                  ..add(c);
                              } else if (selected) {
                                _editColours.remove(c);
                              } else {
                                _editColours.add(c);
                              }
                            });
                          },
                  );
                }).toList(),
              ),
            ],
            const SizedBox(height: AppDimensions.md),
            Text(
              'Description',
              style: AppTextStyles.labelLarge.copyWith(color: AppColors.charcoal),
            ),
            const SizedBox(height: AppDimensions.sm),
            AppTextField(
              controller: _descriptionController,
              hint: 'Add notes about colour, weave, or condition...',
              maxLines: 3,
              minLines: 2,
              maxLength: 500,
              enabled: !_isBusy,
            ),
            const SizedBox(height: AppDimensions.md),
            AppButton(
              label: 'Save Changes',
              isLoading: _isSaving,
              isEnabled: !_isBusy,
              onPressed: _saveChanges,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusActionsCard() {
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
            'Availability Actions',
            style: AppTextStyles.titleMedium.copyWith(
              fontWeight: FontWeight.w700,
              color: AppColors.charcoal,
            ),
          ),
          const SizedBox(height: AppDimensions.md),
          if (_material.status != 'unavailable' &&
              _material.status != 'fully_used')
            Padding(
              padding: const EdgeInsets.only(bottom: AppDimensions.sm),
              child: AppButton(
                label: 'Mark as Unavailable',
                variant: AppButtonVariant.outlined,
                foregroundColor: AppColors.brown,
                isEnabled: !_isBusy,
                onPressed: () => _updateStatus('unavailable'),
              ),
            ),
          if (_material.status == 'unavailable' &&
              _material.availableQuantity > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: AppDimensions.sm),
              child: AppButton(
                label: 'Mark as Available',
                variant: AppButtonVariant.outlined,
                foregroundColor: AppColors.oliveGreen,
                isEnabled: !_isBusy,
                onPressed: () => _updateStatus('available'),
              ),
            ),
          if (_material.status != 'fully_used')
            AppButton(
              label: 'Mark as Fully Used',
              variant: AppButtonVariant.outlined,
              foregroundColor: AppColors.terracotta,
              isEnabled: !_isBusy,
              onPressed: () => _updateStatus('fully_used'),
            ),
        ],
      ),
    );
  }

  String _formatDate(DateTime dt) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final local = dt.toLocal();
    return '${local.day} ${months[local.month - 1]} ${local.year}';
  }
}

class _DetailStatusBadge extends StatelessWidget {
  const _DetailStatusBadge({required this.status, required this.label});

  final String status;
  final String label;

  @override
  Widget build(BuildContext context) {
    Color bg;
    Color fg;
    switch (status.toLowerCase()) {
      case 'available':
        bg = AppColors.oliveGreen.withValues(alpha: 0.12);
        fg = AppColors.oliveGreen;
        break;
      case 'partially_available':
        bg = AppColors.mustardGold.withValues(alpha: 0.15);
        fg = AppColors.mustardGoldDark;
        break;
      case 'fully_used':
      case 'unavailable':
        bg = AppColors.warmBeige;
        fg = AppColors.textSecondary;
        break;
      default:
        bg = AppColors.warmBeige;
        fg = AppColors.brown;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppDimensions.sm, vertical: 4),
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
