import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/widgets/adaptive_product_image.dart';
import '../models/product_studio_models.dart';
import '../services/product_studio_service.dart';
import 'product_studio_editor_screen.dart';

class ProductStudioWorkspaceScreen extends StatefulWidget {
  final String? initialProjectId;
  const ProductStudioWorkspaceScreen({super.key, this.initialProjectId});

  @override
  State<ProductStudioWorkspaceScreen> createState() => _ProductStudioWorkspaceScreenState();
}

class _ProductStudioWorkspaceScreenState extends State<ProductStudioWorkspaceScreen> {
  final _service = ProductStudioService();
  final _picker = ImagePicker();

  StudioProject? _project;
  String _marketplace = 'amazon_india';
  bool _loading = false;
  bool _generating = false;
  bool _reorderMode = false;
  String? _statusText;
  double _jobProgress = 0;

  @override
  void initState() {
    super.initState();
    if (widget.initialProjectId != null) {
      _loadProject(widget.initialProjectId!);
    }
  }

  Future<void> _loadProject(String projectId) async {
    setState(() => _loading = true);
    try {
      final p = await _service.getProject(projectId);
      if (!mounted) return;
      setState(() {
        _project = p;
        _marketplace = p.marketplace;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      _toast('Could not load project: $e');
    }
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _pickAndUpload({bool fromCamera = false}) async {
    final List<String> paths = [];
    if (fromCamera) {
      final x = await _picker.pickImage(source: ImageSource.camera, imageQuality: 95);
      if (x != null) paths.add(x.path);
    } else {
      final list = await _picker.pickMultiImage(imageQuality: 95, limit: 10);
      paths.addAll(list.map((e) => e.path));
    }
    if (paths.isEmpty) return;

    setState(() {
      _loading = true;
      _statusText = 'Uploading ${paths.length} photo(s) & running AI analysis...';
    });

    try {
      final uploaded = await _service.uploadImages(
        filePaths: paths,
        projectId: _project?.id,
        marketplace: _marketplace,
        category: _project?.category ?? 'handicrafts',
      );
      final analysed = await _service.analyzeProject(uploaded.id);
      if (!mounted) return;
      setState(() {
        _project = analysed;
        _loading = false;
        _statusText = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _statusText = null;
      });
      _toast('Upload/analysis failed: $e');
    }
  }

  Future<void> _generateAll({List<String>? imageIds}) async {
    final proj = _project;
    if (proj == null) return;
    setState(() {
      _generating = true;
      _jobProgress = 0.05;
      _statusText = 'Generating marketplace-ready images...';
    });
    try {
      await _service.assignRoles(
        projectId: proj.id,
        marketplace: _marketplace,
        category: proj.category,
        assignments: proj.images
            .map((c) => {'image_id': c.id, 'role': c.role, 'custom_label': c.customLabel})
            .toList(),
        verifiedFacts: proj.verifiedFacts,
      );
      final jobId = await _service.startGenerate(proj.id, imageIds: imageIds);
      for (int i = 0; i < 60; i++) {
        await Future.delayed(const Duration(seconds: 2));
        final job = await _service.getJobStatus(jobId);
        final latest = await _service.getProject(proj.id);
        if (!mounted) return;
        setState(() {
          _project = latest;
          _jobProgress = ((job['progress'] as num?)?.toDouble() ?? 0) / 100.0;
        });
        if (job['status'] == 'completed' || job['status'] == 'failed') break;
      }
    } catch (e) {
      _toast('Generation error: $e');
    } finally {
      if (mounted) {
        setState(() {
          _generating = false;
          _statusText = null;
        });
      }
    }
  }

  Future<void> _openEditor(StudioImageCard card) async {
    final proj = _project;
    if (proj == null) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProductStudioEditorScreen(
          projectId: proj.id,
          initialCard: card,
          marketplace: _marketplace,
          verifiedFacts: proj.verifiedFacts,
        ),
      ),
    );
    await _loadProject(proj.id);
  }

  Future<void> _addSlotDialog() async {
    final proj = _project;
    if (proj == null || proj.images.isEmpty) return;
    String selectedRole = 'alternate_angle';
    final customCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          backgroundColor: Colors.white,
          title: const Text('Add Image Slot'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: selectedRole,
                decoration: const InputDecoration(labelText: 'Image Role'),
                items: StudioImageCard.roleLabels.entries
                    .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value)))
                    .toList(),
                onChanged: (v) => setS(() => selectedRole = v ?? 'alternate_angle'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: customCtrl,
                decoration: const InputDecoration(labelText: 'Custom Label (optional)'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF111111)),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Add Slot'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;

    try {
      final updated = await _service.addImageSlot(
        projectId: proj.id,
        role: selectedRole,
        sourceImageId: proj.images.first.id,
        customLabel: customCtrl.text.trim().isEmpty ? null : customCtrl.text.trim(),
      );
      setState(() => _project = updated);
    } catch (e) {
      _toast('Could not add slot: $e');
    }
  }

  Future<void> _editVerifiedFactsDialog() async {
    final proj = _project;
    if (proj == null) return;
    final f = proj.verifiedFacts;
    final lCtrl = TextEditingController(text: f.lengthCm?.toString() ?? '');
    final wCtrl = TextEditingController(text: f.widthCm?.toString() ?? '');
    final hCtrl = TextEditingController(text: f.heightCm?.toString() ?? '');
    final wtCtrl = TextEditingController(text: f.weightGrams?.toString() ?? '');
    final pkgCtrl = TextEditingController(text: f.packageContents.join(', '));
    final usageCtrl = TextEditingController(text: f.usageInstructions.join(', '));

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        title: const Text('Verified Product Facts'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Enter actual measurements & box contents. AI never invents dimensions.',
                style: TextStyle(fontSize: 12, color: Color(0xFF555555)),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: TextField(controller: lCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Length (cm)'))),
                  const SizedBox(width: 8),
                  Expanded(child: TextField(controller: wCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Width (cm)'))),
                  const SizedBox(width: 8),
                  Expanded(child: TextField(controller: hCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Height (cm)'))),
                ],
              ),
              TextField(controller: wtCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Weight (grams)')),
              TextField(controller: pkgCtrl, decoration: const InputDecoration(labelText: 'Package Contents (comma-separated)')),
              TextField(controller: usageCtrl, decoration: const InputDecoration(labelText: 'Usage / Care (comma-separated)')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFF111111)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Save Facts'),
          ),
        ],
      ),
    );
    if (saved != true) return;

    f.lengthCm = double.tryParse(lCtrl.text.trim());
    f.widthCm = double.tryParse(wCtrl.text.trim());
    f.heightCm = double.tryParse(hCtrl.text.trim());
    f.weightGrams = double.tryParse(wtCtrl.text.trim());
    f.packageContents = pkgCtrl.text.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    f.usageInstructions = usageCtrl.text.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

    final updated = await _service.assignRoles(
      projectId: proj.id,
      marketplace: _marketplace,
      category: proj.category,
      assignments: proj.images.map((c) => {'image_id': c.id, 'role': c.role}).toList(),
      verifiedFacts: f,
    );
    setState(() => _project = updated);
  }

  Future<void> _exportZip({bool force = false}) async {
    final proj = _project;
    if (proj == null) return;
    try {
      final zipFile = await _service.downloadExportZip(proj.id, force: force);
      await Share.shareXFiles([XFile(zipFile.path)], text: 'HastKala Marketplace Product Export');
    } on StudioExportConflictException catch (ce) {
      if (!mounted) return;
      final proceed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: Colors.white,
          title: const Text('Compliance Warnings Detected'),
          content: Text('${ce.message}\n\n${ce.hardFailures.length} image(s) have hard compliance failures. Export anyway?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Review Images')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFFB3261E)),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Export Anyway'),
            ),
          ],
        ),
      );
      if (proceed == true) await _exportZip(force: true);
    } catch (e) {
      _toast('Export failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final proj = _project;
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF111111),
        elevation: 0,
        surfaceTintColor: Colors.white,
        title: const Text('Product Photography Studio', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
        actions: [
          if (proj != null) ...[
            IconButton(
              tooltip: _reorderMode ? 'Done Reordering' : 'Reorder Cards',
              onPressed: () => setState(() => _reorderMode = !_reorderMode),
              icon: Icon(_reorderMode ? Icons.check_rounded : Icons.swap_vert_rounded),
            ),
            IconButton(
              tooltip: 'Export ZIP',
              onPressed: () => _exportZip(),
              icon: const Icon(Icons.archive_outlined),
            ),
          ],
        ],
      ),
      body: Column(
        children: [
          _buildTopToolbar(),
          if (_generating)
            LinearProgressIndicator(value: _jobProgress > 0 ? _jobProgress : null, color: const Color(0xFF111111)),
          Expanded(
            child: _loading
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CircularProgressIndicator(color: Color(0xFF111111), strokeWidth: 2.5),
                        const SizedBox(height: 12),
                        Text(_statusText ?? 'Loading...'),
                      ],
                    ),
                  )
                : (proj == null || proj.images.isEmpty ? _buildEmptyState() : _buildWorkspace(proj)),
          ),
        ],
      ),
    );
  }

  Widget _buildTopToolbar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: const BoxDecoration(
        color: Color(0xFFF6F6F6),
        border: Border(bottom: BorderSide(color: Color(0xFFE5E5E5))),
      ),
      child: Row(
        children: [
          Expanded(
            child: DropdownButtonFormField<String>(
              initialValue: _marketplace,
              isDense: true,
              decoration: InputDecoration(
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Color(0xFFE0E0E0))),
              ),
              items: const [
                DropdownMenuItem(value: 'amazon_india', child: Text('Amazon India', style: TextStyle(fontSize: 13))),
                DropdownMenuItem(value: 'flipkart', child: Text('Flipkart', style: TextStyle(fontSize: 13))),
                DropdownMenuItem(value: 'shopify', child: Text('Shopify', style: TextStyle(fontSize: 13))),
                DropdownMenuItem(value: 'generic_ecommerce', child: Text('Generic Ecommerce', style: TextStyle(fontSize: 13))),
              ],
              onChanged: (v) => setState(() => _marketplace = v ?? 'amazon_india'),
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF111111),
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: _project == null ? null : _editVerifiedFactsDialog,
            child: const Text('Specs', style: TextStyle(fontSize: 13)),
          ),
          const SizedBox(width: 8),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF111111),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: _project == null || _generating ? null : () => _generateAll(),
            child: const Text('Generate All', style: TextStyle(fontSize: 13)),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(color: const Color(0xFFF4F4F4), borderRadius: BorderRadius.circular(16)),
              child: const Icon(Icons.auto_awesome_mosaic_outlined, size: 44, color: Color(0xFF111111)),
            ),
            const SizedBox(height: 16),
            const Text(
              'Upload once. Create marketplace-ready images.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            const Text(
              'Select 1–10 product photos. AI analyses angles, suggests roles, and lets you edit every image independently.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: Color(0xFF666666)),
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: const Color(0xFF111111)),
                  onPressed: () => _pickAndUpload(fromCamera: false),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: const Text('Pick Photos (1–10)'),
                ),
                const SizedBox(width: 10),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFF111111)),
                  onPressed: () => _pickAndUpload(fromCamera: true),
                  icon: const Icon(Icons.camera_alt_outlined),
                  label: const Text('Camera'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWorkspace(StudioProject proj) {
    if (_reorderMode) {
      return ReorderableListView.builder(
        padding: const EdgeInsets.all(14),
        itemCount: proj.images.length,
        onReorder: (oldIdx, newIdx) async {
          if (newIdx > oldIdx) newIdx -= 1;
          final list = List<StudioImageCard>.from(proj.images);
          final moved = list.removeAt(oldIdx);
          list.insert(newIdx, moved);
          final updated = await _service.reorderImages(proj.id, list.map((e) => e.id).toList());
          setState(() => _project = updated);
        },
        itemBuilder: (_, idx) {
          final card = proj.images[idx];
          return ListTile(
            key: ValueKey(card.id),
            leading: Text('${idx + 1}'.padLeft(2, '0'), style: const TextStyle(fontWeight: FontWeight.w700)),
            title: Text(card.roleDisplayName),
            subtitle: Text(card.status),
            trailing: const Icon(Icons.drag_handle_rounded),
          );
        },
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth >= 900 ? 3 : (constraints.maxWidth >= 560 ? 2 : 1);
        return GridView.builder(
          padding: const EdgeInsets.all(14),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cols,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: cols == 1 ? 1.18 : 0.84,
          ),
          itemCount: proj.images.length + 1,
          itemBuilder: (_, idx) {
            if (idx == proj.images.length) return _buildAddPlusCard();
            return _buildImageCard(proj, proj.images[idx]);
          },
        );
      },
    );
  }

  Widget _buildAddPlusCard() {
    return InkWell(
      onTap: _addSlotDialog,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFFF8F8F8),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFD9D9D9), width: 1.5),
        ),
        child: const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.add_circle_outline_rounded, size: 36, color: Color(0xFF111111)),
              SizedBox(height: 8),
              Text('Add Image Slot', style: TextStyle(fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildImageCard(StudioProject proj, StudioImageCard card) {
    final imgUrl = _service.resolveUrl(card.displayUrl);
    final valStatus = card.validationResult?.status;
    final valColor = valStatus == 'ready_for_review'
        ? const Color(0xFF2E6F40)
        : (valStatus == 'hard_failure' ? const Color(0xFFB3261E) : const Color(0xFF6B6B6B));

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE3E3E3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: InkWell(
              onTap: () => _openEditor(card),
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(11)),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Container(
                      color: const Color(0xFFF6F6F6),
                      child: imgUrl.isEmpty
                          ? const Icon(Icons.image_outlined)
                          : AdaptiveProductImage(
                              productId: card.id,
                              imageUrl: imgUrl,
                              fit: BoxFit.contain,
                            ),
                    ),
                    Positioned(
                      top: 8,
                      left: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFF111111),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '${card.position + 1}'.padLeft(2, '0'),
                          style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: valColor.withValues(alpha: 0.4)),
                        ),
                        child: Text(
                          card.status.toUpperCase(),
                          style: TextStyle(color: valColor, fontSize: 10, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(card.roleDisplayName, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                if (card.errorMessage != null)
                  Text(card.errorMessage!, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Color(0xFFB3261E), fontSize: 11)),
                Row(
                  children: [
                    TextButton.icon(
                      onPressed: () => _openEditor(card),
                      icon: const Icon(Icons.edit_outlined, size: 15),
                      label: const Text('Edit', style: TextStyle(fontSize: 12)),
                    ),
                    TextButton.icon(
                      onPressed: () => _generateAll(imageIds: [card.id]),
                      icon: const Icon(Icons.refresh_rounded, size: 15),
                      label: const Text('Regen', style: TextStyle(fontSize: 12)),
                    ),
                    const Spacer(),
                    IconButton(
                      tooltip: 'Duplicate',
                      icon: const Icon(Icons.copy_outlined, size: 17),
                      onPressed: () async {
                        final u = await _service.addImageSlot(
                          projectId: proj.id,
                          role: card.role,
                          sourceImageId: card.id,
                        );
                        setState(() => _project = u);
                      },
                    ),
                    IconButton(
                      tooltip: 'Delete',
                      icon: const Icon(Icons.delete_outline, size: 17),
                      onPressed: () async {
                        final u = await _service.deleteImage(card.id, proj.id);
                        setState(() => _project = u);
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
