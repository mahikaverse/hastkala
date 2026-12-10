import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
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

  String get _langCode =>
      LanguageProvider.maybeOf(context)?.langCode ?? 'en';

  bool get _isUiHindi => _langCode == 'hi';

  String _tr(Map<String, String> m) =>
      m[_langCode] ?? m['en'] ?? m.values.first;

  bool _showBefore = false;
  bool _busy = false;
  bool _capturingFinal = false;
  String? _errorMsg;
  int _renderTick = 0;

  // Main & Lifestyle & Detail controls
  String? _bgMode;
  Map<String, double>? _cropBox;
  double _rotationDeg = 0.0;
  double _brightness = 1.0;
  double _contrast = 1.0;
  double _sharpness = 1.0;
  double _coverage = 0.85;
  double _offsetX = 0.0;
  double _offsetY = 0.0;
  final _instrCtrl = TextEditingController();
  final GlobalKey _canvasBoundaryKey = GlobalKey();

  // Undo / Redo snapshot stack for local live edits
  final List<_EditorSnapshot> _undoStack = [];
  final List<_EditorSnapshot> _redoStack = [];

  // Gesture base values for smooth 1-finger drag + 2-finger pinch & rotate
  double _gestureBaseCoverage = 0.85;
  double _gestureBaseRotationDeg = 0.0;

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
  double? _cutoutAspectRatio;
  String? _resolvedAspectUrl;

  // Free Gifts / What's Included state
  final List<WorkflowIncludedItem> _includedItems = [];
  final List<GiftDetailBlock> _giftDetailBlocks = [];
  String _collageHeading = "WHAT'S INCLUDED";
  double _collageSpacing = 12.0;
  String _includedLayout = 'all_arranged';
  int _selectedAccessoryIdx = 0;
  String _includedBgHex = '#FFFFFF';
  double _giftGestureBaseScale = 1.0;
  double _giftGestureBaseRot = 0.0;

  @override
  void initState() {
    super.initState();
    _slot = widget.slot;
    _facts = Map<String, dynamic>.from(widget.verifiedFacts);
    if (_slot.role == 'main_image') {
      _bgMode = 'pure_white';
    }

    _lenCtrl = TextEditingController(text: _facts['length_cm']?.toString() ?? '');
    _widCtrl = TextEditingController(text: _facts['width_cm']?.toString() ?? '');
    _heiCtrl = TextEditingController(text: _facts['height_cm']?.toString() ?? '');
    _dimStyle = DimensionStyleState(
      length: _lenCtrl.text,
      width: _widCtrl.text,
      height: _heiCtrl.text,
      unit: _facts['dimension_unit']?.toString() ?? 'cm',
    );
    final savedDimStyle = _slot.editParams['dimension_style'];
    if (savedDimStyle is Map) {
      _restoreDimStyle(Map<String, dynamic>.from(savedDimStyle));
    }
    if (_slot.role == 'package_contents') {
      _restoreGiftCollageState();
    }
    if ((_slot.role == 'dimensions' || _slot.role == 'main_image') &&
        (_slot.cutoutUrl == null || _slot.cutoutUrl!.isEmpty) &&
        (_slot.originalUrl != null && _slot.originalUrl!.isNotEmpty)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _ensureCleanCutout();
      });
    }

    _speakSectionGuidance();
  }

  Color _parseColorHex(String? hex, Color fallback) {
    if (hex == null || hex.isEmpty) return fallback;
    final clean = hex.replaceFirst('#', '').trim();
    if (clean.length == 6) {
      final val = int.tryParse('FF$clean', radix: 16);
      if (val != null) return Color(val);
    }
    return fallback;
  }

  void _restoreDimStyle(Map<String, dynamic> st) {
    _dimStyle.arrowPosition = st['arrow_position']?.toString() ?? _dimStyle.arrowPosition;
    _dimStyle.arrowLength = ((st['arrow_length'] as num?)?.toDouble() ?? _dimStyle.arrowLength).clamp(0.5, 1.15);
    final rawThick = (st['arrow_thickness'] as num?)?.toDouble();
    if (rawThick != null) _dimStyle.arrowThickness = (rawThick / 1.4).clamp(2.0, 8.0);
    _dimStyle.arrowColor = _parseColorHex(st['arrow_color']?.toString(), _dimStyle.arrowColor);
    _dimStyle.labelPosition = st['label_position']?.toString() ?? _dimStyle.labelPosition;
    final rawFont = (st['font_size'] as num?)?.toDouble();
    if (rawFont != null) _dimStyle.fontSize = (rawFont / 1.6).clamp(14.0, 38.0);
    _dimStyle.fontWeight =
        st['font_weight']?.toString() == 'normal' ? FontWeight.w500 : FontWeight.w700;
    _dimStyle.fontColor = _parseColorHex(st['font_color']?.toString(), _dimStyle.fontColor);
    if (st['show_label_bg'] is bool) _dimStyle.showLabelBg = st['show_label_bg'] as bool;
    _dimStyle.labelBgColor = _parseColorHex(st['label_bg_color']?.toString(), _dimStyle.labelBgColor);
  }

  void _resolveCutoutAspectRatio(String url) {
    if (url.isEmpty || _resolvedAspectUrl == url) return;
    _resolvedAspectUrl = url;
    final provider = NetworkImage(_cacheBustUrl(url));
    final stream = provider.resolve(ImageConfiguration.empty);
    late final ImageStreamListener listener;
    listener = ImageStreamListener(
      (ImageInfo info, bool _) {
        final w = info.image.width.toDouble();
        final h = info.image.height.toDouble();
        if (w > 0 && h > 0 && mounted) {
          setState(() => _cutoutAspectRatio = w / h);
        }
        stream.removeListener(listener);
      },
      onError: (_, _) => stream.removeListener(listener),
    );
    stream.addListener(listener);
  }

  void _restoreGiftCollageState() {
    final saved = _slot.editParams['gift_collage_state'];
    if (saved is Map) {
      final gc = Map<String, dynamic>.from(saved);
      _collageHeading = gc['heading']?.toString() ?? _collageHeading;
      _collageSpacing = (gc['spacing'] as num?)?.toDouble() ?? _collageSpacing;
      _includedBgHex = gc['bg_hex']?.toString() ?? _includedBgHex;
      final itemsRaw = gc['items'];
      if (itemsRaw is List) {
        _includedItems
          ..clear()
          ..addAll(itemsRaw.whereType<Map>().map((e) => WorkflowIncludedItem.fromJson(Map<String, dynamic>.from(e))));
      }
      final blocksRaw = gc['detail_blocks'];
      if (blocksRaw is List) {
        _giftDetailBlocks
          ..clear()
          ..addAll(blocksRaw.whereType<Map>().map((e) => GiftDetailBlock.fromJson(Map<String, dynamic>.from(e))));
      }
    } else if (_slot.editParams['included_items'] is List) {
      final raw = _slot.editParams['included_items'] as List;
      _includedItems
        ..clear()
        ..addAll(raw.whereType<Map>().map((e) => WorkflowIncludedItem.fromJson(Map<String, dynamic>.from(e))));
    }
    if (_includedItems.isEmpty) {
      _includedItems.add(WorkflowIncludedItem(id: 'gift_${DateTime.now().millisecondsSinceEpoch}'));
    }
    if (_giftDetailBlocks.isEmpty) {
      _giftDetailBlocks.add(GiftDetailBlock(
        id: 'blk_${DateTime.now().millisecondsSinceEpoch}',
        heading: "WHAT'S INCLUDED",
      ));
    }
  }

  Map<String, dynamic> _buildGiftCollagePayload() => {
        'heading': _collageHeading.trim().isEmpty ? "WHAT'S INCLUDED" : _collageHeading.trim(),
        'spacing': _collageSpacing,
        'bg_hex': _includedBgHex,
        'items': _includedItems.map((e) => e.toBackendJson()).toList(),
        'detail_blocks': _giftDetailBlocks.map((b) => b.toJson()).toList(),
      };

  void _setGiftCount(int count) {
    final target = count.clamp(1, 12);
    setState(() {
      while (_includedItems.length < target) {
        _includedItems.add(WorkflowIncludedItem(
          id: 'gift_${DateTime.now().microsecondsSinceEpoch}_${_includedItems.length}',
        ));
      }
      while (_includedItems.length > target) {
        _includedItems.removeLast();
      }
      if (_selectedAccessoryIdx >= _includedItems.length) {
        _selectedAccessoryIdx = (_includedItems.length - 1).clamp(0, 999);
      }
    });
  }

  Future<void> _ensureCleanCutout() async {
    setState(() => _busy = true);
    try {
      await _applyEdits(action: 'process');
    } catch (_) {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _speakSectionGuidance() {
    switch (_slot.role) {
      case 'main_image':
        _voice.speakMap({
          'hi': 'आप यहाँ अपने प्रोडक्ट का बैकग्राउंड बदल सकते हैं। सफेद बैकग्राउंड चुनने के लिए इस विकल्प को दबाइए।',
          'mr': 'तुम्ही येथे तुमच्या उत्पादनाचा बॅकग्राउंड बदलू शकता. पांढरा बॅकग्राउंड निवडण्यासाठी हा पर्याय दाबा.',
          'gu': 'તમે અહીં તમારા ઉત્પાદનનું બેકગ્રાઉન્ડ બદલી શકો છો. સફેદ બેકગ્રાઉન્ડ પસંદ કરવા માટે આ વિકલ્પ દબાવો.',
          'en': 'You can change your product background here. Tap Pure White for an Amazon-ready main image.',
        }, 'You can change your product background here. Tap Pure White for an Amazon-ready main image.');
        break;
      case 'package_contents':
        _voice.speakMap({
          'hi': 'अगर आपके प्रोडक्ट के साथ कोई फ्री गिफ्ट मिलता है, तो उसकी फोटो यहाँ जोड़िए।',
          'mr': 'जर तुमच्या उत्पादनासोबत कोणतीही मोफत भेटवस्तू मिळत असेल, तर तिचा फोटो येथे जोडा.',
          'gu': 'જો તમારા ઉત્પાદન સાથે કોઈ ફ્રી ગિફ્ટ મળતી હોય, તો તેનો ફોટો અહીં ઉમેરો.',
          'en': 'If your product includes any free gift or accessory, add its photo and name here.',
        }, 'If your product includes any free gift or accessory, add its photo and name here.');
        break;
      case 'dimensions':
        _voice.speakMap({
          'hi': 'यहाँ अपने प्रोडक्ट की लंबाई और चौड़ाई डालिए। आप नीचे से तीर और लिखाई का आकार भी बदल सकते हैं।',
          'mr': 'येथे तुमच्या उत्पादनाची लांबी आणि रुंदी लिहा. तुम्ही खालून बाण आणि मजकुराचा आकारही बदलू शकता.',
          'gu': 'અહીં તમારા ઉત્પાદનની લંબાઈ અને પહોળાઈ દાખલ કરો. તમે નીચેથી તીર અને લખાણનું કદ પણ બદલી શકો છો.',
          'en': 'Enter your product length and width here. You can also adjust arrow and text sizes below.',
        }, 'Enter your product length and width here. You can also adjust arrow and text sizes below.');
        break;
      case 'lifestyle':
        _voice.speakMap({
          'hi': 'यहाँ आप अपने प्रोडक्ट के लिए प्रोफेशनल लाइफस्टाइल बैकग्राउंड चुन सकते हैं।',
          'mr': 'येथे तुम्ही तुमच्या उत्पादनासाठी प्रोफेशनल लाइफस्टाइल बॅकग्राउंड निवडू शकता.',
          'gu': 'અહીં તમે તમારા ઉત્પાદન માટે પ્રોફેશનલ લાઇફસ્ટાઇલ બેકગ્રાઉન્ડ પસંદ કરી શકો છો.',
          'en': 'Choose a professional lifestyle scene background for your product here.',
        }, 'Choose a professional lifestyle scene background for your product here.');
        break;
      default:
        _voice.speakMap({
          'hi': 'यहाँ आप क्रॉप, ज़ूम, रोशनी और शार्पनेस को बेहतर बना सकते हैं।',
          'mr': 'येथे तुम्ही क्रॉप, झूम, प्रकाश आणि स्पष्टता अधिक चांगली करू शकता.',
          'gu': 'અહીં તમે ક્રોપ, ઝૂમ, પ્રકાશ અને સ્પષ્ટતા વધુ સારી બનાવી શકો છો.',
          'en': 'Adjust crop, zoom, lighting, and sharpness to highlight product details.',
        }, 'Adjust crop, zoom, lighting, and sharpness to highlight product details.');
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

  _EditorSnapshot _currentSnapshot() => _EditorSnapshot(
        bgMode: _bgMode,
        cropBox: _cropBox == null ? null : Map<String, double>.from(_cropBox!),
        rotationDeg: _rotationDeg,
        brightness: _brightness,
        contrast: _contrast,
        sharpness: _sharpness,
        coverage: _coverage,
        offsetX: _offsetX,
        offsetY: _offsetY,
        dragOffset: _dragOffset,
      );

  void _applySnapshot(_EditorSnapshot snap) {
    _bgMode = snap.bgMode;
    _cropBox = snap.cropBox == null ? null : Map<String, double>.from(snap.cropBox!);
    _rotationDeg = snap.rotationDeg;
    _brightness = snap.brightness;
    _contrast = snap.contrast;
    _sharpness = snap.sharpness;
    _coverage = snap.coverage;
    _offsetX = snap.offsetX;
    _offsetY = snap.offsetY;
    _dragOffset = snap.dragOffset;
  }

  void _pushUndoSnapshot() {
    _undoStack.add(_currentSnapshot());
    if (_undoStack.length > 40) _undoStack.removeAt(0);
    _redoStack.clear();
  }

  void _localUndo() {
    if (_undoStack.isEmpty) {
      if (_slot.historyIndex > 0) _applyEdits(action: 'undo');
      return;
    }
    setState(() {
      _redoStack.add(_currentSnapshot());
      _applySnapshot(_undoStack.removeLast());
    });
  }

  void _localRedo() {
    if (_redoStack.isEmpty) {
      if (_slot.historyIndex < _slot.historyLength - 1) _applyEdits(action: 'redo');
      return;
    }
    setState(() {
      _undoStack.add(_currentSnapshot());
      _applySnapshot(_redoStack.removeLast());
    });
  }

  void _resetMainTransformations() {
    _pushUndoSnapshot();
    setState(() {
      _bgMode = _slot.role == 'main_image' ? 'pure_white' : null;
      _cropBox = null;
      _rotationDeg = 0.0;
      _brightness = 1.0;
      _contrast = 1.0;
      _sharpness = 1.0;
      _coverage = 0.85;
      _offsetX = 0.0;
      _offsetY = 0.0;
      _dragOffset = Offset.zero;
    });
  }

  ColorFilter _brightnessContrastFilter(double brightness, double contrast) {
    final b = (brightness - 1.0) * 128.0;
    final c = contrast;
    final t = 128.0 * (1.0 - c) + b;
    return ColorFilter.matrix(<double>[
      c, 0, 0, 0, t,
      0, c, 0, 0, t,
      0, 0, c, 0, t,
      0, 0, 0, 1, 0,
    ]);
  }

  BoxDecoration _backgroundDecoration(String? mode) {
    switch (mode) {
      case 'soft_grey':
        return const BoxDecoration(color: Color(0xFFF2F3F5));
      case 'warm_off_white':
        return const BoxDecoration(color: Color(0xFFFAF7F2));
      case 'beige':
        return const BoxDecoration(color: Color(0xFFEDE5D8));
      case 'light_studio':
        return const BoxDecoration(color: Color(0xFFF4F6F9));
      case 'neutral_gradient':
        return const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFECE9F2), Color(0xFFDCD8E6)],
          ),
        );
      case 'clean_studio':
        return const BoxDecoration(color: Color(0xFFEBE4DB));
      case 'pure_white':
      default:
        return const BoxDecoration(color: Colors.white);
    }
  }

  Future<Uint8List?> _captureLiveCanvasPng() async {
    final boundary = _canvasBoundaryKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) return null;
    final image = await boundary.toImage(pixelRatio: 3.0);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    return byteData?.buffer.asUint8List();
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
        rotationDeg: action == 'process' ? _rotationDeg.round() : null,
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
          _rotationDeg = 0.0;
          _brightness = 1.0;
          _contrast = 1.0;
          _sharpness = 1.0;
          _offsetX = 0.0;
          _offsetY = 0.0;
          _undoStack.clear();
          _redoStack.clear();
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
    _syncFactsFromControllers();
    setState(() {
      _busy = true;
      _errorMsg = null;
    });
    try {
      // Export the exact live-preview composition for Main Image, Dimensions, Free Gifts Collage, and Interactive Lifestyle Studio
      final shouldCaptureLive = !_showBefore &&
          ((_interactiveStudioMode && _selectedStudioBg != null) ||
              ((_slot.role == 'main_image' ||
                      _slot.role == 'dimensions' ||
                      _slot.role == 'package_contents') &&
                  !_interactiveStudioMode));
      if (shouldCaptureLive) {
        setState(() => _capturingFinal = true);
        await WidgetsBinding.instance.endOfFrame;
        final pngBytes = await _captureLiveCanvasPng();
        if (mounted) setState(() => _capturingFinal = false);
        if (pngBytes != null && pngBytes.isNotEmpty) {
          await _service.saveRenderedSlotImage(
            projectId: widget.project.id,
            slotId: _slot.id,
            pngBytes: pngBytes,
            verifiedFacts: _facts.isNotEmpty ? _facts : null,
            dimensionStyle: _slot.role == 'dimensions' ? _dimStyle.toBackendStyle() : null,
            giftCollageState: _slot.role == 'package_contents' ? _buildGiftCollagePayload() : null,
          );
        }
      }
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
    final bool isMainLive = _slot.role == 'main_image';
    // Strict layer separation:
    // - Dimensions ALWAYS uses the clean background-removed cutoutUrl (NEVER processedUrl, which contains baked arrows/labels).
    // - Main image live editor uses cutoutUrl (or originalUrl when bgMode == 'original'), NEVER processedUrl.
    final rawUrl = _showBefore
        ? _slot.originalUrl
        : (isDimensions
            ? _slot.cutoutUrl
            : (isMainLive
                ? (_bgMode == 'original'
                    ? _slot.originalUrl
                    : (_slot.cutoutUrl ?? _slot.originalUrl))
                : (_slot.processedUrl ?? _slot.originalUrl)));
    final imgUrl = _service.resolveUrl(rawUrl);
    if (isDimensions && imgUrl.isNotEmpty) {
      _resolveCutoutAspectRatio(imgUrl);
    }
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
            onPressed: _busy || (_undoStack.isEmpty && _slot.historyIndex <= 0)
                ? null
                : _localUndo,
            icon: const Icon(Icons.undo_rounded),
          ),
          IconButton(
            tooltip: 'Redo',
            onPressed: _busy || (_redoStack.isEmpty && _slot.historyIndex >= _slot.historyLength - 1)
                ? null
                : _localRedo,
            icon: const Icon(Icons.redo_rounded),
          ),
          IconButton(
            tooltip: isHi ? 'रीसेट करें' : 'Reset',
            onPressed: _busy
                ? null
                : () {
                    if (isMainLive) {
                      _resetMainTransformations();
                    } else {
                      _applyEdits(action: 'restore_original');
                    }
                  },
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
                              RepaintBoundary(
                                key: _canvasBoundaryKey,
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
                                                      key: ValueKey('studio_${cutoutImgUrl}_${_slot.cacheVersion}_$_renderTick'),
                                                      fit: BoxFit.contain,
                                                    ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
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
                  else if (isMainLive && !_showBefore)
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final side = math.min(constraints.maxWidth, constraints.maxHeight);
                        _lastCanvasSize = Size(side, side);
                        final cropScale = _cropBox == null
                            ? 1.0
                            : (1.0 / (_cropBox!['w'] ?? 1.0).clamp(0.4, 1.0));
                        final effectiveScale = (_coverage / 0.85) * cropScale;
                        return Center(
                          child: RepaintBoundary(
                            key: _canvasBoundaryKey,
                            child: Container(
                              width: side,
                              height: side,
                              decoration: _backgroundDecoration(_bgMode),
                              child: ClipRect(
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onScaleStart: (_) {
                                    _pushUndoSnapshot();
                                    _gestureBaseCoverage = _coverage;
                                    _gestureBaseRotationDeg = _rotationDeg;
                                  },
                                  onScaleUpdate: (details) {
                                    setState(() {
                                      final maxDx = side * 0.52;
                                      final maxDy = side * 0.52;
                                      _dragOffset = Offset(
                                        (_dragOffset.dx + details.focalPointDelta.dx).clamp(-maxDx, maxDx),
                                        (_dragOffset.dy + details.focalPointDelta.dy).clamp(-maxDy, maxDy),
                                      );
                                      _offsetX = (_dragOffset.dx / side).clamp(-0.5, 0.5);
                                      _offsetY = (_dragOffset.dy / side).clamp(-0.5, 0.5);
                                      if (details.scale != 1.0) {
                                        _coverage = (_gestureBaseCoverage * details.scale).clamp(0.35, 1.80);
                                      }
                                      if (details.rotation != 0.0) {
                                        final deg = _gestureBaseRotationDeg + (details.rotation * 180 / math.pi);
                                        _rotationDeg = deg.clamp(-180.0, 180.0);
                                      }
                                    });
                                  },
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      Center(
                                        child: Transform.translate(
                                          offset: _dragOffset,
                                          child: Transform.rotate(
                                            angle: _rotationDeg * math.pi / 180.0,
                                            alignment: Alignment.center,
                                            child: Transform.scale(
                                              scale: effectiveScale,
                                              alignment: Alignment.center,
                                              child: ColorFiltered(
                                                colorFilter: _brightnessContrastFilter(_brightness, _contrast),
                                                child: Padding(
                                                  padding: const EdgeInsets.all(18),
                                                  child: imgUrl.isEmpty
                                                      ? const Icon(Icons.image_outlined, size: 64)
                                                      : Image.network(
                                                          _cacheBustUrl(imgUrl),
                                                          key: ValueKey('main_live_${imgUrl}_${_slot.cacheVersion}_$_renderTick'),
                                                          fit: BoxFit.contain,
                                                          loadingBuilder: (_, child, progress) {
                                                            if (progress == null) return child;
                                                            return const Center(
                                                              child: CircularProgressIndicator(color: AppColors.brown),
                                                            );
                                                          },
                                                          errorBuilder: (_, err, __) => const Icon(
                                                            Icons.broken_image_outlined,
                                                            size: 48,
                                                            color: Colors.redAccent,
                                                          ),
                                                        ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      Positioned(
                                        bottom: 8,
                                        right: 10,
                                        child: IgnorePointer(
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                            decoration: BoxDecoration(
                                              color: Colors.black.withValues(alpha: 0.58),
                                              borderRadius: BorderRadius.circular(10),
                                            ),
                                            child: Text(
                                              '${_rotationDeg.round()}° · ${(_coverage * 100).round()}%',
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    )
                  else if (_slot.role == 'package_contents' && !_showBefore)
                    _buildGiftCollagePreview(isHi)
                  else
                    Center(
                      child: InteractiveViewer(
                        minScale: 0.8,
                        maxScale: 4.5,
                        child: RepaintBoundary(
                          key: isDimensions && !_showBefore ? _canvasBoundaryKey : null,
                          child: AspectRatio(
                            aspectRatio: 1,
                            child: Container(
                              color: Colors.white,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  Padding(
                                    padding: isDimensions
                                        ? const EdgeInsets.fromLTRB(36, 64, 110, 64)
                                        : const EdgeInsets.all(14),
                                    child: imgUrl.isEmpty
                                        ? const Icon(Icons.image_outlined, size: 64)
                                        : Image.network(
                                            _cacheBustUrl(imgUrl),
                                            key: ValueKey('${imgUrl}_${_slot.cacheVersion}_$_renderTick'),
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
                                        painter: DimensionsOverlayPainter(
                                          state: _dimStyle,
                                          productAspectRatio: _cutoutAspectRatio,
                                          productInsets: const EdgeInsets.fromLTRB(36, 64, 110, 64),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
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
                        _tr({
                          'hi': 'कन्फर्म और मंजूर करें',
                          'mr': 'निश्चित करा आणि मंजूर करा',
                          'gu': 'કન્ફર્મ અને મંજૂર કરો',
                          'en': 'Confirm & Approve',
                        }),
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

  Widget _buildGiftCollagePreview(bool isHi) {
    final bgColor = _parseColorHex(_includedBgHex, Colors.white);
    final heading = _collageHeading.trim().isEmpty ? "WHAT'S INCLUDED" : _collageHeading.trim().toUpperCase();
    final cols = _includedItems.length <= 1
        ? 1
        : (_includedItems.length <= 4 ? 2 : 3);
    final rows = (_includedItems.length / cols).ceil().clamp(1, 6);

    return LayoutBuilder(
      builder: (context, constraints) {
        final side = math.min(constraints.maxWidth, constraints.maxHeight);
        return Center(
          child: RepaintBoundary(
            key: _canvasBoundaryKey,
            child: Container(
              width: side,
              height: side,
              color: bgColor,
              padding: EdgeInsets.all(_collageSpacing.clamp(6.0, 24.0)),
              child: Column(
                children: [
                  Text(
                    heading,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.2,
                      color: Color(0xFF1A1A1A),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(height: 1.5, width: side * 0.45, color: const Color(0xFFE0E0E0)),
                  SizedBox(height: _collageSpacing * 0.6),
                  Expanded(
                    child: GridView.builder(
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: cols,
                        crossAxisSpacing: _collageSpacing,
                        mainAxisSpacing: _collageSpacing,
                        childAspectRatio: (side / cols) / ((side - 54) / rows),
                      ),
                      itemCount: _includedItems.length,
                      itemBuilder: (context, idx) {
                        final item = _includedItems[idx];
                        final isSel = idx == _selectedAccessoryIdx;
                        final resolved = _service.resolveUrl(item.remoteUrl);
                        return GestureDetector(
                          onTap: () => setState(() => _selectedAccessoryIdx = idx),
                          onScaleStart: (_) {
                            setState(() => _selectedAccessoryIdx = idx);
                            _giftGestureBaseScale = item.scale;
                            _giftGestureBaseRot = item.rotationDeg;
                          },
                          onScaleUpdate: (details) {
                            setState(() {
                              item.offsetX = (item.offsetX + details.focalPointDelta.dx / side).clamp(-0.4, 0.4);
                              item.offsetY = (item.offsetY + details.focalPointDelta.dy / side).clamp(-0.4, 0.4);
                              if (details.scale != 1.0) {
                                item.scale = (_giftGestureBaseScale * details.scale).clamp(0.4, 2.0);
                              }
                              if (details.rotation != 0.0) {
                                item.rotationDeg =
                                    (_giftGestureBaseRot + details.rotation * 180 / math.pi).clamp(-180.0, 180.0);
                              }
                            });
                          },
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(10),
                              border: (isSel && !_capturingFinal)
                                  ? Border.all(color: AppColors.brown.withValues(alpha: 0.45), width: 1.2)
                                  : null,
                            ),
                            child: Center(
                              child: Transform.translate(
                                offset: Offset(item.offsetX * side, item.offsetY * side),
                                child: Transform.rotate(
                                  angle: item.rotationDeg * math.pi / 180.0,
                                  child: Transform.scale(
                                    scale: item.scale,
                                    child: Container(
                                      decoration: BoxDecoration(
                                        boxShadow: [
                                          if (resolved.isNotEmpty || item.localPath != null)
                                            BoxShadow(
                                              color: Colors.black.withValues(alpha: 0.08),
                                              blurRadius: 10,
                                              offset: const Offset(0, 4),
                                            ),
                                        ],
                                      ),
                                      child: item.isUploading
                                          ? const CircularProgressIndicator(strokeWidth: 2)
                                          : resolved.isNotEmpty
                                              ? Image.network(resolved, fit: BoxFit.contain)
                                              : item.localPath != null
                                                  ? Image.file(File(item.localPath!), fit: BoxFit.contain)
                                                  : Column(
                                                      mainAxisSize: MainAxisSize.min,
                                                      children: [
                                                        const Icon(Icons.card_giftcard_rounded,
                                                            size: 28, color: Color(0xFF9CA3AF)),
                                                        const SizedBox(height: 2),
                                                        Text(
                                                          'Gift ${idx + 1}',
                                                          style: const TextStyle(
                                                            fontSize: 10.5,
                                                            color: Color(0xFF6B7280),
                                                            fontWeight: FontWeight.w600,
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  String _cacheBustUrl(String url) {
    final sep = url.contains('?') ? '&' : '?';
    return '$url${sep}v=${_slot.cacheVersion}_$_renderTick';
  }

  Widget _buildRoleSpecificEditor(bool isHi) {
    switch (_slot.role) {
      case 'main_image':
        return _buildMainImageEditor(isHi);
      case 'package_contents':
        return FreeGiftsEditorPanel(
          items: _includedItems,
          detailBlocks: _giftDetailBlocks,
          collageHeading: _collageHeading,
          collageSpacing: _collageSpacing,
          layout: _includedLayout,
          selectedIndex: _selectedAccessoryIdx,
          bgHex: _includedBgHex,
          isHi: isHi,
          busy: _busy,
          onGiftCountChanged: _setGiftCount,
          onHeadingChanged: (v) => setState(() => _collageHeading = v),
          onSpacingChanged: (v) => setState(() => _collageSpacing = v),
          onLayoutChanged: (v) => setState(() => _includedLayout = v),
          onSelectedIndexChanged: (i) => setState(() => _selectedAccessoryIdx = i),
          onBgHexChanged: (c) => setState(() => _includedBgHex = c),
          onPickImage: _pickAccessoryPhoto,
          onRemoveItem: (i) => setState(() {
            _includedItems.removeAt(i);
            if (_selectedAccessoryIdx >= _includedItems.length) {
              _selectedAccessoryIdx = (_includedItems.length - 1).clamp(0, 999);
            }
          }),
          onAddDetailBlock: () => setState(() {
            _giftDetailBlocks.add(GiftDetailBlock(
              id: 'blk_${DateTime.now().microsecondsSinceEpoch}',
            ));
          }),
          onRemoveDetailBlock: (idx) => setState(() {
            if (_giftDetailBlocks.length > 1) _giftDetailBlocks.removeAt(idx);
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
        Row(
          children: [
            Expanded(
              child: Text(
                isHi ? 'पोजीशन, क्रॉप और घुमाव' : 'Position, Crop & Rotation',
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: AppColors.charcoal),
              ),
            ),
            TextButton.icon(
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                foregroundColor: AppColors.brown,
              ),
              onPressed: _resetMainTransformations,
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: Text(isHi ? 'रीसेट' : 'Reset', style: const TextStyle(fontSize: 12)),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            _cropChip(isHi ? 'पूरा' : 'Full', null, liveOnly: true),
            _cropChip('Center 85%', {'x': 0.075, 'y': 0.075, 'w': 0.85, 'h': 0.85}, liveOnly: true),
            _cropChip('Center 70%', {'x': 0.15, 'y': 0.15, 'w': 0.70, 'h': 0.70}, liveOnly: true),
          ],
        ),
        const SizedBox(height: 10),
        // Precise rotation controls (-1° / +1°, fine slider -180°..180°, angle badge, reset)
        Row(
          children: [
            Text(
              isHi ? 'रोटेशन:' : 'Rotation:',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AppColors.brown.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '${_rotationDeg.round()}°',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.brown),
              ),
            ),
            const Spacer(),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(44, 32),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                visualDensity: VisualDensity.compact,
              ),
              onPressed: () {
                _pushUndoSnapshot();
                setState(() => _rotationDeg = (_rotationDeg - 1.0).clamp(-180.0, 180.0));
              },
              child: const Text('-1°', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            ),
            const SizedBox(width: 6),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(44, 32),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                visualDensity: VisualDensity.compact,
              ),
              onPressed: () {
                _pushUndoSnapshot();
                setState(() => _rotationDeg = (_rotationDeg + 1.0).clamp(-180.0, 180.0));
              },
              child: const Text('+1°', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            ),
            const SizedBox(width: 6),
            TextButton(
              style: TextButton.styleFrom(
                minimumSize: const Size(36, 32),
                padding: const EdgeInsets.symmetric(horizontal: 6),
                visualDensity: VisualDensity.compact,
              ),
              onPressed: _rotationDeg == 0
                  ? null
                  : () {
                      _pushUndoSnapshot();
                      setState(() => _rotationDeg = 0.0);
                    },
              child: const Text('0°', style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
        Slider(
          value: _rotationDeg.clamp(-180.0, 180.0),
          min: -180.0,
          max: 180.0,
          divisions: 360,
          activeColor: AppColors.brown,
          onChangeStart: (_) => _pushUndoSnapshot(),
          onChanged: (v) => setState(() => _rotationDeg = v),
        ),
        _slider(
          isHi ? 'प्रोडक्ट साइज़' : 'Product Size',
          _coverage,
          0.35,
          1.80,
          (v) => setState(() => _coverage = v),
          applyOnEnd: false,
          onChangeStart: (_) => _pushUndoSnapshot(),
        ),
        _slider(
          isHi ? 'रोशनी (Brightness)' : 'Brightness',
          _brightness,
          0.5,
          1.5,
          (v) => setState(() => _brightness = v),
          applyOnEnd: false,
          onChangeStart: (_) => _pushUndoSnapshot(),
        ),
        _slider(
          isHi ? 'कंट्रास्ट (Contrast)' : 'Contrast',
          _contrast,
          0.5,
          1.6,
          (v) => setState(() => _contrast = v),
          applyOnEnd: false,
          onChangeStart: (_) => _pushUndoSnapshot(),
        ),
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
                  labelText: _tr({
                    'hi': 'चौड़ाई (W)',
                    'mr': 'रुंदी (W)',
                    'gu': 'પહોળાઈ (W)',
                    'en': 'Width',
                  }),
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
                  labelText: _tr({
                    'hi': 'ऊंचाई (H)',
                    'mr': 'उंची (H)',
                    'gu': 'ઊંચાઈ (H)',
                    'en': 'Height',
                  }),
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
                  labelText: _tr({
                    'hi': 'लंबाई (L)',
                    'mr': 'लांबी (L)',
                    'gu': 'લંબાઈ (L)',
                    'en': 'Length',
                  }),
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
        _slider(
            _tr({
              'hi': 'तीर की मोटाई',
              'mr': 'बाणाची जाडी',
              'gu': 'તીરની જાડાઈ',
              'en': 'Arrow Thickness',
            }),
            _dimStyle.arrowThickness,
            2.0,
            8.0,
            (v) => setState(() => _dimStyle.arrowThickness = v),
            applyOnEnd: false),
        _slider(
            _tr({
              'hi': 'तीर की लंबाई',
              'mr': 'बाणाची लांबी',
              'gu': 'તીરની લંબાઈ',
              'en': 'Arrow Length',
            }),
            _dimStyle.arrowLength.clamp(0.5, 1.15),
            0.5,
            1.15,
            (v) => setState(() => _dimStyle.arrowLength = v),
            applyOnEnd: false),
        _slider(
            _tr({
              'hi': 'लिखाई का आकार',
              'mr': 'मजकुराचा आकार',
              'gu': 'લખાણનું કદ',
              'en': 'Font Size',
            }),
            _dimStyle.fontSize,
            14.0,
            38.0,
            (v) => setState(() => _dimStyle.fontSize = v),
            applyOnEnd: false),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            _styleChip(
                _tr({'hi': 'बाहर', 'mr': 'बाहेर', 'gu': 'બહાર', 'en': 'Outside'}),
                _dimStyle.arrowPosition == 'outside',
                () => setState(() => _dimStyle.arrowPosition = 'outside')),
            _styleChip(
                _tr({'hi': 'कॉम्पैक्ट', 'mr': 'कॉम्पॅक्ट', 'gu': 'કોમ્પેક્ટ', 'en': 'Compact'}),
                _dimStyle.arrowPosition == 'compact',
                () => setState(() => _dimStyle.arrowPosition = 'compact')),
            _styleChip(
                _tr({'hi': 'अंदर', 'mr': 'आत', 'gu': 'અંદર', 'en': 'Inside'}),
                _dimStyle.arrowPosition == 'inside',
                () => setState(() => _dimStyle.arrowPosition = 'inside')),
            _styleChip(
                _tr({'hi': 'लेबल बीच में', 'mr': 'लेबल मध्यभागी', 'gu': 'લેબલ વચ્ચે', 'en': 'Label Center'}),
                _dimStyle.labelPosition == 'center',
                () => setState(() => _dimStyle.labelPosition = 'center')),
            _styleChip(
                _tr({'hi': 'लेबल ऊपर', 'mr': 'लेबल वर', 'gu': 'લેબલ ઉપર', 'en': 'Label Above'}),
                _dimStyle.labelPosition == 'above',
                () => setState(() => _dimStyle.labelPosition = 'above')),
            _styleChip(
                _tr({'hi': 'बोल्ड', 'mr': 'ठळक', 'gu': 'બોલ્ડ', 'en': 'Bold'}),
                _dimStyle.fontWeight == FontWeight.w700, () {
              setState(() {
                _dimStyle.fontWeight = _dimStyle.fontWeight == FontWeight.w700
                    ? FontWeight.w500
                    : FontWeight.w700;
              });
            }),
            _styleChip(
                _tr({'hi': 'लेबल बैकग्राउंड', 'mr': 'लेबल बॅकग्राउंड', 'gu': 'લેબલ બેકગ્રાઉન્ડ', 'en': 'Label BG'}),
                _dimStyle.showLabelBg,
                () => setState(() => _dimStyle.showLabelBg = !_dimStyle.showLabelBg)),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Text(
                _tr({'hi': 'तीर:', 'mr': 'बाण:', 'gu': 'તીર:', 'en': 'Arrow:'}),
                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
            const SizedBox(width: 6),
            ...arrowColors.map((c) => _colorDot(c, _dimStyle.arrowColor == c,
                () => setState(() => _dimStyle.arrowColor = c))),
            const SizedBox(width: 12),
            Text(
                _tr({'hi': 'टेक्स्ट:', 'mr': 'मजकूर:', 'gu': 'લખાણ:', 'en': 'Text:'}),
                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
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
          label: Text(_tr({
            'hi': 'नाप ग्राफ़िक अपडेट करें',
            'mr': 'माप ग्राफिक अपडेट करा',
            'gu': 'માપ ગ્રાફિક અપડેટ કરો',
            'en': 'Generate Measurement Graphic',
          })),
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
              if (_slot.role == 'main_image') {
                _pushUndoSnapshot();
                setState(() => _bgMode = mode);
              } else {
                setState(() => _bgMode = mode);
                _applyEdits(action: 'process');
              }
            },
    );
  }

  Widget _bgThumbCard(String mode, String label, Color color) {
    final sel = _bgMode == mode;
    return GestureDetector(
      onTap: _busy
          ? null
          : () {
              if (_slot.role == 'main_image') {
                _pushUndoSnapshot();
                setState(() => _bgMode = mode);
              } else {
                setState(() => _bgMode = mode);
                _applyEdits(action: 'process');
              }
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

  Widget _cropChip(String label, Map<String, double>? box, {bool liveOnly = false}) {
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
              if (liveOnly) {
                _pushUndoSnapshot();
                setState(() => _cropBox = box);
              } else {
                setState(() => _cropBox = box);
                _applyEdits(action: 'process');
              }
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
    ValueChanged<double>? onChangeStart,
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
            onChangeStart: onChangeStart,
            onChanged: onChanged,
            onChangeEnd: applyOnEnd ? (_) => _applyEdits(action: 'process') : null,
          ),
        ),
      ],
    );
  }
}

class _EditorSnapshot {
  final String? bgMode;
  final Map<String, double>? cropBox;
  final double rotationDeg;
  final double brightness;
  final double contrast;
  final double sharpness;
  final double coverage;
  final double offsetX;
  final double offsetY;
  final Offset dragOffset;

  const _EditorSnapshot({
    required this.bgMode,
    required this.cropBox,
    required this.rotationDeg,
    required this.brightness,
    required this.contrast,
    required this.sharpness,
    required this.coverage,
    required this.offsetX,
    required this.offsetY,
    required this.dragOffset,
  });
}
