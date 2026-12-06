import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/localization/language_provider.dart';
import '../../../core/widgets/dual_language_selector_sheet.dart';
import '../../../core/widgets/voice_mute_button.dart';
import '../models/image_workflow_models.dart';
import '../services/image_workflow_service.dart';
import '../services/workflow_voice_service.dart';

class WorkflowSlotEditorScreen extends StatefulWidget {
  final WorkflowProject project;
  final WorkflowSlot slot;
  final Map<String, dynamic> verifiedFacts;

  const WorkflowSlotEditorScreen({
    super.key,
    required this.project,
    required this.slot,
    required this.verifiedFacts,
  });

  @override
  State<WorkflowSlotEditorScreen> createState() => _WorkflowSlotEditorScreenState();
}

class _WorkflowSlotEditorScreenState extends State<WorkflowSlotEditorScreen> {
  final _service = ImageWorkflowService();
  final _voice = WorkflowVoiceService();
  late WorkflowSlot _slot;
  late Map<String, dynamic> _facts;

  bool _showBefore = false;
  bool _busy = false;
  String? _bgMode;
  Map<String, double>? _cropBox;
  int _rotation = 0;
  double _brightness = 1.04;
  double _contrast = 1.06;
  double _sharpness = 1.15;
  final _instrCtrl = TextEditingController();

  late final TextEditingController _lenCtrl;
  late final TextEditingController _widCtrl;
  late final TextEditingController _heiCtrl;
  late final TextEditingController _wtCtrl;
  String _unit = 'cm';

  @override
  void initState() {
    super.initState();
    _slot = widget.slot;
    _facts = Map<String, dynamic>.from(widget.verifiedFacts);
    _lenCtrl = TextEditingController(text: _facts['length_cm']?.toString() ?? '');
    _widCtrl = TextEditingController(text: _facts['width_cm']?.toString() ?? '');
    _heiCtrl = TextEditingController(text: _facts['height_cm']?.toString() ?? '');
    _wtCtrl = TextEditingController(text: _facts['weight_grams']?.toString() ?? '');
    _unit = _facts['dimension_unit']?.toString() ?? 'cm';

    _voice.speak(
      'यहाँ आप जो भी बदलाव करेंगे वह ऊपर तुरंत दिखेगा। सब ठीक लगे तो नीचे हरे बटन से कन्फर्म करें।',
      'Any change you make updates the preview live. Tap Confirm & Approve when ready.',
    );
  }

  @override
  void dispose() {
    _instrCtrl.dispose();
    _lenCtrl.dispose();
    _widCtrl.dispose();
    _heiCtrl.dispose();
    _wtCtrl.dispose();
    super.dispose();
  }

  void _syncFactsFromControllers() {
    final l = double.tryParse(_lenCtrl.text.trim());
    final w = double.tryParse(_widCtrl.text.trim());
    final h = double.tryParse(_heiCtrl.text.trim());
    final wt = double.tryParse(_wtCtrl.text.trim());
    if (l != null) _facts['length_cm'] = l; else _facts.remove('length_cm');
    if (w != null) _facts['width_cm'] = w; else _facts.remove('width_cm');
    if (h != null) _facts['height_cm'] = h; else _facts.remove('height_cm');
    if (wt != null) _facts['weight_grams'] = wt; else _facts.remove('weight_grams');
    _facts['dimension_unit'] = _unit;
  }

  Future<void> _applyEdits({String action = 'process'}) async {
    _syncFactsFromControllers();
    setState(() => _busy = true);
    try {
      final proj = await _service.processSlot(
        projectId: widget.project.id,
        slotId: _slot.id,
        action: action,
        backgroundMode: action == 'process' ? _bgMode : null,
        customInstructions: action == 'process' ? _instrCtrl.text.trim() : null,
        cropBox: action == 'process' ? _cropBox : null,
        rotationDeg: action == 'process' ? _rotation : null,
        brightness: action == 'process' ? _brightness : null,
        contrast: action == 'process' ? _contrast : null,
        sharpness: action == 'process' ? _sharpness : null,
        verifiedFacts: _facts.isNotEmpty ? _facts : null,
      );
      final updated = proj.slots.firstWhere((s) => s.id == _slot.id, orElse: () => _slot);
      if (!mounted) return;
      setState(() {
        _slot = updated;
        _showBefore = false;
        _busy = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Edit failed: $e')));
    }
  }

  Future<void> _confirmAndApprove() async {
    setState(() => _busy = true);
    try {
      await _service.approveSlot(widget.project.id, _slot.id);
      await _voice.speakApproved();
      if (!mounted) return;
      Navigator.pop(context, {'status': 'approved', 'facts': _facts});
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final imgUrl = _service.resolveUrl(
      _showBefore ? _slot.originalUrl : (_slot.processedUrl ?? _slot.originalUrl),
    );
    final isHi = _voice.isHindi;
    final showMeasurements = _slot.role == 'dimensions' || _facts.isNotEmpty;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.brown,
        foregroundColor: AppColors.cream,
        title: Text(
          '${_slot.sequence + 1}. ${_slot.title}',
          style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: AppColors.cream),
        ),
        actions: [
          InkWell(
            onTap: () async {
              await DualLanguageSelectorSheet.show(context);
              if (mounted) {
                setState(() {});
                await _voice.replay();
              }
            },
            borderRadius: BorderRadius.circular(20),
            child: Container(
              margin: const EdgeInsets.symmetric(vertical: 10),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.cream.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.cream.withValues(alpha: 0.35)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.record_voice_over_rounded, color: AppColors.cream, size: 15),
                  const SizedBox(width: 5),
                  Text(
                    LanguageProvider.maybeOf(context)?.currentAiVoiceLanguage.nativeName ??
                        (isHi ? 'हिंदी' : 'English'),
                    style: const TextStyle(color: AppColors.cream, fontWeight: FontWeight.w700, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
          const VoiceMuteButton(color: AppColors.cream),
          IconButton(
            tooltip: 'Undo',
            onPressed: _busy || _slot.historyIndex <= 0 ? null : () => _applyEdits(action: 'undo'),
            icon: const Icon(Icons.undo_rounded),
          ),
          IconButton(
            tooltip: 'Redo',
            onPressed: _busy || _slot.historyIndex >= _slot.historyLength - 1
                ? null
                : () => _applyEdits(action: 'redo'),
            icon: const Icon(Icons.redo_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            flex: 5,
            child: Container(
              width: double.infinity,
              color: AppColors.surfaceVariant.withValues(alpha: 0.45),
              child: Stack(
                children: [
                  Center(
                    child: InteractiveViewer(
                      minScale: 0.8,
                      maxScale: 4.0,
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: imgUrl.isEmpty
                            ? const Icon(Icons.image_outlined, size: 64)
                            : Image.network(
                                '$imgUrl?v=${_slot.historyIndex}_${_slot.historyLength}',
                                fit: BoxFit.contain,
                              ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 10,
                    left: 12,
                    child: SegmentedButton<bool>(
                      style: SegmentedButton.styleFrom(
                        backgroundColor: AppColors.surface,
                        selectedBackgroundColor: AppColors.brown,
                        selectedForegroundColor: AppColors.cream,
                      ),
                      segments: [
                        ButtonSegment(value: true, label: Text(isHi ? 'पहले' : 'Before')),
                        ButtonSegment(value: false, label: Text(isHi ? 'बाद में' : 'After')),
                      ],
                      selected: {_showBefore},
                      onSelectionChanged: (v) => setState(() => _showBefore = v.first),
                    ),
                  ),
                  if (_busy)
                    Container(
                      color: AppColors.background.withValues(alpha: 0.78),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const CircularProgressIndicator(color: AppColors.brown),
                            const SizedBox(height: 10),
                            Text(isHi ? 'लाइव प्रीव्यू बन रहा है...' : 'Updating live preview...'),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Expanded(
            flex: 6,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  isHi ? 'प्रोफेशनल बैकग्राउंड चुनें (वैकल्पिक)' : 'Professional Backgrounds (Optional)',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: AppColors.charcoal),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _bgChip(isHi ? 'जैसा है वैसा' : 'Keep Current', null),
                    _bgChip(isHi ? 'सफेद बैकग्राउंड' : 'Pure White', 'pure_white'),
                    _bgChip(isHi ? 'वार्म स्टूडियो' : 'Warm Studio', 'studio_warm'),
                    _bgChip(isHi ? 'मार्बल स्टूडियो' : 'Marble Studio', 'marble_beauty'),
                    _bgChip(isHi ? 'लक्ज़री स्टोन' : 'Travertine Luxury', 'travertine_luxury'),
                    _bgChip(isHi ? 'लिनन स्टूडियो' : 'Linen Editorial', 'linen_editorial'),
                    _bgChip(isHi ? 'सैंडस्टोन' : 'Sandstone Stage', 'terracotta_sandstone'),
                    _bgChip(isHi ? 'AI रूम बैकग्राउंड' : 'AI Lifestyle', 'lifestyle_ai'),
                    _bgChip(isHi ? 'असली फोटो' : 'Original', 'original'),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  isHi ? 'क्रॉप और घुमाव (Crop & Rotate)' : 'Crop & Rotate',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: AppColors.charcoal),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _cropChip(isHi ? 'पूरा' : 'Full', null),
                    _cropChip('Center 85%', {'x': 0.075, 'y': 0.075, 'w': 0.85, 'h': 0.85}),
                    _cropChip('Center 70%', {'x': 0.15, 'y': 0.15, 'w': 0.70, 'h': 0.70}),
                    _cropChip(isHi ? 'क्लोज़-अप 55%' : 'Close-up 55%', {'x': 0.225, 'y': 0.225, 'w': 0.55, 'h': 0.55}),
                    ActionChip(
                      avatar: const Icon(Icons.rotate_right_rounded, size: 18),
                      label: Text('${isHi ? 'घुमाएं' : 'Rotate'} ($_rotation°)'),
                      onPressed: _busy
                          ? null
                          : () {
                              setState(() => _rotation = (_rotation + 90) % 360);
                              _applyEdits(action: 'process');
                            },
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _slider(
                  isHi ? 'रोशनी (Brightness)' : 'Brightness',
                  _brightness,
                  0.8,
                  1.3,
                  (v) => setState(() => _brightness = v),
                ),
                _slider(
                  isHi ? 'कंट्रास्ट (Contrast)' : 'Contrast',
                  _contrast,
                  0.8,
                  1.3,
                  (v) => setState(() => _contrast = v),
                ),
                _slider(
                  isHi ? 'शार्पनेस (Sharpness)' : 'Sharpness',
                  _sharpness,
                  0.8,
                  1.6,
                  (v) => setState(() => _sharpness = v),
                ),
                if (showMeasurements) ...[
                  const Divider(height: 24),
                  Text(
                    isHi ? 'नाप बदलें (Live Measurement Preview)' : 'Edit Measurements (Live Preview)',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: AppColors.charcoal),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _lenCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: isHi ? 'लंबाई' : 'L',
                            filled: true,
                            fillColor: AppColors.surface,
                            isDense: true,
                            border: const OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: TextField(
                          controller: _widCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: isHi ? 'चौड़ाई' : 'W',
                            filled: true,
                            fillColor: AppColors.surface,
                            isDense: true,
                            border: const OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: TextField(
                          controller: _heiCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: isHi ? 'ऊंचाई' : 'H',
                            filled: true,
                            fillColor: AppColors.surface,
                            isDense: true,
                            border: const OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: TextField(
                          controller: _wtCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: isHi ? 'वजन(g)' : 'Wt(g)',
                            filled: true,
                            fillColor: AppColors.surface,
                            isDense: true,
                            border: const OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      DropdownButton<String>(
                        value: _unit,
                        items: const [
                          DropdownMenuItem(value: 'cm', child: Text('cm')),
                          DropdownMenuItem(value: 'inch', child: Text('inch')),
                        ],
                        onChanged: (v) {
                          setState(() => _unit = v ?? 'cm');
                          _applyEdits(action: 'process');
                        },
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.brown,
                            side: const BorderSide(color: AppColors.brown),
                          ),
                          onPressed: _busy ? null : () => _applyEdits(action: 'process'),
                          icon: const Icon(Icons.straighten_rounded, size: 18),
                          label: Text(isHi ? 'नाप अपडेट करें' : 'Update Measurements'),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 10),
                TextField(
                  controller: _instrCtrl,
                  onSubmitted: (_) => _applyEdits(action: 'process'),
                  decoration: InputDecoration(
                    labelText: isHi ? 'कस्टम निर्देश (एंटर दबाएं)' : 'Custom Instructions (press enter)',
                    filled: true,
                    fillColor: AppColors.surface,
                    border: const OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          SafeArea(
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              decoration: const BoxDecoration(
                color: AppColors.surface,
                border: Border(top: BorderSide(color: AppColors.borderLight)),
              ),
              child: Row(
                children: [
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.brown,
                      side: const BorderSide(color: AppColors.brown),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                    ),
                    onPressed: _busy ? null : () => Navigator.pop(context, {'status': 'retake'}),
                    icon: const Icon(Icons.camera_alt_outlined),
                    label: Text(isHi ? 'दोबारा लें' : 'Retake'),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.oliveGreen,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                      onPressed: _busy ? null : _confirmAndApprove,
                      icon: const Icon(Icons.check_circle_rounded),
                      label: Text(
                        isHi ? 'कन्फर्म और मंजूर करें' : 'Confirm & Approve',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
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

  Widget _bgChip(String label, String? mode) {
    final sel = _bgMode == mode;
    return ChoiceChip(
      label: Text(label),
      selected: sel,
      selectedColor: AppColors.brown,
      labelStyle: TextStyle(color: sel ? AppColors.cream : AppColors.charcoal, fontSize: 12.5),
      backgroundColor: AppColors.surface,
      onSelected: _busy
          ? null
          : (_) {
              setState(() => _bgMode = mode);
              _applyEdits(action: 'process');
            },
    );
  }

  Widget _cropChip(String label, Map<String, double>? box) {
    final sel = (_cropBox == null && box == null) ||
        (_cropBox != null && box != null && _cropBox!['w'] == box['w']);
    return ChoiceChip(
      label: Text(label),
      selected: sel,
      selectedColor: AppColors.terracotta,
      labelStyle: TextStyle(color: sel ? Colors.white : AppColors.charcoal, fontSize: 12),
      backgroundColor: AppColors.surface,
      onSelected: _busy
          ? null
          : (_) {
              setState(() => _cropBox = box);
              _applyEdits(action: 'process');
            },
    );
  }

  Widget _slider(String label, double val, double min, double max, ValueChanged<double> onChanged) {
    return Row(
      children: [
        SizedBox(width: 130, child: Text(label, style: const TextStyle(fontSize: 12.5))),
        Expanded(
          child: Slider(
            value: val.clamp(min, max),
            min: min,
            max: max,
            activeColor: AppColors.brown,
            onChanged: onChanged,
            onChangeEnd: (_) => _applyEdits(action: 'process'),
          ),
        ),
      ],
    );
  }
}
