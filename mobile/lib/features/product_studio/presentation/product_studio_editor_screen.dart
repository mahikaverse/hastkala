import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/widgets/adaptive_product_image.dart';
import '../models/product_studio_models.dart';
import '../services/product_studio_service.dart';

class ProductStudioEditorScreen extends StatefulWidget {
  final String projectId;
  final StudioImageCard initialCard;
  final String marketplace;
  final VerifiedProductFacts verifiedFacts;

  const ProductStudioEditorScreen({
    super.key,
    required this.projectId,
    required this.initialCard,
    required this.marketplace,
    required this.verifiedFacts,
  });

  @override
  State<ProductStudioEditorScreen> createState() => _ProductStudioEditorScreenState();
}

class _ProductStudioEditorScreenState extends State<ProductStudioEditorScreen> {
  final _service = ProductStudioService();
  late StudioImageCard _card;
  List<String> _guidelines = [];
  bool _showOriginal = false;
  bool _busy = false;
  String? _statusMsg;

  late final TextEditingController _instructionsCtrl;
  String _backgroundMode = 'pure_white';
  double _brightness = 1.04;
  double _sharpness = 1.15;
  double _coverage = 0.85;
  Map<String, double>? _cropBox;

  @override
  void initState() {
    super.initState();
    _card = widget.initialCard;
    _instructionsCtrl = TextEditingController(text: _card.customInstructions);
    _backgroundMode = _card.editParams['background_mode']?.toString() ??
        (_card.role == 'main_image' || _card.role == 'dimensions'
            ? 'pure_white'
            : (_card.role == 'lifestyle' ? 'lifestyle_ai' : 'original'));
    _brightness = (_card.editParams['brightness'] as num?)?.toDouble() ?? 1.04;
    _sharpness = (_card.editParams['sharpness'] as num?)?.toDouble() ?? 1.15;
    _coverage = (_card.editParams['coverage'] as num?)?.toDouble() ?? 0.85;
    _loadDetails();
  }

  @override
  void dispose() {
    _instructionsCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadDetails() async {
    try {
      final res = await _service.getImageDetails(_card.id, projectId: widget.projectId);
      if (!mounted) return;
      setState(() {
        _card = StudioImageCard.fromJson(Map<String, dynamic>.from(res['image'] as Map));
        _guidelines = (res['guidelines'] as List? ?? []).map((e) => e.toString()).toList();
      });
    } catch (_) {}
  }

  Future<void> _applyEdit({String action = 'update'}) async {
    setState(() {
      _busy = true;
      _statusMsg = action == 'undo'
          ? 'Reverting...'
          : (action == 'redo' ? 'Restoring...' : 'Applying changes & validating...');
    });
    try {
      final payload = action == 'undo' || action == 'redo'
          ? {'action': action}
          : {
              'action': action,
              'custom_instructions': _instructionsCtrl.text.trim(),
              'background_mode': _backgroundMode,
              'brightness': _brightness,
              'sharpness': _sharpness,
              'coverage': _coverage,
              if (_cropBox != null) 'crop_box': _cropBox,
              'verified_facts': widget.verifiedFacts.toJson(),
            };
      final updated = await _service.editImage(
        imageId: _card.id,
        projectId: widget.projectId,
        payload: payload,
      );
      if (!mounted) return;
      setState(() {
        _card = updated;
        _showOriginal = false;
        _busy = false;
        _statusMsg = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _statusMsg = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Edit failed: $e')),
      );
    }
  }

  Future<void> _regenerate() async {
    setState(() {
      _busy = true;
      _statusMsg = 'Regenerating this image...';
    });
    try {
      final jobId = await _service.regenerateImage(
        imageId: _card.id,
        projectId: widget.projectId,
        customInstructions: _instructionsCtrl.text.trim(),
        verifiedFacts: widget.verifiedFacts,
      );
      for (int i = 0; i < 45; i++) {
        await Future.delayed(const Duration(seconds: 2));
        final job = await _service.getJobStatus(jobId);
        if (job['status'] == 'completed' || job['status'] == 'failed') break;
      }
      await _loadDetails();
      if (!mounted) return;
      setState(() {
        _busy = false;
        _statusMsg = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _statusMsg = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Regenerate failed: $e')));
    }
  }

  Future<void> _replaceImage() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 95);
    if (picked == null) return;
    setState(() {
      _busy = true;
      _statusMsg = 'Uploading replacement image...';
    });
    try {
      final proj = await _service.uploadImages(
        filePaths: [picked.path],
        projectId: widget.projectId,
        marketplace: widget.marketplace,
      );
      if (proj.images.isNotEmpty) {
        setState(() => _card = proj.images.last);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Replace failed: $e')));
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _statusMsg = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= 840;
    final previewUrl = _service.resolveUrl(
      _showOriginal ? _card.originalUrl : (_card.generatedUrl ?? _card.originalUrl),
    );

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF111111),
        elevation: 0,
        surfaceTintColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${(_card.position + 1).toString().padLeft(2, '0')} · ${_card.roleDisplayName}',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            Text(
              widget.marketplace.replaceAll('_', ' ').toUpperCase(),
              style: const TextStyle(fontSize: 11, color: Color(0xFF6B6B6B), fontWeight: FontWeight.w500),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Undo',
            onPressed: _busy || _card.historyIndex <= 0 ? null : () => _applyEdit(action: 'undo'),
            icon: const Icon(Icons.undo_rounded),
          ),
          IconButton(
            tooltip: 'Redo',
            onPressed: _busy || _card.historyIndex >= _card.history.length - 1
                ? null
                : () => _applyEdit(action: 'redo'),
            icon: const Icon(Icons.redo_rounded),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF111111),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              onPressed: _busy ? null : () => Navigator.pop(context, _card),
              child: const Text('Done'),
            ),
          ),
        ],
      ),
      body: isWide
          ? Row(
              children: [
                Expanded(flex: 3, child: _buildPreviewPane(previewUrl)),
                Container(width: 1, color: const Color(0xFFE5E5E5)),
                Expanded(flex: 2, child: _buildControlsPane()),
              ],
            )
          : Column(
              children: [
                Expanded(flex: 5, child: _buildPreviewPane(previewUrl)),
                Container(height: 1, color: const Color(0xFFE5E5E5)),
                Expanded(flex: 6, child: _buildControlsPane()),
              ],
            ),
    );
  }

  Widget _buildPreviewPane(String previewUrl) {
    return Container(
      color: const Color(0xFFF6F6F6),
      child: Stack(
        children: [
          Center(
            child: InteractiveViewer(
              minScale: 0.8,
              maxScale: 4.0,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: previewUrl.isEmpty
                    ? const Icon(Icons.image_outlined, size: 64, color: Colors.grey)
                    : AdaptiveProductImage(
                        productId: _card.id,
                        imageUrl: previewUrl.startsWith('http')
                            ? '$previewUrl?v=${_card.historyIndex}_${_card.history.length}'
                            : previewUrl,
                        fit: BoxFit.contain,
                      ),
              ),
            ),
          ),
          Positioned(
            top: 12,
            left: 12,
            child: SegmentedButton<bool>(
              style: SegmentedButton.styleFrom(
                backgroundColor: Colors.white,
                selectedBackgroundColor: const Color(0xFF111111),
                selectedForegroundColor: Colors.white,
              ),
              segments: const [
                ButtonSegment(value: false, label: Text('Edited')),
                ButtonSegment(value: true, label: Text('Original')),
              ],
              selected: {_showOriginal},
              onSelectionChanged: (v) => setState(() => _showOriginal = v.first),
            ),
          ),
          if (_busy)
            Container(
              color: Colors.white.withValues(alpha: 0.78),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CircularProgressIndicator(color: Color(0xFF111111), strokeWidth: 2.5),
                    const SizedBox(height: 12),
                    Text(_statusMsg ?? 'Processing...', style: const TextStyle(fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildControlsPane() {
    final checks = _card.validationResult?.checks ?? [];
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('Background & Framing', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _choiceChip('Pure White', 'pure_white'),
            _choiceChip('Warm Studio', 'studio_warm'),
            _choiceChip('AI Lifestyle', 'lifestyle_ai'),
            _choiceChip('Original', 'original'),
          ],
        ),
        const SizedBox(height: 16),
        const Text('Crop Preset', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            ActionChip(label: const Text('Full'), onPressed: () => setState(() => _cropBox = null)),
            ActionChip(
              label: const Text('Center 80%'),
              onPressed: () => setState(() => _cropBox = {'x': 0.1, 'y': 0.1, 'w': 0.8, 'h': 0.8}),
            ),
            ActionChip(
              label: const Text('Detail 60%'),
              onPressed: () => setState(() => _cropBox = {'x': 0.2, 'y': 0.2, 'w': 0.6, 'h': 0.6}),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _sliderRow('Coverage (${(_coverage * 100).round()}%)', _coverage, 0.65, 0.92,
            (v) => setState(() => _coverage = v)),
        _sliderRow('Brightness', _brightness, 0.8, 1.3, (v) => setState(() => _brightness = v)),
        _sliderRow('Sharpness', _sharpness, 0.8, 1.6, (v) => setState(() => _sharpness = v)),
        const SizedBox(height: 12),
        TextField(
          controller: _instructionsCtrl,
          maxLines: 2,
          decoration: InputDecoration(
            labelText: 'Custom Editing Instructions',
            hintText: 'e.g. Soft warm marble table, subtle natural daylight',
            filled: true,
            fillColor: const Color(0xFFF6F6F6),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Color(0xFFE2E2E2)),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF111111),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                onPressed: _busy ? null : () => _applyEdit(action: 'update'),
                child: const Text('Save & Apply'),
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF111111),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              onPressed: _busy ? null : _regenerate,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Regenerate'),
            ),
            const SizedBox(width: 8),
            IconButton(
              tooltip: 'Replace Source Image',
              onPressed: _busy ? null : _replaceImage,
              icon: const Icon(Icons.photo_library_outlined),
            ),
          ],
        ),
        const Divider(height: 28),
        const Text('Role & Marketplace Guidelines', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
        const SizedBox(height: 8),
        ..._guidelines.map(
          (g) => Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('• ', style: TextStyle(fontWeight: FontWeight.w700)),
                Expanded(child: Text(g, style: const TextStyle(fontSize: 12.5, color: Color(0xFF444444)))),
              ],
            ),
          ),
        ),
        if (checks.isNotEmpty) ...[
          const SizedBox(height: 14),
          const Text('Compliance Checks', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
          const SizedBox(height: 6),
          ...checks.map((c) {
            final color = c.outcome == 'passed'
                ? const Color(0xFF2E6F40)
                : (c.isHardFailure ? const Color(0xFFB3261E) : const Color(0xFF8A5A00));
            return Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF6F6F6),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFE4E4E4)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    c.outcome == 'passed'
                        ? Icons.check_circle_outline
                        : (c.isHardFailure ? Icons.error_outline : Icons.info_outline),
                    size: 17,
                    color: color,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(c.name, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5, color: color)),
                        Text(c.message, style: const TextStyle(fontSize: 12, color: Color(0xFF444444))),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ],
    );
  }

  Widget _choiceChip(String label, String value) {
    final selected = _backgroundMode == value;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      selectedColor: const Color(0xFF111111),
      labelStyle: TextStyle(color: selected ? Colors.white : const Color(0xFF111111), fontSize: 12.5),
      backgroundColor: const Color(0xFFF4F4F4),
      onSelected: (_) => setState(() => _backgroundMode = value),
    );
  }

  Widget _sliderRow(String label, double val, double min, double max, ValueChanged<double> onChanged) {
    return Row(
      children: [
        SizedBox(width: 120, child: Text(label, style: const TextStyle(fontSize: 12.5))),
        Expanded(
          child: Slider(
            value: val.clamp(min, max),
            min: min,
            max: max,
            activeColor: const Color(0xFF111111),
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }
}
