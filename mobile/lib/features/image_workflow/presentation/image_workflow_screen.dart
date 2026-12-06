import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../models/image_workflow_models.dart';
import '../services/image_workflow_service.dart';
import 'guided_capture_screen.dart';

class ImageWorkflowScreen extends StatefulWidget {
  final String? initialProjectId;
  const ImageWorkflowScreen({super.key, this.initialProjectId});

  @override
  State<ImageWorkflowScreen> createState() => _ImageWorkflowScreenState();
}

class _ImageWorkflowScreenState extends State<ImageWorkflowScreen> {
  final _service = ImageWorkflowService();
  final _nameCtrl = TextEditingController();
  final _subcatCtrl = TextEditingController();

  static const List<String> _categories = [
    'Home Decor',
    'Jewellery',
    'Clothing and Textiles',
    'Pottery and Ceramics',
    'Wooden Crafts',
    'Paintings and Artwork',
    'Handmade Accessories',
    'Other Handmade Products',
  ];

  String _category = 'Home Decor';
  String _marketplace = 'amazon_india';
  int _preferredCount = 5;
  String? _selectedTemplateId;
  List<WorkflowTemplateItem> _templates = [];
  WorkflowProject? _project;
  bool _busy = false;
  bool _reorderMode = false;

  @override
  void initState() {
    super.initState();
    _loadInitial();
  }

  Future<void> _loadInitial() async {
    final tpls = await _service.getTemplates();
    if (!mounted) return;
    setState(() => _templates = tpls);
    if (widget.initialProjectId != null) {
      final p = await _service.getProject(widget.initialProjectId!);
      if (mounted) setState(() => _project = p);
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _subcatCtrl.dispose();
    super.dispose();
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _createWorkflow() async {
    setState(() => _busy = true);
    try {
      final proj = await _service.createWorkflow(
        category: _category,
        subcategory: _subcatCtrl.text.trim(),
        marketplace: _marketplace,
        productName: _nameCtrl.text.trim(),
        preferredCount: _preferredCount,
        templateId: _selectedTemplateId,
      );
      if (!mounted) return;
      setState(() {
        _project = proj;
        _busy = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _toast('Could not create workflow: $e');
    }
  }

  Future<void> _saveAsTemplate() async {
    final proj = _project;
    if (proj == null) return;
    final ctrl = TextEditingController(text: '${proj.category} – ${proj.marketplace}');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        title: const Text('Save Workflow Template'),
        content: TextField(controller: ctrl, decoration: const InputDecoration(labelText: 'Template Name')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFF111111)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (ok == true && ctrl.text.trim().isNotEmpty) {
      await _service.saveTemplate(name: ctrl.text.trim(), project: proj);
      _toast('Template saved for future products.');
    }
  }

  Future<void> _openGuidedCapture(WorkflowSlot slot) async {
    final proj = _project;
    if (proj == null) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => GuidedCaptureScreen(project: proj, slot: slot)),
    );
    final refreshed = await _service.getProject(proj.id);
    if (mounted) setState(() => _project = refreshed);
  }

  Future<void> _openSlotEditorSheet(WorkflowSlot slot) async {
    final proj = _project;
    if (proj == null) return;
    String bgMode = slot.role == 'main_image' ? 'pure_white' : 'original';
    int rot = 0;
    double brightness = 1.04;
    double sharpness = 1.15;
    final instrCtrl = TextEditingController();

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(ctx).viewInsets.bottom + 20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Edit Slot ${slot.sequence + 1}: ${slot.title}',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                const SizedBox(height: 10),
                if (slot.displayUrl != null)
                  Center(
                    child: Container(
                      height: 180,
                      color: const Color(0xFFF6F6F6),
                      child: Image.network(_service.resolveUrl(slot.displayUrl), fit: BoxFit.contain),
                    ),
                  ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('Pure White'),
                      selected: bgMode == 'pure_white',
                      onSelected: (_) => setS(() => bgMode = 'pure_white'),
                    ),
                    ChoiceChip(
                      label: const Text('Warm Studio'),
                      selected: bgMode == 'studio_warm',
                      onSelected: (_) => setS(() => bgMode = 'studio_warm'),
                    ),
                    ChoiceChip(
                      label: const Text('AI Lifestyle'),
                      selected: bgMode == 'lifestyle_ai',
                      onSelected: (_) => setS(() => bgMode = 'lifestyle_ai'),
                    ),
                    ChoiceChip(
                      label: const Text('Original'),
                      selected: bgMode == 'original',
                      onSelected: (_) => setS(() => bgMode = 'original'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => setS(() => rot = (rot + 90) % 360),
                      icon: const Icon(Icons.rotate_right, size: 18),
                      label: Text('Rotate ($rot°)'),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final u = await _service.processSlot(
                          projectId: proj.id,
                          slotId: slot.id,
                          action: 'undo',
                        );
                        setState(() => _project = u);
                        if (ctx.mounted) Navigator.pop(ctx);
                      },
                      icon: const Icon(Icons.undo, size: 18),
                      label: const Text('Undo'),
                    ),
                  ],
                ),
                TextField(
                  controller: instrCtrl,
                  decoration: const InputDecoration(labelText: 'Custom Editing Instructions (optional)'),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        style: FilledButton.styleFrom(backgroundColor: const Color(0xFF111111)),
                        onPressed: () async {
                          Navigator.pop(ctx);
                          setState(() => _busy = true);
                          try {
                            final u = await _service.processSlot(
                              projectId: proj.id,
                              slotId: slot.id,
                              backgroundMode: bgMode,
                              rotationDeg: rot,
                              brightness: brightness,
                              sharpness: sharpness,
                              customInstructions: instrCtrl.text.trim(),
                            );
                            if (mounted) setState(() => _project = u);
                          } catch (e) {
                            _toast('Process failed: $e');
                          } finally {
                            if (mounted) setState(() => _busy = false);
                          }
                        },
                        child: const Text('Process & Validate'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: () async {
                        Navigator.pop(ctx);
                        try {
                          final u = await _service.approveSlot(proj.id, slot.id);
                          if (mounted) setState(() => _project = u);
                        } catch (e) {
                          _toast('$e');
                        }
                      },
                      child: const Text('Approve'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _completeAndExport({bool draft = false, bool exportZipOnly = false}) async {
    final proj = _project;
    if (proj == null) return;
    try {
      await _service.completeWorkflow(proj.id, saveAsDraft: draft);
      if (draft) {
        _toast('Workflow saved as draft. You can resume anytime.');
        return;
      }
      if (exportZipOnly) {
        final zip = await _service.exportZip(proj.id);
        await Share.shareXFiles([XFile(zip.path)], text: 'HastKala Approved Image Gallery');
        return;
      }
      final sorted = List<WorkflowSlot>.from(proj.slots)
        ..sort((a, b) => a.sequence.compareTo(b.sequence));
      final approvedUrls = sorted
          .map((s) => _service.resolveUrl(s.processedUrl ?? s.originalUrl))
          .where((u) => u.isNotEmpty)
          .toList();
      if (!mounted) return;
      Navigator.pop(context, {
        'workflowProjectId': proj.id,
        'productName': proj.productName,
        'category': proj.category,
        'marketplace': proj.marketplace,
        'approvedImageUrls': approvedUrls,
      });
    } catch (e) {
      _toast('$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF111111),
        elevation: 0,
        title: const Text('Smart Product Image Workflow', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
        actions: [
          if (_project != null) ...[
            IconButton(
              tooltip: 'Export ZIP',
              onPressed: () => _completeAndExport(exportZipOnly: true),
              icon: const Icon(Icons.archive_outlined),
            ),
            IconButton(
              tooltip: 'Save Template',
              onPressed: _saveAsTemplate,
              icon: const Icon(Icons.bookmark_add_outlined),
            ),
            IconButton(
              tooltip: _reorderMode ? 'Done Reorder' : 'Reorder',
              onPressed: () => setState(() => _reorderMode = !_reorderMode),
              icon: Icon(_reorderMode ? Icons.check : Icons.swap_vert),
            ),
          ],
        ],
      ),
      body: _busy
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF111111)))
          : (_project == null ? _buildEntryForm() : _buildWorkflowBuilder(_project!)),
    );
  }

  Widget _buildEntryForm() {
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        const Text(
          'Plan your product photography before creating your catalogue.',
          style: TextStyle(fontSize: 14, color: Color(0xFF555555)),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _nameCtrl,
          decoration: const InputDecoration(
            labelText: 'Product Name (optional)',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: _category,
          decoration: const InputDecoration(labelText: 'Product Category', border: OutlineInputBorder()),
          items: _categories.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
          onChanged: (v) => setState(() => _category = v ?? 'Home Decor'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _subcatCtrl,
          decoration: const InputDecoration(
            labelText: 'Subcategory (optional)',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: _marketplace,
          decoration: const InputDecoration(labelText: 'Target Marketplace', border: OutlineInputBorder()),
          items: const [
            DropdownMenuItem(value: 'amazon_india', child: Text('Amazon India')),
            DropdownMenuItem(value: 'flipkart', child: Text('Flipkart')),
            DropdownMenuItem(value: 'shopify', child: Text('Shopify')),
            DropdownMenuItem(value: 'generic_ecommerce', child: Text('Generic Ecommerce')),
          ],
          onChanged: (v) => setState(() => _marketplace = v ?? 'amazon_india'),
        ),
        const SizedBox(height: 14),
        const Text('Preferred Initial Image Count', style: TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        SegmentedButton<int>(
          segments: const [
            ButtonSegment(value: 3, label: Text('3 Images')),
            ButtonSegment(value: 4, label: Text('4 Images')),
            ButtonSegment(value: 5, label: Text('5 Images')),
          ],
          selected: {_preferredCount},
          onSelectionChanged: (v) => setState(() => _preferredCount = v.first),
        ),
        if (_templates.isNotEmpty) ...[
          const SizedBox(height: 14),
          DropdownButtonFormField<String?>(
            initialValue: _selectedTemplateId,
            decoration: const InputDecoration(labelText: 'Or Reuse Saved Workflow Template', border: OutlineInputBorder()),
            items: [
              const DropdownMenuItem<String?>(value: null, child: Text('Auto-suggest by category')),
              ..._templates.map((t) => DropdownMenuItem<String?>(value: t.id, child: Text(t.name))),
            ],
            onChanged: (v) => setState(() => _selectedTemplateId = v),
          ),
        ],
        const SizedBox(height: 22),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF111111),
            padding: const EdgeInsets.symmetric(vertical: 15),
          ),
          onPressed: _createWorkflow,
          child: const Text('Build Image Workflow'),
        ),
      ],
    );
  }

  Widget _buildWorkflowBuilder(WorkflowProject proj) {
    final approvedCount = proj.slots.where((s) => s.status == 'approved').length;
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          color: const Color(0xFFF6F6F6),
          child: Text(
            '${proj.category} · ${proj.marketplace.replaceAll('_', ' ').toUpperCase()} · $approvedCount/${proj.slots.length} approved',
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5),
          ),
        ),
        Expanded(
          child: _reorderMode
              ? ReorderableListView.builder(
                  itemCount: proj.slots.length,
                  onReorder: (oldIdx, newIdx) async {
                    if (newIdx > oldIdx) newIdx -= 1;
                    final copy = List<WorkflowSlot>.from(proj.slots);
                    final item = copy.removeAt(oldIdx);
                    copy.insert(newIdx, item);
                    final u = await _service.reorderSlots(proj.id, copy.map((e) => e.id).toList());
                    setState(() => _project = u);
                  },
                  itemBuilder: (_, i) => ListTile(
                    key: ValueKey(proj.slots[i].id),
                    leading: Text('${i + 1}'.padLeft(2, '0')),
                    title: Text(proj.slots[i].title),
                    trailing: const Icon(Icons.drag_handle),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(14),
                  itemCount: proj.slots.length + 1,
                  itemBuilder: (_, idx) {
                    if (idx == proj.slots.length) {
                      return OutlinedButton.icon(
                        onPressed: () async {
                          final u = await _service.addSlot(
                            projectId: proj.id,
                            role: 'alternate_angle',
                            title: 'Additional Product View',
                          );
                          setState(() => _project = u);
                        },
                        icon: const Icon(Icons.add),
                        label: const Text('Add Image Slot'),
                      );
                    }
                    final slot = proj.slots[idx];
                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFE3E3E3)),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 68,
                            height: 68,
                            decoration: BoxDecoration(
                              color: const Color(0xFFF5F5F5),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: slot.displayUrl == null
                                ? const Icon(Icons.camera_alt_outlined, color: Color(0xFF777777))
                                : ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: Image.network(_service.resolveUrl(slot.displayUrl), fit: BoxFit.cover),
                                  ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${(slot.sequence + 1).toString().padLeft(2, '0')} · ${slot.title}',
                                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  slot.captureInstructions.angle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 12, color: Color(0xFF666666)),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  slot.status.replaceAll('_', ' ').toUpperCase(),
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: slot.status == 'approved'
                                        ? const Color(0xFF2E6F40)
                                        : (slot.status.contains('failed')
                                            ? const Color(0xFFB3261E)
                                            : const Color(0xFF555555)),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Column(
                            children: [
                              IconButton(
                                tooltip: 'Capture / Retake',
                                icon: const Icon(Icons.camera_alt_outlined),
                                onPressed: () => _openGuidedCapture(slot),
                              ),
                              if (slot.originalUrl != null)
                                IconButton(
                                  tooltip: 'Edit & Approve',
                                  icon: const Icon(Icons.tune_outlined),
                                  onPressed: () => _openSlotEditorSheet(slot),
                                )
                              else
                                IconButton(
                                  tooltip: 'Remove Slot',
                                  icon: const Icon(Icons.delete_outline, size: 20),
                                  onPressed: () async {
                                    final u = await _service.deleteSlot(proj.id, slot.id);
                                    setState(() => _project = u);
                                  },
                                ),
                            ],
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
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _completeAndExport(draft: true),
                    child: const Text('Save Draft'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: const Color(0xFF111111)),
                    onPressed: () => _completeAndExport(draft: false),
                    child: const Text('Approve & Continue'),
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
