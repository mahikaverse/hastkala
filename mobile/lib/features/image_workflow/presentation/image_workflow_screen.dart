import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';

import '../../../app/theme/app_colors.dart';
import '../models/image_workflow_models.dart';
import '../services/image_workflow_service.dart';
import '../services/workflow_voice_service.dart';
import 'guided_capture_screen.dart';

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
      _toast('Could not start studio: $e');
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
    if (mounted) setState(() => _project = refreshed);
    // Auto-clean Main Image background in the background if quality passed
    final updated = refreshed.slots.firstWhere((s) => s.id == slot.id);
    if (updated.status == 'quality_approved' && updated.role == 'main_image' && updated.processedUrl == null) {
      await _autoEnhanceSlot(updated, bgMode: 'pure_white');
    }
  }

  Future<void> _pickMultipleFromGallery() async {
    final proj = _project;
    if (proj == null) return;
    final picked = await _picker.pickMultiImage(imageQuality: 95);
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
      await _voice.speak(
        '${picked.length} फोटो जुड़ गई हैं। अब आप इन्हें देख और सुधार सकते हैं।',
        '${picked.length} photos added. You can now review and enhance each one.',
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _toast('Upload failed: $e');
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
          title: Text(_voice.isHindi ? 'प्रोडक्ट का नाप लिखें' : 'Product Dimensions'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: unit,
                  items: const [
                    DropdownMenuItem(value: 'cm', child: Text('cm (सेंटीमीटर)')),
                    DropdownMenuItem(value: 'inch', child: Text('inch (इंच)')),
                  ],
                  onChanged: (v) => setS(() => unit = v ?? 'cm'),
                ),
                const SizedBox(height: 8),
                TextField(controller: lCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: _voice.isHindi ? 'लंबाई (Length)' : 'Length')),
                TextField(controller: wCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: _voice.isHindi ? 'चौड़ाई (Width)' : 'Width')),
                TextField(controller: hCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: _voice.isHindi ? 'ऊंचाई (Height)' : 'Height')),
                TextField(controller: wtCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: _voice.isHindi ? 'वजन (Gram)' : 'Weight (grams)')),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF111111)),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(_voice.isHindi ? 'नाप की फोटो बनाएं' : 'Create Size Photo'),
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

    final sourceSlot = proj.slots.firstWhere((s) => s.originalUrl != null, orElse: () => proj.slots.first);
    if (sourceSlot.originalUrl == null) {
      _toast(_voice.isHindi ? 'पहले कम से कम एक फोटो जोड़ें।' : 'Add at least one product photo first.');
      return;
    }

    setState(() => _busy = true);
    try {
      final withDimSlot = await _service.addSlot(
        projectId: proj.id,
        role: 'dimensions',
        title: _voice.isHindi ? 'प्रोडक्ट का नाप' : 'Product Dimensions',
      );
      final dimSlot = withDimSlot.slots.last;
      // Copy first captured photo into dimensions slot via upload if needed, or process first photo
      final updated = await _service.processSlot(
        projectId: proj.id,
        slotId: sourceSlot.id,
        backgroundMode: null,
        verifiedFacts: _dimensions,
      );
      if (mounted) {
        setState(() {
          _project = updated;
          _busy = false;
        });
      }
      // Also remove empty placeholder if unused
      await _service.deleteSlot(proj.id, dimSlot.id);
    } catch (e) {
      if (mounted) setState(() => _busy = false);
      _toast('$e');
    }
  }

  Future<void> _openSimpleEditor(WorkflowSlot slot) async {
    final proj = _project;
    if (proj == null) return;
    bool showBefore = false;
    int rot = 0;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          final imgUrl = _service.resolveUrl(showBefore ? slot.originalUrl : (slot.processedUrl ?? slot.originalUrl));
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${slot.sequence + 1}. ${slot.title}',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                        ),
                      ),
                      SegmentedButton<bool>(
                        segments: [
                          ButtonSegment(value: true, label: Text(_voice.isHindi ? 'पहले' : 'Before')),
                          ButtonSegment(value: false, label: Text(_voice.isHindi ? 'बाद में' : 'After')),
                        ],
                        selected: {showBefore},
                        onSelectionChanged: (v) => setS(() => showBefore = v.first),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    height: 220,
                    width: double.infinity,
                    color: const Color(0xFFF6F6F6),
                    child: imgUrl.isEmpty
                        ? const Icon(Icons.image_outlined, size: 48)
                        : Image.network('$imgUrl?v=${slot.historyIndex}_${slot.historyLength}', fit: BoxFit.contain),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ActionChip(
                        avatar: const Icon(Icons.auto_fix_high, size: 18),
                        label: Text(_voice.isHindi ? 'सफेद बैकग्राउंड' : 'White Background'),
                        onPressed: () {
                          Navigator.pop(ctx);
                          _autoEnhanceSlot(slot, bgMode: 'pure_white');
                        },
                      ),
                      ActionChip(
                        avatar: const Icon(Icons.weekend_outlined, size: 18),
                        label: Text(_voice.isHindi ? 'घर जैसा बैकग्राउंड' : 'Lifestyle Scene'),
                        onPressed: () {
                          Navigator.pop(ctx);
                          _autoEnhanceSlot(slot, bgMode: 'lifestyle_ai');
                        },
                      ),
                      ActionChip(
                        avatar: const Icon(Icons.wb_sunny_outlined, size: 18),
                        label: Text(_voice.isHindi ? 'रोशनी सुधारें' : 'Fix Lighting'),
                        onPressed: () async {
                          Navigator.pop(ctx);
                          setState(() => _busy = true);
                          final u = await _service.processSlot(
                            projectId: proj.id,
                            slotId: slot.id,
                            brightness: 1.12,
                            sharpness: 1.25,
                          );
                          if (mounted) setState(() { _project = u; _busy = false; });
                        },
                      ),
                      ActionChip(
                        avatar: const Icon(Icons.rotate_right, size: 18),
                        label: Text(_voice.isHindi ? 'घुमाएं' : 'Rotate'),
                        onPressed: () async {
                          rot = (rot + 90) % 360;
                          Navigator.pop(ctx);
                          setState(() => _busy = true);
                          final u = await _service.processSlot(projectId: proj.id, slotId: slot.id, rotationDeg: rot);
                          if (mounted) setState(() { _project = u; _busy = false; });
                        },
                      ),
                      ActionChip(
                        avatar: const Icon(Icons.undo, size: 18),
                        label: Text(_voice.isHindi ? 'पीछे जाएं' : 'Undo'),
                        onPressed: () async {
                          Navigator.pop(ctx);
                          final u = await _service.processSlot(projectId: proj.id, slotId: slot.id, action: 'undo');
                          if (mounted) setState(() => _project = u);
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Navigator.pop(ctx);
                            _captureForSlot(slot);
                          },
                          icon: const Icon(Icons.camera_alt_outlined),
                          label: Text(_voice.isHindi ? 'दोबारा लें' : 'Retake'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(backgroundColor: const Color(0xFF2E6F40)),
                          onPressed: () async {
                            Navigator.pop(ctx);
                            try {
                              final u = await _service.approveSlot(proj.id, slot.id);
                              if (mounted) setState(() => _project = u);
                              await _voice.speakApproved();
                            } catch (e) {
                              _toast('$e');
                            }
                          },
                          icon: const Icon(Icons.check_rounded),
                          label: Text(_voice.isHindi ? 'मंजूर करें' : 'Approve'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _confirmDeleteSlot(WorkflowSlot slot) async {
    final proj = _project;
    if (proj == null) return;
    await _voice.speak('क्या आप यह फोटो हटाना चाहते हैं?', 'Do you want to delete this photo?');
    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        title: Text(_voice.isHindi ? 'फोटो हटाएं?' : 'Delete Photo?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(_voice.isHindi ? 'नहीं' : 'No')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFB3261E)),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(_voice.isHindi ? 'हां, हटाएं' : 'Delete'),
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
      await _service.completeWorkflow(proj.id, saveAsDraft: draft);
      if (draft) {
        _toast(_voice.isHindi ? 'ड्राफ्ट सुरक्षित हो गया।' : 'Draft saved.');
        return;
      }
      if (exportZipOnly) {
        final zip = await _service.exportZip(proj.id);
        await Share.shareXFiles([XFile(zip.path)], text: 'HastKala Product Gallery');
        return;
      }
      final sorted = List<WorkflowSlot>.from(proj.slots)..sort((a, b) => a.sequence.compareTo(b.sequence));
      final urls = sorted
          .map((s) => _service.resolveUrl(s.processedUrl ?? s.originalUrl))
          .where((u) => u.isNotEmpty)
          .toList();
      if (!mounted) return;
      Navigator.pop(context, {
        'workflowProjectId': proj.id,
        'productName': proj.productName,
        'category': proj.category,
        'marketplace': proj.marketplace,
        'approvedImageUrls': urls,
      });
    } catch (e) {
      _toast('$e');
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
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.brown,
        foregroundColor: AppColors.cream,
        elevation: 0,
        title: Text(
          _voice.isHindi ? 'फ़ोटो स्टूडियो' : 'Photo Studio',
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18, color: AppColors.cream),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await _voice.setLanguage(_voice.isHindi ? 'en' : 'hi');
              setState(() {});
              await _voice.replay();
            },
            child: Text(
              _voice.isHindi ? 'EN' : 'हिंदी',
              style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.cream),
            ),
          ),
          IconButton(tooltip: 'Replay Voice', onPressed: _voice.replay, icon: const Icon(Icons.volume_up_rounded)),
          IconButton(tooltip: 'Pause/Resume', onPressed: _voice.pauseOrResume, icon: const Icon(Icons.pause_circle_outline)),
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
                  Text(_voice.isHindi ? 'कृपया प्रतीक्षा करें...' : 'Enhancing photo...'),
                ],
              ),
            )
          : (_project == null ? _buildSimpleSetup() : _buildFlexibleStudio(_project!)),
    );
  }

  Widget _buildSimpleSetup() {
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        if (_savedDrafts.isNotEmpty) ...[
          Text(_voice.isHindi ? 'अधूरा काम आगे बढ़ाएं' : 'Resume Saved Draft',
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
        Text(_voice.isHindi ? 'आप क्या बेच रहे हैं?' : 'What are you selling?',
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
                        _voice.isHindi ? c['hi'] as String : name,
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
            labelText: _voice.isHindi ? 'कहाँ बेचना है?' : 'Target Marketplace',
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
        const SizedBox(height: 12),
        TextField(
          controller: _nameCtrl,
          decoration: InputDecoration(
            labelText: _voice.isHindi ? 'प्रोडक्ट का नाम (वैकल्पिक)' : 'Product Name (optional)',
            border: const OutlineInputBorder(),
          ),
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
            _voice.isHindi ? 'फ़ोटो लेना शुरू करें' : 'Start Photo Studio',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }

  Widget _buildFlexibleStudio(WorkflowProject proj) {
    final capturedCount = proj.slots.where((s) => s.originalUrl != null).length;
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
                    final next = proj.slots.firstWhere((s) => s.originalUrl == null, orElse: () => proj.slots.first);
                    _captureForSlot(next);
                  },
                  icon: const Icon(Icons.camera_alt_rounded, size: 22),
                  label: Text(_voice.isHindi ? 'कैमरा खोलें' : 'Take Photo'),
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
                  label: Text(_voice.isHindi ? 'गैलरी से चुनें' : 'Gallery (1+)'),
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
                _voice.isHindi ? '$capturedCount फोटो जोड़ी गई' : '$capturedCount photo(s) added',
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: _openDimensionsDialog,
                icon: const Icon(Icons.straighten_rounded, size: 18),
                label: Text(_voice.isHindi ? 'नाप लिखें' : 'Dimensions'),
              ),
              TextButton.icon(
                onPressed: () async {
                  final u = await _service.addSlot(
                    projectId: proj.id,
                    role: 'alternate_angle',
                    title: _voice.isHindi ? 'नई फोटो' : 'Extra Photo',
                  );
                  if (mounted) setState(() => _project = u);
                },
                icon: const Icon(Icons.add_circle_outline, size: 18),
                label: Text(_voice.isHindi ? 'और जोड़ें' : 'Add Slot'),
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
                      onTap: () => s.originalUrl == null ? _captureForSlot(s) : _openSimpleEditor(s),
                      child: Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(color: const Color(0xFFF5F5F5), borderRadius: BorderRadius.circular(8)),
                        child: thumb.isEmpty
                            ? const Icon(Icons.add_a_photo_outlined, color: Color(0xFF666666))
                            : ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: Image.network(thumb, fit: BoxFit.cover),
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
                                s.originalUrl == null
                                    ? (_voice.isHindi ? 'फोटो बाकी है' : 'Tap camera to add')
                                    : (s.status == 'approved'
                                        ? (_voice.isHindi ? 'तैयार है' : 'Approved')
                                        : (_voice.isHindi ? 'सुधारने के लिए तैयार' : 'Ready to edit')),
                                style: const TextStyle(fontSize: 12, color: Color(0xFF555555)),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.camera_alt_outlined),
                      onPressed: () => _captureForSlot(s),
                    ),
                    if (s.originalUrl != null)
                      IconButton(
                        icon: const Icon(Icons.auto_fix_high_outlined),
                        onPressed: () => _openSimpleEditor(s),
                      ),
                    IconButton(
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
                  child: Text(_voice.isHindi ? 'बचाएं' : 'Save Draft'),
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
                    label: Text(_voice.isHindi ? 'आगे बढ़ें' : 'Approve & Continue'),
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
