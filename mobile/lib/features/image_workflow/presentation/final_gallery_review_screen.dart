import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/localization/language_provider.dart';
import '../../../core/widgets/voice_mute_button.dart';
import '../models/image_workflow_models.dart';
import '../services/image_workflow_service.dart';
import '../services/workflow_error_mapper.dart';
import '../services/workflow_voice_service.dart';
import 'full_screen_image_preview.dart';
import 'guided_capture_screen.dart';
import 'workflow_slot_editor_screen.dart';

class FinalGalleryReviewScreen extends StatefulWidget {
  final WorkflowProject initialProject;
  final Map<String, dynamic> verifiedFacts;

  const FinalGalleryReviewScreen({
    super.key,
    required this.initialProject,
    required this.verifiedFacts,
  });

  @override
  State<FinalGalleryReviewScreen> createState() => _FinalGalleryReviewScreenState();
}

class _FinalGalleryReviewScreenState extends State<FinalGalleryReviewScreen> {
  final _service = ImageWorkflowService();
  final _voice = WorkflowVoiceService();
  final _picker = ImagePicker();

  bool get _isUiHindi =>
      (LanguageProvider.maybeOf(context)?.langCode ?? 'en') == 'hi';

  late WorkflowProject _project;
  late Map<String, dynamic> _facts;
  bool _busy = false;
  final Set<String> _ignoredIssueIds = {};

  @override
  void initState() {
    super.initState();
    _project = widget.initialProject;
    _facts = Map<String, dynamic>.from(widget.verifiedFacts);
    _voice.speakMap({
      'hi': 'यहाँ आपकी सभी फोटो एक साथ दिख रही हैं। आप नाम बदल सकते हैं, क्रम बदल सकते हैं, या कन्फर्म करके आगे बढ़ सकते हैं।',
      'mr': 'येथे तुमचे सर्व फोटो एकत्र दिसत आहेत. तुम्ही नाव बदलू शकता, क्रम बदलू शकता किंवा निश्चित करून पुढे जाऊ शकता.',
      'gu': 'અહીં તમારા બધા ફોટા એકસાથે દેખાય છે. તમે નામ બદલી શકો છો, ક્રમ બદલી શકો છો અથવા કન્ફર્મ કરીને આગળ વધી શકો છો.',
      'en': 'Here are all your product photos together. You can rename, reorder, preview, or confirm all images.',
    }, 'Here are all your product photos together. You can rename, reorder, preview, or confirm all images.');
  }

  List<WorkflowSlot> get _filledSlots =>
      _project.slots.where((s) => s.originalUrl != null || s.processedUrl != null).toList();

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _openPreview(WorkflowSlot slot) async {
    final action = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => FullScreenImagePreview(slot: slot, isHi: _isUiHindi),
      ),
    );
    if (!mounted) return;
    if (action == 'edit') {
      await _openEditor(slot);
    } else if (action == 'retake') {
      await _replaceSlot(slot);
    } else if (action == 'use' && slot.status != 'approved') {
      await _approveSingle(slot);
    }
  }

  Future<void> _approveSingle(WorkflowSlot slot) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final updated = await _service.approveSlot(_project.id, slot.id);
      if (mounted) {
        setState(() {
          _project = updated;
          _busy = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        _toast(WorkflowErrorMapper.format(e, isHi: _isUiHindi));
      }
    }
  }

  Future<void> _openEditor(WorkflowSlot slot) async {
    final res = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(
        builder: (_) => WorkflowSlotEditorScreen(
          project: _project,
          slot: slot,
          verifiedFacts: _facts,
        ),
      ),
    );
    if (!mounted) return;
    if (res != null && res['facts'] is Map) {
      _facts = Map<String, dynamic>.from(res['facts'] as Map);
    }
    if (res != null && res['status'] == 'retake') {
      await _replaceSlot(slot);
      return;
    }
    try {
      final refreshed = await _service.getProject(_project.id);
      if (mounted) setState(() => _project = refreshed);
    } catch (_) {}
  }

  Future<void> _replaceSlot(WorkflowSlot slot) async {
    final isHi = _isUiHindi;
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: Text(isHi ? 'कैमरा से नई फोटो लें' : 'Take New Photo'),
              onTap: () => Navigator.pop(ctx, 'camera'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(isHi ? 'गैलरी से चुनें' : 'Pick from Gallery'),
              onTap: () => Navigator.pop(ctx, 'gallery'),
            ),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;

    if (choice == 'camera') {
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => GuidedCaptureScreen(project: _project, slot: slot)),
      );
      final refreshed = await _service.getProject(_project.id);
      if (mounted) setState(() => _project = refreshed);
    } else {
      final picked = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 95);
      if (picked == null || !mounted) return;
      setState(() => _busy = true);
      try {
        final updated = await _service.uploadSlotPhoto(
          projectId: _project.id,
          slotId: slot.id,
          filePath: picked.path,
        );
        if (mounted) {
          setState(() {
            _project = updated;
            _busy = false;
          });
        }
      } catch (e) {
        if (mounted) {
          setState(() => _busy = false);
          _toast(WorkflowErrorMapper.format(e, isHi: isHi));
        }
      }
    }
  }

  Future<void> _renameAndChangeType(WorkflowSlot slot) async {
    final isHi = _isUiHindi;
    final nameCtrl = TextEditingController(text: slot.title);
    String selectedRole = slot.role;

    const roles = [
      ('main_image', 'Main Product Image'),
      ('front_view', 'Front View'),
      ('back_view', 'Back View'),
      ('side_view', 'Side View'),
      ('package_contents', "What's Included / Free Gifts"),
      ('dimensions', 'Dimensions'),
      ('lifestyle', 'Lifestyle Scene'),
      ('product_details', 'Texture / Detail'),
    ];

    final res = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text(isHi ? 'फोटो का नाम और प्रकार बदलें' : 'Rename & Image Type'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: InputDecoration(
                  labelText: isHi ? 'फोटो का नाम' : 'Image Name',
                  border: const OutlineInputBorder(),
                ),
              ),
              if (slot.suggestedTitle != null && slot.suggestedTitle!.isNotEmpty)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => setS(() => nameCtrl.text = slot.suggestedTitle!),
                    child: Text(isHi ? 'सुझाया नाम वापस लाएं' : 'Restore Suggested'),
                  ),
                ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: roles.any((r) => r.$1 == selectedRole) ? selectedRole : 'product_details',
                decoration: InputDecoration(
                  labelText: isHi ? 'फोटो का प्रकार' : 'Image Type',
                  border: const OutlineInputBorder(),
                ),
                items: roles.map((r) => DropdownMenuItem(value: r.$1, child: Text(r.$2))).toList(),
                onChanged: (v) => setS(() => selectedRole = v ?? selectedRole),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(isHi ? 'रद्द करें' : 'Cancel')),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, {'title': nameCtrl.text.trim(), 'role': selectedRole}),
              child: Text(isHi ? 'सेव करें' : 'Save'),
            ),
          ],
        ),
      ),
    );
    nameCtrl.dispose();
    if (res == null || !mounted) return;

    setState(() => _busy = true);
    try {
      final updated = await _service.updateSlotMeta(
        projectId: _project.id,
        slotId: slot.id,
        title: (res['title'] as String?)?.isNotEmpty == true ? res['title'] as String : null,
        role: res['role'] as String?,
      );
      if (mounted) {
        setState(() {
          _project = updated;
          _busy = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        _toast(WorkflowErrorMapper.format(e, isHi: isHi));
      }
    }
  }

  Future<void> _moveSlot(int idx, int delta) async {
    final slots = List<WorkflowSlot>.from(_project.slots);
    final newIdx = idx + delta;
    if (newIdx < 0 || newIdx >= slots.length || _busy) return;
    final moved = slots.removeAt(idx);
    slots.insert(newIdx, moved);
    setState(() => _busy = true);
    try {
      final updated = await _service.reorderSlots(_project.id, slots.map((s) => s.id).toList());
      if (mounted) {
        setState(() {
          _project = updated;
          _busy = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        _toast(WorkflowErrorMapper.format(e, isHi: _isUiHindi));
      }
    }
  }

  Future<void> _deleteSlot(WorkflowSlot slot) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final updated = await _service.deleteSlot(_project.id, slot.id);
      if (mounted) {
        setState(() {
          _project = updated;
          _busy = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        _toast(WorkflowErrorMapper.format(e, isHi: _isUiHindi));
      }
    }
  }

  Future<void> _onConfirmAll() async {
    if (_busy) return;
    final isHi = _isUiHindi;
    setState(() => _busy = true);

    try {
      final review = await _service.fetchAiReview(_project.id);
      if (!mounted) return;
      setState(() => _busy = false);

      final activeIssues = review.issues.where((i) => !_ignoredIssueIds.contains(i.id)).toList();
      if (activeIssues.isNotEmpty) {
        _voice.speak(review.summaryHi, review.summaryEn);
        final sheetResult = await _showAiReviewSheet(review, activeIssues);
        if (!mounted || sheetResult == null) return;
        final action = sheetResult['action'] as String?;
        if (action == 'edit') {
          final slotId = (sheetResult['slot_id'] ?? '').toString();
          final target = _project.slots.where((s) => s.id == slotId).firstOrNull ??
              _project.slots.where((s) => s.role == slotId).firstOrNull ??
              _filledSlots.firstOrNull;
          if (target != null) {
            await _openEditor(target);
          }
          return;
        }
        if (action == 'ignore') {
          final issueId = (sheetResult['issue_id'] ?? '').toString();
          if (issueId.isNotEmpty) {
            setState(() => _ignoredIssueIds.add(issueId));
          }
          await _onConfirmAll();
          return;
        }
        if (action != 'continue') return;
        await _finalizeAndComplete(forceContinue: true);
        return;
      }

      await _finalizeAndComplete();
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _toast(WorkflowErrorMapper.format(e, isHi: isHi));
    }
  }

  Future<Map<String, dynamic>?> _showAiReviewSheet(AIQualityReview review, List<AIQualityIssue> activeIssues) {
    final isHi = _isUiHindi;
    return showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.72,
          maxChildSize: 0.92,
          builder: (_, ctrl) => Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                child: Row(
                  children: [
                    const Icon(Icons.auto_awesome, color: AppColors.brown),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        isHi ? 'AI फोटो गुणवत्ता जांच' : 'AI Quality Review',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                      ),
                    ),
                    IconButton(
                      tooltip: isHi ? 'दोबारा सुनें' : 'Hear Again',
                      icon: const Icon(Icons.volume_up_rounded, color: AppColors.brown),
                      onPressed: () => _voice.speak(review.summaryHi, review.summaryEn),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  isHi ? review.summaryHi : review.summaryEn,
                  style: const TextStyle(fontSize: 13, color: AppColors.charcoal),
                ),
              ),
              const Divider(height: 18),
              Expanded(
                child: ListView.builder(
                  controller: ctrl,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  itemCount: activeIssues.length,
                  itemBuilder: (_, i) {
                    final iss = activeIssues[i];
                    final thumb = _service.resolveUrl(iss.imageUrl);
                    final sevColor = iss.severity == 'critical'
                        ? Colors.red
                        : (iss.severity == 'warning' ? Colors.orange.shade800 : Colors.blueGrey);
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                if (thumb.isNotEmpty)
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(6),
                                    child: Image.network(thumb, width: 48, height: 48, fit: BoxFit.cover),
                                  ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: sevColor.withValues(alpha: 0.12),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          iss.severity.toUpperCase(),
                                          style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: sevColor),
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        isHi ? iss.problemHi : iss.problemEn,
                                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.volume_up_outlined, size: 18),
                                  onPressed: () => _voice.speak(iss.spokenHi, iss.spokenEn),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              isHi ? iss.recommendationHi : iss.recommendationEn,
                              style: const TextStyle(fontSize: 12, color: Color(0xFF555555)),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              children: [
                                if (iss.fixAction != null)
                                  FilledButton.tonal(
                                    onPressed: () async {
                                      Navigator.pop(ctx, {'action': 'fix'});
                                      await _applySuggestedFix(iss);
                                    },
                                    child: Text(isHi ? (iss.fixLabelHi ?? 'ठीक करें') : (iss.fixLabelEn ?? 'Fix Now')),
                                  ),
                                OutlinedButton(
                                  onPressed: () {
                                    Navigator.pop(ctx, {
                                      'action': 'edit',
                                      'slot_id': iss.slotId,
                                    });
                                  },
                                  child: Text(isHi ? 'खुद सुधारें' : 'Edit Manually'),
                                ),
                                if (iss.severity != 'critical')
                                  TextButton(
                                    onPressed: () {
                                      Navigator.pop(ctx, {
                                        'action': 'ignore',
                                        'issue_id': iss.id,
                                      });
                                    },
                                    child: Text(isHi ? 'अनदेखा करें' : 'Ignore'),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(14),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.oliveGreen,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    onPressed: () => Navigator.pop(ctx, {'action': 'continue'}),
                    child: Text(
                      isHi ? 'फिर भी आगे बढ़ें' : 'Continue Anyway',
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _applySuggestedFix(AIQualityIssue iss) async {
    final slot = _project.slots.where((s) => s.id == iss.slotId).firstOrNull;
    if (slot == null) return;
    if (iss.fixAction == 'retake') {
      await _replaceSlot(slot);
      return;
    }
    if (iss.fixAction == 'edit_manual') {
      await _openEditor(slot);
      return;
    }

    setState(() => _busy = true);
    try {
      String? bgMode;
      double? brightness;
      double? coverage;
      Map<String, dynamic>? dimStyle;
      Map<String, double>? cropBox;

      switch (iss.fixAction) {
        case 'use_white_bg':
          bgMode = 'pure_white';
          break;
        case 'increase_brightness':
          brightness = 1.15;
          break;
        case 'enlarge_product':
          coverage = 0.85;
          break;
        case 'fix_crop':
          cropBox = {'x': 0.0, 'y': 0.0, 'w': 1.0, 'h': 1.0};
          break;
        case 'increase_text_size':
          dimStyle = {'font_size': 32, 'arrow_thickness': 5};
          break;
        case 'increase_arrow_thickness':
          dimStyle = {'arrow_thickness': 6};
          break;
      }

      final updated = await _service.processSlot(
        projectId: _project.id,
        slotId: slot.id,
        backgroundMode: bgMode,
        brightness: brightness,
        coverage: coverage,
        cropBox: cropBox,
        dimensionStyle: dimStyle,
        verifiedFacts: _facts.isNotEmpty ? _facts : null,
      );
      if (!mounted) return;
      setState(() {
        _project = updated;
        _busy = false;
      });
      final fixedSlot = updated.slots.firstWhere((s) => s.id == slot.id, orElse: () => slot);
      await _openPreview(fixedSlot);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _toast(WorkflowErrorMapper.format(e, isHi: _isUiHindi));
    }
  }

  Future<void> _finalizeAndComplete({bool forceContinue = false}) async {
    setState(() => _busy = true);
    try {
      // Auto-approve any filled slot that wasn't explicitly rejected (in parallel for speed)
      final pendingSlots = _filledSlots.where((s) => s.status != 'approved').toList();
      if (pendingSlots.isNotEmpty) {
        final results = await Future.wait(
          pendingSlots.map((s) async {
            try {
              return await _service.approveSlot(_project.id, s.id);
            } catch (_) {
              return null;
            }
          }),
        );
        for (final r in results) {
          if (r != null) _project = r;
        }
      }
      final res = await _service.completeWorkflow(
        _project.id,
        saveAsDraft: false,
        forceContinue: forceContinue,
      );
      final proj = WorkflowProject.fromJson(Map<String, dynamic>.from(res['project'] as Map));
      final urls = proj.slots
          .where((s) => s.processedUrl != null || s.originalUrl != null)
          .map((s) => _service.resolveUrl(s.processedUrl ?? s.originalUrl))
          .where((u) => u.isNotEmpty)
          .toList();
      final names = proj.slots
          .where((s) => s.processedUrl != null || s.originalUrl != null)
          .map((s) => s.title)
          .toList();

      if (!mounted) return;
      Navigator.pop(context, {
        'project': proj,
        'image_urls': urls,
        'image_names': names,
        'dimensions': _facts,
        'marketplace_ready': res['marketplace_ready'] == true,
      });
    } on WorkflowIncompleteException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      if (forceContinue) {
        _toast(e.message(_isUiHindi));
        return;
      }
      final isHi = _isUiHindi;
      final proceed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(isHi ? 'जरूरी फोटो अधूरी हैं' : 'Required Photos Incomplete'),
          content: Text(e.message(isHi)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(isHi ? 'फोटो जोड़ें' : 'Add Photos'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(isHi ? 'फिर भी आगे बढ़ें' : 'Continue Anyway'),
            ),
          ],
        ),
      );
      if (proceed == true && mounted) {
        await _finalizeAndComplete(forceContinue: true);
      } else if (proceed == false && mounted) {
        Navigator.pop(context);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _toast(WorkflowErrorMapper.format(e, isHi: _isUiHindi));
    }
  }

  @override
  Widget build(BuildContext context) {
    final isHi = _isUiHindi;
    final filled = _filledSlots;
    final approvedCount = filled.where((s) => s.status == 'approved').length;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.brown,
        foregroundColor: AppColors.cream,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isHi ? 'सभी फोटो की अंतिम समीक्षा' : 'Final Gallery Preview',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.cream),
            ),
            Text(
              isHi
                  ? '${filled.length} फोटो • $approvedCount तैयार'
                  : '${filled.length} images • $approvedCount approved',
              style: TextStyle(fontSize: 11.5, color: AppColors.cream.withValues(alpha: 0.8)),
            ),
          ],
        ),
        actions: const [VoiceMuteButton(color: AppColors.cream)],
      ),
      body: Stack(
        children: [
          GridView.builder(
            padding: const EdgeInsets.all(12),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 0.72,
            ),
            itemCount: filled.length,
            itemBuilder: (_, idx) {
              final s = filled[idx];
              final fullIdx = _project.slots.indexWhere((x) => x.id == s.id);
              final url = _service.resolveUrl(s.displayUrl);
              return Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: s.status == 'approved' ? AppColors.oliveGreen : AppColors.borderLight,
                    width: s.status == 'approved' ? 1.6 : 1.0,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () => _openPreview(s),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            ClipRRect(
                              borderRadius: const BorderRadius.vertical(top: Radius.circular(11)),
                              child: url.isEmpty
                                  ? const Icon(Icons.image_outlined, size: 42)
                                  : Image.network(
                                      '$url${url.contains('?') ? '&' : '?'}v=${s.cacheVersion}',
                                      key: ValueKey('${url}_${s.cacheVersion}'),
                                      fit: BoxFit.cover,
                                    ),
                            ),
                            Positioned(
                              top: 6,
                              right: 6,
                              child: CircleAvatar(
                                radius: 14,
                                backgroundColor: Colors.black.withValues(alpha: 0.65),
                                child: const Icon(Icons.zoom_in, size: 16, color: Colors.white),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                          ),
                          Text(
                            s.role.replaceAll('_', ' '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 10, color: Color(0xFF666666)),
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              IconButton(
                                tooltip: 'Preview',
                                icon: const Icon(Icons.visibility_outlined, size: 17),
                                onPressed: () => _openPreview(s),
                                visualDensity: VisualDensity.compact,
                              ),
                              IconButton(
                                tooltip: 'Edit',
                                icon: const Icon(Icons.tune_rounded, size: 17),
                                onPressed: () => _openEditor(s),
                                visualDensity: VisualDensity.compact,
                              ),
                              IconButton(
                                tooltip: 'Rename',
                                icon: const Icon(Icons.edit_outlined, size: 17),
                                onPressed: () => _renameAndChangeType(s),
                                visualDensity: VisualDensity.compact,
                              ),
                              PopupMenuButton<String>(
                                icon: const Icon(Icons.more_vert, size: 17),
                                onSelected: (val) {
                                  if (val == 'left') _moveSlot(fullIdx, -1);
                                  if (val == 'right') _moveSlot(fullIdx, 1);
                                  if (val == 'replace') _replaceSlot(s);
                                  if (val == 'delete') _deleteSlot(s);
                                },
                                itemBuilder: (_) => [
                                  PopupMenuItem(value: 'left', child: Text(isHi ? 'पहले लाएं' : 'Move Left')),
                                  PopupMenuItem(value: 'right', child: Text(isHi ? 'आगे भेजें' : 'Move Right')),
                                  PopupMenuItem(value: 'replace', child: Text(isHi ? 'फोटो बदलें' : 'Replace')),
                                  PopupMenuItem(value: 'delete', child: Text(isHi ? 'हटाएं' : 'Delete')),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          if (_busy)
            Container(
              color: Colors.black.withValues(alpha: 0.3),
              child: const Center(child: CircularProgressIndicator(color: AppColors.brown)),
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
          decoration: const BoxDecoration(
            color: AppColors.surface,
            border: Border(top: BorderSide(color: AppColors.borderLight)),
          ),
          child: Row(
            children: [
              OutlinedButton.icon(
                onPressed: _busy ? null : () => Navigator.pop(context, null),
                icon: const Icon(Icons.add_photo_alternate_outlined),
                label: Text(isHi ? 'और फोटो जोड़ें' : 'Add More'),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.oliveGreen,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: _busy || filled.isEmpty ? null : _onConfirmAll,
                  icon: const Icon(Icons.verified_outlined),
                  label: Text(
                    isHi ? 'सभी फोटो कन्फर्म करें' : 'Confirm All Images',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
