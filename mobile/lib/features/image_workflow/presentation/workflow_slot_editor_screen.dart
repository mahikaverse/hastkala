import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/localization/language_provider.dart';
import '../../../core/models/product_background.dart';
import '../../../core/widgets/dual_language_selector_sheet.dart';
import '../../../core/widgets/product_background_painter.dart';
import '../../../core/widgets/voice_mute_button.dart';
import '../models/image_workflow_models.dart';
import '../services/image_workflow_service.dart';
import '../services/workflow_error_mapper.dart';
import '../services/workflow_voice_service.dart';
import 'editors/dimensions_overlay_painter.dart';
import 'editors/free_gifts_editor_panel.dart';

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
  final _picker = ImagePicker();
  late WorkflowSlot _slot;
  late Map<String, dynamic> _facts;

  bool get _isUiHindi =>
      (LanguageProvider.maybeOf(context)?.langCode ?? 'en') == 'hi';

  bool _showBefore = false;
  bool _busy = false;
  String? _errorMsg;
  int _renderTick = 0;

  // Main & Lifestyle & Detail controls
  String? _bgMode;
  Map<String, double>? _cropBox;
  int _rotation = 0;
  double _brightness = 1.0;
  double _contrast = 1.0;
  double _sharpness = 1.0;
  double _coverage = 0.85;
  double _offsetX = 0.0;
  double _offsetY = 0.0;
  final _instrCtrl = TextEditingController();

  // Free-hand drag & place studio background state
  ProductBackground? _selectedStudioBg;
  Offset _dragOffset = Offset.zero;
  double _dragScale = 1.0;
  bool _interactiveStudioMode = false;
  Size _lastCanvasSize = const Size(350, 350);

  // Dimensions editor state
  late final TextEditingController _lenCtrl;
  late final TextEditingController _widCtrl;
  late final TextEditingController _heiCtrl;
  late final DimensionStyleState _dimStyle;

  // Free Gifts / What's Included state
  final List<WorkflowIncludedItem> _includedItems = [];
  String _includedLayout = 'main_with_accessories';
  int _selectedAccessoryIdx = 0;
  String _includedBgHex = '#FFFFFF';

  @override
  void initState() {
    super.initState();
    _slot = widget.slot;
    _facts = Map<String, dynamic>.from(widget.verifiedFacts);

    _lenCtrl = TextEditingController(text: _facts['length_cm']?.toString() ?? '');
    _widCtrl = TextEditingController(text: _facts['width_cm']?.toString() ?? '');
    _heiCtrl = TextEditingController(text: _facts['height_cm']?.toString() ?? '');
    _dimStyle = DimensionStyleState(
      length: _lenCtrl.text,
      width: _widCtrl.text,
      height: _heiCtrl.text,
      unit: _facts['dimension_unit']?.toString() ?? 'cm',
    );

    _speakSectionGuidance();
  }

  void _speakSectionGuidance() {
    switch (_slot.role) {
      case 'main_image':
        _voice.speak(
          'आप यहाँ अपने प्रोडक्ट का बैकग्राउंड बदल सकते हैं। सफेद बैकग्राउंड चुनने के लिए इस विकल्प को दबाइए।',
          'You can change your product background here. Tap Pure White for an Amazon-ready main image.',
        );
        break;
      case 'package_contents':
        _voice.speak(
          'अगर आपके प्रोडक्ट के साथ कोई फ्री गिफ्ट मिलता है, तो उसकी फोटो यहाँ जोड़िए।',
          'If your product includes any free gift or accessory, add its photo and name here.',
        );
        break;
      case 'dimensions':
        _voice.speak(
          'यहाँ अपने प्रोडक्ट की लंबाई और चौड़ाई डालिए। आप नीचे से तीर और लिखाई का आकार भी बदल सकते हैं।',
          'Enter your product length and width here. You can also adjust arrow and text sizes below.',
        );
        break;
      case 'lifestyle':
        _voice.speak(
          'यहाँ आप अपने प्रोडक्ट के लिए प्रोफेशनल लाइफस्टाइल बैकग्राउंड चुन सकते हैं।',
          'Choose a professional lifestyle scene background for your product here.',
        );
        break;
      default:
        _voice.speak(
          'यहाँ आप क्रॉप, ज़ूम, रोशनी और शार्पनेस को बेहतर बना सकते हैं।',
          'Adjust crop, zoom, lighting, and sharpness to highlight product details.',
        );
    }
  }

  @override
  void dispose() {
    _instrCtrl.dispose();
    _lenCtrl.dispose();
    _widCtrl.dispose();
    _heiCtrl.dispose();
    super.dispose();
  }

  void _syncFactsFromControllers() {
    final l = double.tryParse(_lenCtrl.text.trim());
    final w = double.tryParse(_widCtrl.text.trim());
    final h = double.tryParse(_heiCtrl.text.trim());
    if (l != null) {
      _facts['length_cm'] = l;
    } else {
      _facts.remove('length_cm');
    }
    if (w != null) {
      _facts['width_cm'] = w;
    } else {
      _facts.remove('width_cm');
    }
    if (h != null) {
      _facts['height_cm'] = h;
    } else {
      _facts.remove('height_cm');
    }
    _facts['dimension_unit'] = _dimStyle.unit;
  }

  Future<void> _applyEdits({String action = 'process'}) async {
    _syncFactsFromControllers();
    setState(() {
      _busy = true;
      _errorMsg = null;
    });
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
        coverage: action == 'process' ? _coverage : null,
        offsetX: action == 'process' ? _offsetX : null,
        offsetY: action == 'process' ? _offsetY : null,
        dimensionStyle:
            action == 'process' && _slot.role == 'dimensions' ? _dimStyle.toBackendStyle() : null,
        includedItems: action == 'process' && _slot.role == 'package_contents'
            ? _includedItems.map((e) => e.toBackendJson()).toList()
            : null,
        includedLayout:
            action == 'process' && _slot.role == 'package_contents' ? _includedLayout : null,
        selectedAccessoryIndex:
            action == 'process' && _slot.role == 'package_contents' ? _selectedAccessoryIdx : null,
        includedBgColor:
            action == 'process' && _slot.role == 'package_contents' ? _includedBgHex : null,
        verifiedFacts: _facts.isNotEmpty ? _facts : null,
      );
      final updated = proj.slots.firstWhere((s) => s.id == _slot.id, orElse: () => _slot);
      if (!mounted) return;
      setState(() {
        _slot = updated;
        _showBefore = false;
        _busy = false;
        _interactiveStudioMode = false;
        _renderTick++;
        if (action == 'restore_original') {
          _bgMode = 'original';
          _selectedStudioBg = null;
          _dragOffset = Offset.zero;
          _dragScale = 1.0;
          _cropBox = null;
          _rotation = 0;
          _brightness = 1.0;
          _contrast = 1.0;
          _sharpness = 1.0;
          _offsetX = 0.0;
          _offsetY = 0.0;
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _errorMsg = WorkflowErrorMapper.format(e, isHi: _isUiHindi);
      });
    }
  }

  Future<void> _pickAccessoryPhoto(int idx, ImageSource source) async {
    final xFile = await _picker.pickImage(source: source, imageQuality: 95);
    if (xFile == null || !mounted) return;
    final item = _includedItems[idx];
    setState(() {
      item.localPath = xFile.path;
      item.isUploading = true;
    });
    try {
      final url = await _service.uploadAccessoryPhoto(
        projectId: widget.project.id,
        slotId: _slot.id,
        filePath: xFile.path,
        removeBg: item.removeBg,
      );
      if (!mounted) return;
      setState(() {
        item.remoteUrl = url;
        item.isUploading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        item.isUploading = false;
        _errorMsg = 'Could not upload accessory photo: $e';
      });
    }
  }

  Future<void> _confirmAndApprove() async {
    setState(() {
      _busy = true;
      _errorMsg = null;
    });
    try {
      await _service.approveSlot(widget.project.id, _slot.id);
      await _voice.speakApproved();
      if (!mounted) return;
      Navigator.pop(context, {'status': 'approved', 'facts': _facts});
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _errorMsg = WorkflowErrorMapper.format(e, isHi: _isUiHindi);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isDimensions = _slot.role == 'dimensions';
    final rawUrl = _showBefore
        ? _slot.originalUrl
        : (isDimensions
            ? (_slot.cutoutUrl ?? _slot.originalUrl)
            : (_slot.processedUrl ?? _slot.originalUrl));
    final imgUrl = _service.resolveUrl(rawUrl);
    final cutoutImgUrl = _service.resolveUrl(_slot.cutoutUrl ?? _slot.processedUrl ?? _slot.originalUrl);
    final isHi = _isUiHindi;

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
          IconButton(
            tooltip: isHi ? 'असली फोटो वापस लाएं' : 'Restore Original',
            onPressed: _busy ? null : () => _applyEdits(action: 'restore_original'),
            icon: const Icon(Icons.restart_alt_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          // Live Preview Area
          Expanded(
            flex: 5,
            child: Container(
              width: double.infinity,
              color: Colors.white,
              child: Stack(
                children: [
                  if (_interactiveStudioMode && _selectedStudioBg != null && !_showBefore)
                    LayoutBuilder(
                      builder: (context, constraints) {
                        _lastCanvasSize = Size(constraints.maxWidth, constraints.maxHeight);
                        return ClipRect(
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              CustomPaint(
                                size: _lastCanvasSize,
                                painter: ProductBackgroundPainter(background: _selectedStudioBg!),
                              ),
                              if (!_selectedStudioBg!.isTransparent && !_selectedStudioBg!.isOriginal)
                                CustomPaint(
                                  size: _lastCanvasSize,
                                  painter: ProductContactShadowPainter(
                                    intensity: _selectedStudioBg!.shadowIntensity,
                                    scale: _dragScale,
                                    offset: _dragOffset,
                                  ),
                                ),
                              GestureDetector(
                                onScaleUpdate: (details) {
                                  setState(() {
                                    _dragOffset += details.focalPointDelta;
                                    if (details.scale != 1.0) {
                                      _dragScale = (_dragScale * details.scale).clamp(0.4, 2.5);
                                    }
                                    _offsetX = (_dragOffset.dx / _lastCanvasSize.width).clamp(-0.4, 0.4);
                                    _offsetY = (_dragOffset.dy / _lastCanvasSize.height).clamp(-0.4, 0.4);
                                    _coverage = (0.85 * _dragScale).clamp(0.45, 1.8);
                                  });
                                },
                                child: Center(
                                  child: Transform.translate(
                                    offset: _dragOffset,
                                    child: Transform.scale(
                                      scale: _dragScale,
                                      child: FractionallySizedBox(
                                        widthFactor: 0.78,
                                        heightFactor: 0.78,
                                        child: cutoutImgUrl.isEmpty
                                            ? const Icon(Icons.image_outlined, size: 64)
                                            : Image.network(
                                                _cacheBustUrl(cutoutImgUrl),
                                                fit: BoxFit.contain,
                                              ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              Positioned(
                                bottom: 8,
                                left: 12,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.65),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    isHi ? 'प्रोडक्ट को उंगली से खींचकर रखें' : 'Drag & pinch to place product',
                                    style: const TextStyle(color: Colors.white, fontSize: 11),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    )
                  else
                    Center(
                      child: InteractiveViewer(
                        minScale: 0.8,
                        maxScale: 4.5,
                        child: AspectRatio(
                          aspectRatio: 1,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              Padding(
                                padding: EdgeInsets.all(isDimensions ? 38 : 14),
                                child: imgUrl.isEmpty
                                    ? const Icon(Icons.image_outlined, size: 64)
                                    : Image.network(
                                        _cacheBustUrl(imgUrl),
                                        key: ValueKey('${imgUrl}_$_renderTick'),
                                        fit: BoxFit.contain,
                                        loadingBuilder: (_, child, progress) {
                                          if (progress == null) return child;
                                          return const Center(
                                            child: CircularProgressIndicator(color: AppColors.brown),
                                          );
                                        },
                                        errorBuilder: (_, err, __) => Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(Icons.broken_image_outlined, size: 48, color: Colors.redAccent),
                                            const SizedBox(height: 6),
                                            Text(
                                              isHi ? 'फोटो लोड नहीं हुई' : 'Could not load image preview',
                                              style: const TextStyle(fontSize: 12, color: Colors.redAccent),
                                            ),
                                          ],
                                        ),
                                      ),
                              ),
                              if (isDimensions && !_showBefore)
                                IgnorePointer(
                                  child: CustomPaint(
                                    painter: DimensionsOverlayPainter(state: _dimStyle),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  if (_slot.role == 'main_image' ||
                      _slot.role == 'lifestyle' ||
                      _slot.role == 'alternate_angle' ||
                      _slot.role == 'interior_view')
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
                      color: Colors.black.withValues(alpha: 0.32),
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.brown),
                              ),
                              const SizedBox(width: 10),
                              Text(isHi ? 'लाइव प्रीव्यू बन रहा है...' : 'Updating preview...'),
                            ],
                          ),
                        ),
                      ),
                    ),
                  if (_errorMsg != null && !_busy)
                    Positioned(
                      bottom: 8,
                      left: 12,
                      right: 12,
                      child: Material(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(10),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          child: Row(
                            children: [
                              const Icon(Icons.error_outline, color: Colors.red, size: 18),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _errorMsg!,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 11.5, color: Colors.red),
                                ),
                              ),
                              TextButton(
                                onPressed: () => _applyEdits(action: 'process'),
                                child: Text(isHi ? 'फिर से कोशिश करें' : 'Retry'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),

          // Dedicated Editor Panel per Image Role
          Expanded(
            flex: 6,
            child: _buildRoleSpecificEditor(isHi),
          ),

          // Bottom Action Bar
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

  String _cacheBustUrl(String url) {
    final sep = url.contains('?') ? '&' : '?';
    return '$url${sep}v=${_slot.historyIndex}_${_slot.historyLength}_$_renderTick';
  }

  Widget _buildRoleSpecificEditor(bool isHi) {
    switch (_slot.role) {
      case 'main_image':
        return _buildMainImageEditor(isHi);
      case 'package_contents':
        return FreeGiftsEditorPanel(
          items: _includedItems,
          layout: _includedLayout,
          selectedIndex: _selectedAccessoryIdx,
          bgHex: _includedBgHex,
          isHi: isHi,
          busy: _busy,
          onLayoutChanged: (v) => setState(() => _includedLayout = v),
          onSelectedIndexChanged: (i) => setState(() => _selectedAccessoryIdx = i),
          onBgHexChanged: (c) => setState(() => _includedBgHex = c),
          onAddItem: () {
            setState(() {
              _includedItems.add(WorkflowIncludedItem(
                id: 'it_${DateTime.now().millisecondsSinceEpoch}',
              ));
              _selectedAccessoryIdx = _includedItems.length - 1;
            });
          },
          onPickImage: _pickAccessoryPhoto,
          onRemoveItem: (i) => setState(() {
            _includedItems.removeAt(i);
            if (_selectedAccessoryIdx >= _includedItems.length) {
              _selectedAccessoryIdx = (_includedItems.length - 1).clamp(0, 999);
            }
          }),
          onReorder: (oldIdx, newIdx) => setState(() {
            final moved = _includedItems.removeAt(oldIdx);
            _includedItems.insert(newIdx, moved);
          }),
          onChanged: () => setState(() {}),
          onGenerateInfographic: () => _applyEdits(action: 'process'),
          resolveUrl: _service.resolveUrl,
        );
      case 'dimensions':
        return _buildDimensionsEditor(isHi);
      case 'lifestyle':
      case 'alternate_angle':
      case 'interior_view':
        return _buildLifestyleEditor(isHi);
      default:
        return _buildTextureDetailEditor(isHi);
    }
  }

  // ── A. Main Product Image Editor ─────────────────────────────────────────
  Widget _buildMainImageEditor(bool isHi) {
    const amazonPresets = [
      ('pure_white', 'Pure White', 'सफेद (Amazon)', Color(0xFFFFFFFF)),
    ];
    const secondaryPresets = [
      ('soft_grey', 'Soft Grey', 'हल्का ग्रे', Color(0xFFF2F3F5)),
      ('warm_off_white', 'Warm Off-White', 'ऑफ-व्हाइट', Color(0xFFFAF7F2)),
      ('beige', 'Beige', 'बेज', Color(0xFFEDE5D8)),
      ('light_studio', 'Light Studio', 'लाइट स्टूडियो', Color(0xFFF4F6F9)),
      ('neutral_gradient', 'Neutral Gradient', 'न्यूट्रल ग्रेडिएंट', Color(0xFFE6E3EC)),
      ('clean_studio', 'Premium Studio', 'प्रीमियम स्टूडियो', Color(0xFFEBE4DB)),
      ('original', 'Original', 'असली फोटो', Color(0xFFDADADA)),
    ];

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Text(
          isHi ? 'Amazon मुख्य फोटो (सफेद बैकग्राउंड)' : 'Amazon Main Image Rule',
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: AppColors.charcoal),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ...amazonPresets.map((p) => _bgSwatchChip(p.$1, isHi ? p.$3 : p.$2, p.$4, isAmazon: true)),
            ActionChip(
              avatar: const Icon(Icons.auto_fix_high_rounded, size: 16),
              label: Text(isHi ? 'बैकग्राउंड हटाएं' : 'Remove Background'),
              onPressed: _busy
                  ? null
                  : () {
                      setState(() => _bgMode = 'pure_white');
                      _applyEdits(action: 'process');
                    },
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          isHi ? 'प्रोफेशनल बैकग्राउंड प्रीसेट' : 'Professional Background Presets',
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: AppColors.charcoal),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 82,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: secondaryPresets.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, idx) {
              final p = secondaryPresets[idx];
              return _bgThumbCard(p.$1, isHi ? p.$3 : p.$2, p.$4);
            },
          ),
        ),
        const SizedBox(height: 12),
        Text(
          isHi ? 'पोजीशन और क्रॉप' : 'Position, Crop & Rotate',
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: AppColors.charcoal),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            _cropChip(isHi ? 'पूरा' : 'Full', null),
            _cropChip('Center 85%', {'x': 0.075, 'y': 0.075, 'w': 0.85, 'h': 0.85}),
            _cropChip('Center 70%', {'x': 0.15, 'y': 0.15, 'w': 0.70, 'h': 0.70}),
            ActionChip(
              avatar: const Icon(Icons.rotate_right_rounded, size: 17),
              label: Text('${isHi ? 'घुमाएं' : 'Rotate'} $_rotation°'),
              onPressed: _busy
                  ? null
                  : () {
                      setState(() => _rotation = (_rotation + 90) % 360);
                      _applyEdits(action: 'process');
                    },
            ),
          ],
        ),
        _slider(isHi ? 'प्रोडक्ट साइज़' : 'Product Scale', _coverage, 0.55, 0.94,
            (v) => setState(() => _coverage = v)),
        _slider(isHi ? 'रोशनी (Brightness)' : 'Lighting', _brightness, 0.8, 1.3,
            (v) => setState(() => _brightness = v)),
        _slider(isHi ? 'कंट्रास्ट (Contrast)' : 'Contrast', _contrast, 0.8, 1.3,
            (v) => setState(() => _contrast = v)),
      ],
    );
  }

  // ── C. Dimensions Image Editor (ONLY Dimension Controls) ─────────────────
  Widget _buildDimensionsEditor(bool isHi) {
    const units = ['cm', 'mm', 'in', 'm'];
    const arrowColors = [
      Color(0xFF1F2937),
      Color(0xFFDC2626),
      Color(0xFF2563EB),
      Color(0xFF059669),
    ];
    const fontColors = [
      Color(0xFF111827),
      Color(0xFFDC2626),
      Color(0xFF1D4ED8),
      Color(0xFFFFFFFF),
    ];

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _widCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onChanged: (v) => setState(() => _dimStyle.width = v),
                decoration: InputDecoration(
                  labelText: isHi ? 'चौड़ाई (W)' : 'Width',
                  isDense: true,
                  border: const OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: TextField(
                controller: _heiCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onChanged: (v) => setState(() => _dimStyle.height = v),
                decoration: InputDecoration(
                  labelText: isHi ? 'ऊंचाई (H)' : 'Height',
                  isDense: true,
                  border: const OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: TextField(
                controller: _lenCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onChanged: (v) => setState(() => _dimStyle.length = v),
                decoration: InputDecoration(
                  labelText: isHi ? 'लंबाई (L)' : 'Length',
                  isDense: true,
                  border: const OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(width: 6),
            DropdownButton<String>(
              value: units.contains(_dimStyle.unit) ? _dimStyle.unit : 'cm',
              items: units.map((u) => DropdownMenuItem(value: u, child: Text(u))).toList(),
              onChanged: (v) => setState(() => _dimStyle.unit = v ?? 'cm'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _slider(isHi ? 'तीर की मोटाई' : 'Arrow Thickness', _dimStyle.arrowThickness, 2.0, 8.0,
            (v) => setState(() => _dimStyle.arrowThickness = v), applyOnEnd: false),
        _slider(isHi ? 'तीर की लंबाई' : 'Arrow Length', _dimStyle.arrowLength, 0.5, 1.0,
            (v) => setState(() => _dimStyle.arrowLength = v), applyOnEnd: false),
        _slider(isHi ? 'लिखाई का आकार' : 'Font Size', _dimStyle.fontSize, 14.0, 38.0,
            (v) => setState(() => _dimStyle.fontSize = v), applyOnEnd: false),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            _styleChip('Outside', _dimStyle.arrowPosition == 'outside',
                () => setState(() => _dimStyle.arrowPosition = 'outside')),
            _styleChip('Compact', _dimStyle.arrowPosition == 'compact',
                () => setState(() => _dimStyle.arrowPosition = 'compact')),
            _styleChip('Inside', _dimStyle.arrowPosition == 'inside',
                () => setState(() => _dimStyle.arrowPosition = 'inside')),
            _styleChip('Label Center', _dimStyle.labelPosition == 'center',
                () => setState(() => _dimStyle.labelPosition = 'center')),
            _styleChip('Label Above', _dimStyle.labelPosition == 'above',
                () => setState(() => _dimStyle.labelPosition = 'above')),
            _styleChip('Bold', _dimStyle.fontWeight == FontWeight.w700, () {
              setState(() {
                _dimStyle.fontWeight = _dimStyle.fontWeight == FontWeight.w700
                    ? FontWeight.w500
                    : FontWeight.w700;
              });
            }),
            _styleChip('Label BG', _dimStyle.showLabelBg,
                () => setState(() => _dimStyle.showLabelBg = !_dimStyle.showLabelBg)),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Text(isHi ? 'तीर:' : 'Arrow:', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
            const SizedBox(width: 6),
            ...arrowColors.map((c) => _colorDot(c, _dimStyle.arrowColor == c,
                () => setState(() => _dimStyle.arrowColor = c))),
            const SizedBox(width: 12),
            Text(isHi ? 'टेक्स्ट:' : 'Text:', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
            const SizedBox(width: 6),
            ...fontColors.map((c) => _colorDot(c, _dimStyle.fontColor == c, () {
                  setState(() {
                    _dimStyle.fontColor = c;
                    if (c == Colors.white) {
                      _dimStyle.labelBgColor = const Color(0xFF1F2937);
                      _dimStyle.showLabelBg = true;
                    } else {
                      _dimStyle.labelBgColor = Colors.white;
                    }
                  });
                })),
          ],
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.brown,
            foregroundColor: AppColors.cream,
          ),
          onPressed: _busy ? null : () => _applyEdits(action: 'process'),
          icon: const Icon(Icons.straighten_rounded, size: 18),
          label: Text(isHi ? 'नाप ग्राफ़िक अपडेट करें' : 'Generate Measurement Graphic'),
        ),
      ],
    );
  }

  // ── D. Lifestyle & Studio Free-Hand Placement Editor ──────────────────────
  Widget _buildLifestyleEditor(bool isHi) {
    final studioBgs = ProductBackground.library
        .where((b) => !b.isTransparent && !b.isOriginal)
        .toList();

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Text(
          isHi
              ? 'स्टूडियो / लाइफस्टाइल बैकग्राउंड चुनें (उंगली से प्रोडक्ट रखें)'
              : 'Studio & Lifestyle Backgrounds (Drag & Place)',
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: AppColors.charcoal),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 92,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: studioBgs.length + 1,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, idx) {
              if (idx == 0) {
                final sel = _bgMode == 'lifestyle_ai' && !_interactiveStudioMode;
                return GestureDetector(
                  onTap: _busy
                      ? null
                      : () {
                          setState(() {
                            _bgMode = 'lifestyle_ai';
                            _interactiveStudioMode = false;
                          });
                          _applyEdits(action: 'process');
                        },
                  child: Column(
                    children: [
                      Container(
                        width: 62,
                        height: 62,
                        decoration: BoxDecoration(
                          color: const Color(0xFFE7D7C9),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: sel ? AppColors.brown : AppColors.border,
                            width: sel ? 2.5 : 1.0,
                          ),
                        ),
                        child: const Icon(Icons.auto_awesome, color: AppColors.brown),
                      ),
                      const SizedBox(height: 3),
                      SizedBox(
                        width: 66,
                        child: Text(
                          isHi ? 'AI रूम सीन' : 'AI Scene',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                );
              }
              final bg = studioBgs[idx - 1];
              final sel = _selectedStudioBg?.id == bg.id;
              return GestureDetector(
                onTap: _busy
                    ? null
                    : () {
                        setState(() {
                          _selectedStudioBg = bg;
                          _bgMode = bg.id;
                          _interactiveStudioMode = true;
                        });
                      },
                child: Column(
                  children: [
                    Container(
                      width: 62,
                      height: 62,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: sel ? AppColors.brown : AppColors.border,
                          width: sel ? 2.5 : 1.0,
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: CustomPaint(
                          painter: ProductBackgroundPainter(
                            background: bg,
                            isThumbnail: true,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 3),
                    SizedBox(
                      width: 66,
                      child: Text(
                        bg.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: sel ? FontWeight.w700 : FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        _slider(
          isHi ? 'प्रोडक्ट साइज़' : 'Product Scale',
          _dragScale.clamp(0.4, 2.2),
          0.4,
          2.2,
          (v) => setState(() {
            _dragScale = v;
            _coverage = (0.85 * v).clamp(0.45, 1.8);
          }),
          applyOnEnd: false,
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _instrCtrl,
          onSubmitted: (_) => _applyEdits(action: 'process'),
          decoration: InputDecoration(
            labelText: isHi ? 'सीन निर्देश (जैसे wooden table, warm sunlight)' : 'Scene prompt (optional)',
            filled: true,
            fillColor: AppColors.surface,
            isDense: true,
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            if (_interactiveStudioMode)
              OutlinedButton.icon(
                onPressed: () => setState(() {
                  _dragOffset = Offset.zero;
                  _dragScale = 1.0;
                  _offsetX = 0.0;
                  _offsetY = 0.0;
                  _coverage = 0.85;
                }),
                icon: const Icon(Icons.center_focus_strong_rounded, size: 17),
                label: Text(isHi ? 'बीच में लाएं' : 'Center'),
              ),
            if (_interactiveStudioMode) const SizedBox(width: 8),
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.terracotta,
                  foregroundColor: Colors.white,
                ),
                onPressed: _busy
                    ? null
                    : () {
                        setState(() => _bgMode = _bgMode ?? 'lifestyle_ai');
                        _applyEdits(action: 'process');
                      },
                icon: const Icon(Icons.auto_fix_high_rounded, size: 18),
                label: Text(isHi ? 'AI से असली जैसा बनाएं' : 'AI Harmonize (Make Real)'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ── E. Texture / Detail Image Editor ─────────────────────────────────────
  Widget _buildTextureDetailEditor(bool isHi) {
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Text(
          isHi ? 'क्रॉप और ज़ूम (Texture / Detail)' : 'Crop & Zoom',
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: AppColors.charcoal),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _cropChip(isHi ? 'पूरा' : 'Full', null),
            _cropChip('Center 75%', {'x': 0.125, 'y': 0.125, 'w': 0.75, 'h': 0.75}),
            _cropChip(isHi ? 'क्लोज़-अप 55%' : 'Close-up 55%', {'x': 0.225, 'y': 0.225, 'w': 0.55, 'h': 0.55}),
            ActionChip(
              avatar: const Icon(Icons.cleaning_services_outlined, size: 16),
              label: Text(isHi ? 'बैकग्राउंड साफ करें' : 'Clean Background'),
              onPressed: _busy
                  ? null
                  : () {
                      setState(() => _bgMode = 'soft_grey');
                      _applyEdits(action: 'process');
                    },
            ),
          ],
        ),
        const SizedBox(height: 10),
        _slider(isHi ? 'रोशनी (Lighting)' : 'Lighting', _brightness, 0.8, 1.3,
            (v) => setState(() => _brightness = v)),
        _slider(isHi ? 'कंट्रास्ट (Contrast)' : 'Contrast', _contrast, 0.8, 1.4,
            (v) => setState(() => _contrast = v)),
        _slider(isHi ? 'शार्पनेस (Sharpness)' : 'Sharpness / Detail', _sharpness, 0.8, 1.8,
            (v) => setState(() => _sharpness = v)),
      ],
    );
  }

  Widget _bgSwatchChip(String mode, String label, Color color, {bool isAmazon = false}) {
    final sel = _bgMode == mode;
    return ChoiceChip(
      avatar: CircleAvatar(backgroundColor: color, radius: 9),
      label: Text(label, style: TextStyle(fontSize: 12, color: sel ? AppColors.cream : AppColors.charcoal)),
      selected: sel,
      selectedColor: AppColors.brown,
      backgroundColor: AppColors.surface,
      onSelected: _busy
          ? null
          : (_) {
              setState(() => _bgMode = mode);
              _applyEdits(action: 'process');
            },
    );
  }

  Widget _bgThumbCard(String mode, String label, Color color) {
    final sel = _bgMode == mode;
    return GestureDetector(
      onTap: _busy
          ? null
          : () {
              setState(() => _bgMode = mode);
              _applyEdits(action: 'process');
            },
      child: Column(
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: sel ? AppColors.brown : AppColors.border,
                width: sel ? 2.5 : 1.0,
              ),
            ),
            child: sel ? const Icon(Icons.check_circle, size: 18, color: AppColors.brown) : null,
          ),
          const SizedBox(height: 3),
          SizedBox(
            width: 64,
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 10,
                fontWeight: sel ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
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

  Widget _styleChip(String label, bool sel, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: sel ? AppColors.brown : AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: sel ? AppColors.brown : AppColors.borderLight),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: sel ? AppColors.cream : AppColors.charcoal,
          ),
        ),
      ),
    );
  }

  Widget _colorDot(Color color, bool sel, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(right: 6),
        width: 22,
        height: 22,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: sel ? AppColors.brown : AppColors.border, width: sel ? 2.5 : 1.0),
        ),
      ),
    );
  }

  Widget _slider(
    String label,
    double val,
    double min,
    double max,
    ValueChanged<double> onChanged, {
    bool applyOnEnd = true,
  }) {
    return Row(
      children: [
        SizedBox(width: 125, child: Text(label, style: const TextStyle(fontSize: 12))),
        Expanded(
          child: Slider(
            value: val.clamp(min, max),
            min: min,
            max: max,
            activeColor: AppColors.brown,
            onChanged: onChanged,
            onChangeEnd: applyOnEnd ? (_) => _applyEdits(action: 'process') : null,
          ),
        ),
      ],
    );
  }
}
