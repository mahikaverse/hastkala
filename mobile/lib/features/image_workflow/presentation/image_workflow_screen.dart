import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';

import '../../../app/router.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/guidance/guidance.dart';
import '../../../core/localization/language_provider.dart';
import '../../../core/widgets/dual_language_selector_sheet.dart';
import '../../../core/widgets/voice_mute_button.dart';
import '../models/image_workflow_models.dart';
import '../services/image_workflow_service.dart';
import '../services/workflow_error_mapper.dart';
import '../services/workflow_voice_service.dart';
import 'final_gallery_review_screen.dart';
import 'full_screen_image_preview.dart';
import 'guided_capture_screen.dart';
import 'workflow_slot_editor_screen.dart';

class ImageWorkflowScreen extends StatefulWidget {
  final String? initialProjectId;
  const ImageWorkflowScreen({super.key, this.initialProjectId});

  @override
  State<ImageWorkflowScreen> createState() => _ImageWorkflowScreenState();
}

class _ImageWorkflowScreenState extends State<ImageWorkflowScreen> {
  final _service = ImageWorkflowService();
  final _voice = WorkflowVoiceService();
  final _picker = ImagePicker();
  final _nameCtrl = TextEditingController();

  static const List<Map<String, dynamic>> _categories = [
    {'name': 'Home Decor', 'hi': 'घर की सजावट', 'icon': Icons.chair_outlined},
    {'name': 'Jewellery', 'hi': 'गहने', 'icon': Icons.diamond_outlined},
    {'name': 'Clothing and Textiles', 'hi': 'कपड़े', 'icon': Icons.checkroom_outlined},
    {'name': 'Pottery and Ceramics', 'hi': 'मिट्टी के बर्तन', 'icon': Icons.local_florist_outlined},
    {'name': 'Wooden Crafts', 'hi': 'लकड़ी का सामान', 'icon': Icons.park_outlined},
    {'name': 'Paintings and Artwork', 'hi': 'पेंटिंग', 'icon': Icons.palette_outlined},
    {'name': 'Handmade Accessories', 'hi': 'बैग व अन्य', 'icon': Icons.shopping_bag_outlined},
    {'name': 'Other Handmade Products', 'hi': 'अन्य उत्पाद', 'icon': Icons.category_outlined},
  ];

  String get _langCode =>
      LanguageProvider.maybeOf(context)?.langCode ?? 'en';

  bool get _isUiHindi => _langCode == 'hi';

  String _tr(Map<String, String> m) =>
      m[_langCode] ?? m['en'] ?? m.values.first;

  String _category = 'Home Decor';
  String _marketplace = 'amazon_india';
  List<WorkflowProject> _savedDrafts = [];
  WorkflowProject? _project;
  bool _busy = false;
  bool _listening = false;
  Map<String, dynamic> _dimensions = {};

  @override
  void initState() {
    super.initState();
    _initAll();
  }

  Future<void> _initAll() async {
    await _voice.init();
    if (mounted) setState(() {});
    await _voice.speakWelcome();
    try {
      final drafts = await _service.listProjects();
      if (mounted) setState(() => _savedDrafts = drafts.take(4).toList());
    } catch (_) {}
    if (widget.initialProjectId != null) {
      try {
        final p = await _service.getProject(widget.initialProjectId!);
        if (mounted) setState(() => _project = p);
      } catch (_) {}
    }
  }

  @override
  void dispose() {
    _voice.stop();
    _nameCtrl.dispose();
    super.dispose();
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _startStudio() async {
    setState(() => _busy = true);
    try {
      final proj = await _service.createWorkflow(
        category: _category,
        marketplace: _marketplace,
        productName: _nameCtrl.text.trim(),
        preferredCount: 3, // Flexible starting point; artisan can add unlimited photos
      );
      if (!mounted) return;
      setState(() {
        _project = proj;
        _busy = false;
      });
      await _voice.speakStudioReady();
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _toast(WorkflowErrorMapper.format(e, isHi: _isUiHindi));
    }
  }

  Future<void> _openSlotPreview(WorkflowSlot slot) async {
    final action = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => FullScreenImagePreview(slot: slot, isHi: _isUiHindi),
      ),
    );
    if (!mounted) return;
    if (action == 'edit') {
      await _openSimpleEditor(slot);
    } else if (action == 'retake') {
      await _captureForSlot(slot);
    } else if (action == 'use' && slot.status != 'approved') {
      setState(() => _busy = true);
      try {
        final u = await _service.approveSlot(_project!.id, slot.id);
        if (mounted) {
          setState(() {
            _project = u;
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
  }

  Future<void> _captureForSlot(WorkflowSlot slot) async {
    final proj = _project;
    if (proj == null) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => GuidedCaptureScreen(project: proj, slot: slot)),
    );
    final refreshed = await _service.getProject(proj.id);
    if (!mounted) return;
    setState(() => _project = refreshed);
    final updated = refreshed.slots.firstWhere((s) => s.id == slot.id, orElse: () => slot);
    if (updated.originalUrl != null) {
      await _openSimpleEditor(updated);
    }
  }

  Future<void> _pickMultipleFromGallery() async {
    final proj = _project;
    if (proj == null) return;
    final picked = await _picker.pickMultiImage(
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 85,
    );
    if (picked.isEmpty) return;

    setState(() => _busy = true);
    try {
      final updated = await _service.uploadBatchPhotos(
        projectId: proj.id,
        filePaths: picked.map((e) => e.path).toList(),
        autoProcess: true,
      );
      if (!mounted) return;
      setState(() {
        _project = updated;
        _busy = false;
      });
      await _voice.speakMap({
        'hi': '${picked.length} फोटो जुड़ गई हैं। अब आप इन्हें देख और सुधार सकते हैं।',
        'mr': '${picked.length} फोटो जोडले गेले आहेत. आता तुम्ही ते पाहू आणि सुधारू शकता.',
        'gu': '${picked.length} ફોટા ઉમેરાયા છે. હવે તમે તેમને જોઈ અને સુધારી શકો છો.',
        'en': '${picked.length} photos added. You can now review and enhance each one.',
      }, '${picked.length} photos added. You can now review and enhance each one.');
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _toast(WorkflowErrorMapper.format(e, isHi: _isUiHindi));
    }
  }

  Future<void> _autoEnhanceSlot(WorkflowSlot slot, {String? bgMode}) async {
    final proj = _project;
    if (proj == null) return;
    setState(() => _busy = true);
    try {
      final updated = await _service.processSlot(
        projectId: proj.id,
        slotId: slot.id,
        backgroundMode: bgMode,
        verifiedFacts: _dimensions.isNotEmpty ? _dimensions : null,
      );
      if (mounted) {
        setState(() {
          _project = updated;
          _busy = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _busy = false);
      _toast('Enhancement error: $e');
    }
  }

  Future<void> _openDimensionsDialog() async {
    final proj = _project;
    if (proj == null) return;
    await _voice.speakDimensionPrompt();
    if (!mounted) return;
    final lCtrl = TextEditingController(text: _dimensions['length_cm']?.toString() ?? '');
    final wCtrl = TextEditingController(text: _dimensions['width_cm']?.toString() ?? '');
    final hCtrl = TextEditingController(text: _dimensions['height_cm']?.toString() ?? '');
    final wtCtrl = TextEditingController(text: _dimensions['weight_grams']?.toString() ?? '');
    String unit = _dimensions['dimension_unit']?.toString() ?? 'cm';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          backgroundColor: Colors.white,
          title: Text(_tr({
            'hi': 'प्रोडक्ट का नाप लिखें',
            'mr': 'उत्पादनाचे माप लिहा',
            'gu': 'ઉત્પાદનનું માપ લખો',
            'en': 'Product Dimensions',
          })),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: unit,
                  items: [
                    DropdownMenuItem(
                        value: 'cm',
                        child: Text(_tr({
                          'hi': 'cm (सेंटीमीटर)',
                          'mr': 'cm (सेंटीमीटर)',
                          'gu': 'cm (સેન્ટીમીટર)',
                          'en': 'cm (Centimeter)',
                        }))),
                    DropdownMenuItem(
                        value: 'inch',
                        child: Text(_tr({
                          'hi': 'inch (इंच)',
                          'mr': 'inch (इंच)',
                          'gu': 'inch (ઇંચ)',
                          'en': 'inch (Inch)',
                        }))),
                  ],
                  onChanged: (v) => setS(() => unit = v ?? 'cm'),
                ),
                const SizedBox(height: 8),
                TextField(
                    controller: lCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                        labelText: _tr({
                      'hi': 'लंबाई (Length)',
                      'mr': 'लांबी (Length)',
                      'gu': 'લંબાઈ (Length)',
                      'en': 'Length',
                    }))),
                TextField(
                    controller: wCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                        labelText: _tr({
                      'hi': 'चौड़ाई (Width)',
                      'mr': 'रुंदी (Width)',
                      'gu': 'પહોળાઈ (Width)',
                      'en': 'Width',
                    }))),
                TextField(
                    controller: hCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                        labelText: _tr({
                      'hi': 'ऊंचाई (Height)',
                      'mr': 'उंची (Height)',
                      'gu': 'ઊંચાઈ (Height)',
                      'en': 'Height',
                    }))),
                TextField(
                    controller: wtCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                        labelText: _tr({
                      'hi': 'वजन (Gram)',
                      'mr': 'वजन (ग्रॅम)',
                      'gu': 'વજન (ગ્રામ)',
                      'en': 'Weight (grams)',
                    }))),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(_tr({
                  'hi': 'रद्द करें',
                  'mr': 'रद्द करा',
                  'gu': 'રદ કરો',
                  'en': 'Cancel',
                }))),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF111111)),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(_tr({
                'hi': 'नाप की फोटो बनाएं',
                'mr': 'मापाचा फोटो बनवा',
                'gu': 'માપનો ફોટો બનાવો',
                'en': 'Create Size Photo',
              })),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;

    _dimensions = {
      if (double.tryParse(lCtrl.text) != null) 'length_cm': double.parse(lCtrl.text),
      if (double.tryParse(wCtrl.text) != null) 'width_cm': double.parse(wCtrl.text),
      if (double.tryParse(hCtrl.text) != null) 'height_cm': double.parse(hCtrl.text),
      if (double.tryParse(wtCtrl.text) != null) 'weight_grams': double.parse(wtCtrl.text),
      'dimension_unit': unit,
    };
    if (_dimensions.length <= 1) return;

    final sourceSlot = proj.slots.cast<WorkflowSlot?>().firstWhere(
          (s) => s?.originalUrl != null,
          orElse: () => null,
        );

    setState(() => _busy = true);
    try {
      await _service.saveFacts(proj.id, _dimensions);
      WorkflowSlot? dimSlot = proj.slots.cast<WorkflowSlot?>().firstWhere(
            (s) => s?.role == 'dimensions',
            orElse: () => null,
          );
      if (dimSlot == null) {
        final withDimSlot = await _service.addSlot(
          projectId: proj.id,
          role: 'dimensions',
          title: _tr({
            'hi': 'प्रोडक्ट का नाप',
            'mr': 'उत्पादनाचे माप',
            'gu': 'ઉત્પાદનનું માપ',
            'en': 'Product Dimensions',
          }),
        );
        dimSlot = withDimSlot.slots.last;
        if (mounted) setState(() => _project = withDimSlot);
      }

      if (sourceSlot != null) {
        final targetDimSlot = dimSlot;
        final updated = await _service.processSlot(
          projectId: proj.id,
          slotId: targetDimSlot.id,
          verifiedFacts: _dimensions,
        );
        if (mounted) {
          setState(() {
            _project = updated;
            _busy = false;
          });
        }
        await _voice.speakMap({
          'hi': 'नाप की फोटो तैयार हो गई है।',
          'mr': 'मापाचा फोटो तयार झाला आहे.',
          'gu': 'માપનો ફોટો તૈયાર થઈ ગયો છે.',
          'en': 'Your dimensions photo is ready.',
        }, 'Your dimensions photo is ready.');
        final updatedDimSlot = updated.slots.firstWhere(
          (s) => s.id == targetDimSlot.id,
          orElse: () => targetDimSlot,
        );
        await _openSimpleEditor(updatedDimSlot);
      } else {
        if (mounted) setState(() => _busy = false);
        await _voice.speakMap({
          'hi': 'नाप सुरक्षित हो गया है। अब प्रोडक्ट का नाप वाली जगह पर कैमरा दबाकर फोटो लें, बैकग्राउंड साफ होकर नाप अपने आप लग जाएगा।',
          'mr': 'माप जतन झाले आहे. आता उत्पादनाचे माप या ठिकाणी कॅमेरा दाबून फोटो काढा, बॅकग्राउंड स्वच्छ होऊन माप आपोआप दिसेल.',
          'gu': 'માપ સાચવવામાં આવ્યું છે. હવે ઉત્પાદનનું માપ પર કેમેરા દબાવીને ફોટો પાડો, બેકગ્રાઉન્ડ સાફ થઈને માપ આપમેળે લાગી જશે.',
          'en': 'Measurements saved! Now tap Camera on the Product Dimensions slot to capture a photo and apply measurements automatically.',
        }, 'Measurements saved! Now tap Camera on the Product Dimensions slot to capture a photo and apply measurements automatically.');
      }
    } catch (e) {
      if (mounted) setState(() => _busy = false);
      _toast('$e');
    }
  }

  Future<void> _openSimpleEditor(WorkflowSlot slot) async {
    final proj = _project;
    if (proj == null) return;
    final res = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => WorkflowSlotEditorScreen(
          project: proj,
          slot: slot,
          verifiedFacts: _dimensions,
        ),
      ),
    );
    final refreshed = await _service.getProject(proj.id);
    if (!mounted) return;
    setState(() => _project = refreshed);
    if (res is Map && res['facts'] is Map) {
      _dimensions = Map<String, dynamic>.from(res['facts'] as Map);
    }
    if (res == 'retake' || (res is Map && res['status'] == 'retake')) {
      final target = refreshed.slots.firstWhere((s) => s.id == slot.id, orElse: () => slot);
      await _captureForSlot(target);
    }
  }

  Future<void> _confirmDeleteSlot(WorkflowSlot slot) async {
    final proj = _project;
    if (proj == null) return;
    await _voice.speakMap({
      'hi': 'क्या आप यह फोटो हटाना चाहते हैं?',
      'mr': 'तुम्हाला हा फोटो काढायचा आहे का?',
      'gu': 'શું તમે આ ફોટો કાઢવા માંગો છો?',
      'en': 'Do you want to delete this photo?',
    }, 'Do you want to delete this photo?');
    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        title: Text(_isUiHindi ? 'फोटो हटाएं?' : 'Delete Photo?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(_isUiHindi ? 'नहीं' : 'No')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFB3261E)),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(_isUiHindi ? 'हां, हटाएं' : 'Delete'),
          ),
        ],
      ),
    );
    if (ok == true) {
      final u = await _service.deleteSlot(proj.id, slot.id);
      if (mounted) setState(() => _project = u);
    }
  }

  Future<void> _finishAndContinue({bool draft = false, bool exportZipOnly = false}) async {
    final proj = _project;
    if (proj == null) return;
    try {
      if (draft) {
        await _service.completeWorkflow(proj.id, saveAsDraft: true);
        _toast(_isUiHindi ? 'ड्राफ्ट सुरक्षित हो गया।' : 'Draft saved.');
        return;
      }
      if (exportZipOnly) {
        await _service.completeWorkflow(proj.id, saveAsDraft: false);
        final zip = await _service.exportZip(proj.id);
        await Share.shareXFiles([XFile(zip.path)], text: 'HastKala Product Gallery');
        return;
      }

      // Open Final Complete Gallery Preview + AI Quality Review before catalogue creation
      final reviewResult = await Navigator.push<Map<String, dynamic>>(
        context,
        MaterialPageRoute(
          builder: (_) => FinalGalleryReviewScreen(
            initialProject: proj,
            verifiedFacts: _dimensions,
          ),
        ),
      );
      if (!mounted) return;

      // Refresh project state (user may have renamed, reordered, or added more)
      try {
        final refreshed = await _service.getProject(proj.id);
        if (mounted) setState(() => _project = refreshed);
      } catch (_) {}

      if (reviewResult == null) return; // User tapped "Add More"

      final finalProj = reviewResult['project'] as WorkflowProject? ?? proj;
      final urls = (reviewResult['image_urls'] as List?)?.map((e) => e.toString()).toList() ??
          finalProj.slots
              .map((s) => _service.resolveUrl(s.processedUrl ?? s.originalUrl))
              .where((u) => u.isNotEmpty)
              .toList();
      final names = (reviewResult['image_names'] as List?)?.map((e) => e.toString()).toList() ??
          finalProj.slots.map((s) => s.title).toList();

      if (!mounted) return;
      Navigator.pop(context, {
        'workflowProjectId': finalProj.id,
        'productName': finalProj.productName,
        'category': finalProj.category,
        'marketplace': finalProj.marketplace,
        'approvedImageUrls': urls,
        'approvedImageNames': names,
        'dimensions': reviewResult['dimensions'] ?? _dimensions,
      });
    } catch (e) {
      _toast(WorkflowErrorMapper.format(e, isHi: _isUiHindi));
    }
  }

  Future<void> _runVoiceCommand() async {
    setState(() => _listening = true);
    await _voice.listenForCommand(
      onCommand: (cmd) async {
        if (!mounted) return;
        setState(() => _listening = false);
        final proj = _project;
        if (proj == null) return;
        if (cmd == VoiceStudioCommand.openGallery) {
          await _pickMultipleFromGallery();
        } else if (cmd == VoiceStudioCommand.takePhoto && proj.slots.isNotEmpty) {
          final target = proj.slots.firstWhere((s) => s.originalUrl == null, orElse: () => proj.slots.first);
          await _captureForSlot(target);
        } else if (cmd == VoiceStudioCommand.next || cmd == VoiceStudioCommand.approve) {
          await _finishAndContinue(draft: false);
        }
      },
      onError: (msg) {
        if (mounted) setState(() => _listening = false);
        _toast(msg);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final proj = _project;
    return ScreenGuidanceScope(
      speakOnEnter: false,
      contextData: ScreenContextData(
        route: AppRoutes.imageWorkflow,
        screenId: 'image_workflow',
        title: 'Smart Product Photo Studio',
        purpose: 'Capture or upload product photos, edit backgrounds, add free gifts or dimensions, and review all images.',
        currentStep: proj == null ? 'Select category & marketplace' : '${proj.slots.length} photo slot(s)',
        formState: {
          if (proj != null) 'category': proj.category,
          if (proj != null) 'marketplace': proj.marketplace,
          if (proj != null) 'slotCount': proj.slots.length,
        },
      ),
      child: Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.brown,
        foregroundColor: AppColors.cream,
        elevation: 0,
        title: Text(
          _isUiHindi ? 'फ़ोटो स्टूडियो' : 'Photo Studio',
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18, color: AppColors.cream),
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
                        (_voice.isHindi ? 'हिंदी' : 'English'),
                    style: const TextStyle(color: AppColors.cream, fontWeight: FontWeight.w700, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
          const VoiceMuteButton(color: AppColors.cream),
          IconButton(tooltip: 'Replay Voice', onPressed: _voice.replay, icon: const Icon(Icons.volume_up_rounded)),
          if (_project != null)
            IconButton(
              tooltip: 'Voice Command',
              onPressed: _listening ? null : _runVoiceCommand,
              icon: Icon(_listening ? Icons.mic : Icons.mic_none_rounded,
                  color: _listening ? AppColors.mustardGoldLight : AppColors.cream),
            ),
        ],
      ),
      body: _busy
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(color: AppColors.brown),
                  const SizedBox(height: 12),
                  Text(_isUiHindi ? 'कृपया प्रतीक्षा करें...' : 'Enhancing photo...'),
                ],
              ),
            )
          : (_project == null ? _buildSimpleSetup() : _buildFlexibleStudio(_project!)),
      ),
    );
  }

  Widget _buildSimpleSetup() {
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        if (_savedDrafts.isNotEmpty) ...[
          Text(_isUiHindi ? 'अधूरा काम आगे बढ़ाएं' : 'Resume Saved Draft',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
          const SizedBox(height: 8),
          SizedBox(
            height: 46,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _savedDrafts.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final d = _savedDrafts[i];
                return ActionChip(
                  avatar: const Icon(Icons.history, size: 16),
                  label: Text(d.productName.isNotEmpty ? d.productName : d.category),
                  onPressed: () => setState(() => _project = d),
                );
              },
            ),
          ),
          const SizedBox(height: 18),
        ],
        Text(_isUiHindi ? 'आप क्या बेच रहे हैं?' : 'What are you selling?',
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
        const SizedBox(height: 10),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 2.35,
          ),
          itemCount: _categories.length,
          itemBuilder: (_, i) {
            final c = _categories[i];
            final name = c['name'] as String;
            final selected = _category == name;
            return InkWell(
              onTap: () => setState(() => _category = name),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: selected ? AppColors.brown : AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: selected ? AppColors.brown : AppColors.borderLight),
                ),
                child: Row(
                  children: [
                    Icon(c['icon'] as IconData, color: selected ? AppColors.cream : AppColors.brown),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _isUiHindi ? c['hi'] as String : name,
                        maxLines: 2,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: selected ? AppColors.cream : AppColors.charcoal,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 16),
        DropdownButtonFormField<String>(
          initialValue: _marketplace,
          decoration: InputDecoration(
            labelText: _isUiHindi ? 'कहाँ बेचना है?' : 'Target Marketplace',
            border: const OutlineInputBorder(),
          ),
          items: const [
            DropdownMenuItem(value: 'amazon_india', child: Text('Amazon India')),
            DropdownMenuItem(value: 'flipkart', child: Text('Flipkart')),
            DropdownMenuItem(value: 'shopify', child: Text('Shopify')),
            DropdownMenuItem(value: 'generic_ecommerce', child: Text('Generic Ecommerce')),
          ],
          onChanged: (v) => setState(() => _marketplace = v ?? 'amazon_india'),
        ),
        const SizedBox(height: 22),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.terracotta,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 16),
          ),
          onPressed: _startStudio,
          icon: const Icon(Icons.camera_alt_rounded),
          label: Text(
            _isUiHindi ? 'फ़ोटो लेना शुरू करें' : 'Start Photo Studio',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }

  Future<void> _showAddSlotTypeSheet(WorkflowProject proj) async {
    final existingRoles = proj.slots.map((s) => s.role).toSet();
    final options = [
      ('main_image', _voice.isHindi ? 'मुख्य प्रोडक्ट फोटो' : 'Main Product Image', Icons.photo_camera_outlined),
      ('package_contents', _voice.isHindi ? 'फ्री गिफ्ट / साथ में क्या है' : "Free Gift / What's Included", Icons.card_giftcard_rounded),
      ('dimensions', _voice.isHindi ? 'प्रोडक्ट नाप (Dimensions)' : 'Product Dimensions', Icons.straighten_rounded),
      ('lifestyle', _voice.isHindi ? 'लाइफस्टाइल सीन' : 'Lifestyle Scene', Icons.weekend_outlined),
      ('product_details', _voice.isHindi ? 'अन्य एंगल / विवरण' : 'Different Product Angles / Detail', Icons.zoom_in_rounded),
    ];
    final picked = await showModalBottomSheet<(String, String)>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                _voice.isHindi ? 'कौन सी फोटो जोड़नी है?' : 'Choose Image Category to Add',
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
              ),
            ),
            ...options.map((o) {
              final added = existingRoles.contains(o.$1);
              return ListTile(
                enabled: !added,
                leading: Icon(
                  o.$3,
                  color: added ? Colors.grey : AppColors.brown,
                ),
                title: Text(
                  o.$2,
                  style: TextStyle(
                    color: added ? Colors.grey : AppColors.charcoal,
                    fontWeight: added ? FontWeight.w500 : FontWeight.w600,
                  ),
                ),
                trailing: added
                    ? Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppColors.oliveGreen.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          _voice.isHindi ? 'जोड़ा गया' : 'Added',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.oliveGreen,
                          ),
                        ),
                      )
                    : null,
                onTap: added ? null : () => Navigator.pop(ctx, (o.$1, o.$2)),
              );
            }),
          ],
        ),
      ),
    );
    if (picked == null) return;
    final u = await _service.addSlot(
      projectId: proj.id,
      role: picked.$1,
      title: picked.$2,
    );
    if (!mounted) return;
    setState(() => _project = u);
    // Open Free Gift Builder directly without launching camera
    if (picked.$1 == 'package_contents') {
      final giftSlot = u.slots.firstWhere(
        (s) => s.role == 'package_contents',
        orElse: () => u.slots.last,
      );
      await _openSimpleEditor(giftSlot);
    }
  }

  Widget _buildFlexibleStudio(WorkflowProject proj) {
    final capturedCount = proj.slots.where((s) => s.originalUrl != null || s.processedUrl != null).length;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
          child: Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.terracotta,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: () {
                    final next = proj.slots.firstWhere(
                      (s) => s.originalUrl == null && s.role != 'package_contents',
                      orElse: () => proj.slots.first,
                    );
                    if (next.role == 'package_contents') {
                      _openSimpleEditor(next);
                    } else {
                      _captureForSlot(next);
                    }
                  },
                  icon: const Icon(Icons.camera_alt_rounded, size: 22),
                  label: Text(_isUiHindi ? 'कैमरा खोलें' : 'Take Photo'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.brown,
                    side: const BorderSide(color: AppColors.brown),
                    backgroundColor: AppColors.surface,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: _pickMultipleFromGallery,
                  icon: const Icon(Icons.photo_library_rounded, size: 22),
                  label: Text(_isUiHindi ? 'गैलरी से चुनें' : 'Gallery (1+)'),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              Text(
                _isUiHindi ? '$capturedCount फोटो जोड़ी गई' : '$capturedCount photo(s) added',
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: _openDimensionsDialog,
                icon: const Icon(Icons.straighten_rounded, size: 18),
                label: Text(_isUiHindi ? 'नाप लिखें' : 'Dimensions'),
              ),
              TextButton.icon(
                onPressed: () => _showAddSlotTypeSheet(proj),
                icon: const Icon(Icons.add_circle_outline, size: 18),
                label: Text(_isUiHindi ? 'और जोड़ें' : 'Add Slot'),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(14),
            itemCount: proj.slots.length,
            itemBuilder: (_, i) {
              final s = proj.slots[i];
              final thumb = _service.resolveUrl(s.displayUrl);
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E2E2)),
                ),
                child: Row(
                  children: [
                    InkWell(
                      onTap: () {
                        if (s.role == 'package_contents') {
                          s.processedUrl != null ? _openSlotPreview(s) : _openSimpleEditor(s);
                        } else {
                          s.originalUrl == null ? _captureForSlot(s) : _openSlotPreview(s);
                        }
                      },
                      child: Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(color: const Color(0xFFF5F5F5), borderRadius: BorderRadius.circular(8)),
                        child: thumb.isEmpty
                            ? const Icon(Icons.add_a_photo_outlined, color: Color(0xFF666666))
                            : ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: Image.network(
                                  '$thumb${thumb.contains('?') ? '&' : '?'}v=${s.cacheVersion}',
                                  key: ValueKey('${thumb}_${s.cacheVersion}'),
                                  fit: BoxFit.cover,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${i + 1}. ${s.title}', style: const TextStyle(fontWeight: FontWeight.w700)),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              if (s.status == 'approved')
                                const Icon(Icons.check_circle, size: 15, color: Color(0xFF2E6F40)),
                              if (s.status == 'approved') const SizedBox(width: 4),
                              Text(
                                (s.originalUrl == null && s.processedUrl == null)
                                    ? (s.role == 'package_contents'
                                        ? (_voice.isHindi ? 'गिफ्ट फोटो जोड़ें' : 'Tap to build Free Gifts')
                                        : (_voice.isHindi ? 'फोटो बाकी है' : 'Tap camera to add'))
                                    : (s.status == 'approved'
                                        ? (_isUiHindi ? 'तैयार है' : 'Approved')
                                        : (_isUiHindi ? 'प्रीव्यू / सुधारें' : 'Preview & Edit')),
                                style: const TextStyle(fontSize: 12, color: Color(0xFF555555)),
                              ),
                            ],
                          ),
                          if (s.originalUrl != null || s.processedUrl != null) ...[
                            const SizedBox(height: 6),
                            SizedBox(
                              height: 30,
                              child: FilledButton.tonalIcon(
                                style: FilledButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(horizontal: 10),
                                  textStyle: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                                ),
                                onPressed: () => _openSlotPreview(s),
                                icon: const Icon(Icons.visibility_outlined, size: 15),
                                label: Text(_isUiHindi ? 'बड़ा प्रीव्यू देखें' : 'Preview'),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (s.role != 'package_contents')
                      IconButton(
                        tooltip: 'Camera',
                        icon: const Icon(Icons.camera_alt_outlined),
                        onPressed: () => _captureForSlot(s),
                      ),
                    if (s.role == 'package_contents' || s.originalUrl != null || s.processedUrl != null)
                      IconButton(
                        tooltip: 'Edit',
                        icon: const Icon(Icons.auto_fix_high_outlined),
                        onPressed: () => _openSimpleEditor(s),
                      ),
                    IconButton(
                      tooltip: 'Delete',
                      icon: const Icon(Icons.delete_outline, color: Color(0xFF888888)),
                      onPressed: () => _confirmDeleteSlot(s),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 12),
            child: Row(
              children: [
                OutlinedButton(
                  onPressed: () => _finishAndContinue(draft: true),
                  child: Text(_isUiHindi ? 'बचाएं' : 'Save Draft'),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.oliveGreen,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    onPressed: capturedCount == 0 ? null : () => _finishAndContinue(draft: false),
                    icon: const Icon(Icons.check_circle_outline),
                    label: Text(_isUiHindi ? 'आगे बढ़ें' : 'Approve & Continue'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
