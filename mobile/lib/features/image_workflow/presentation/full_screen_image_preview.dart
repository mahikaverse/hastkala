import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../models/image_workflow_models.dart';
import '../services/image_workflow_service.dart';

/// Full-screen interactive image preview with zoom, Original/Edited comparison,
/// and Edit / Retake-Replace / Use This Image actions.
class FullScreenImagePreview extends StatefulWidget {
  final WorkflowSlot slot;
  final bool isHi;

  const FullScreenImagePreview({
    super.key,
    required this.slot,
    required this.isHi,
  });

  @override
  State<FullScreenImagePreview> createState() => _FullScreenImagePreviewState();
}

class _FullScreenImagePreviewState extends State<FullScreenImagePreview> {
  final _service = ImageWorkflowService();
  bool _showOriginal = false;

  String _roleLabel(String role, bool isHi) {
    switch (role) {
      case 'main_image':
        return isHi ? 'मुख्य फोटो' : 'Main Product';
      case 'package_contents':
        return isHi ? 'फ्री गिफ्ट / साथ में क्या है' : "What's Included / Free Gifts";
      case 'dimensions':
        return isHi ? 'प्रोडक्ट नाप' : 'Dimensions';
      case 'lifestyle':
        return isHi ? 'लाइफस्टाइल सीन' : 'Lifestyle';
      case 'product_details':
        return isHi ? 'टेक्सचर / बारीक विवरण' : 'Texture / Detail';
      default:
        return isHi ? 'अन्य व्यू' : 'Product View';
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.slot;
    final hasProcessed = s.processedUrl != null && s.processedUrl!.isNotEmpty;
    final rawUrl = (_showOriginal || !hasProcessed) ? s.originalUrl : s.processedUrl;
    final url = _service.resolveUrl(rawUrl);

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              s.title,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            Text(
              _roleLabel(s.role, widget.isHi),
              style: TextStyle(fontSize: 11.5, color: Colors.white.withValues(alpha: 0.72)),
            ),
          ],
        ),
        actions: [
          if (hasProcessed)
            TextButton.icon(
              onPressed: () => setState(() => _showOriginal = !_showOriginal),
              icon: Icon(
                _showOriginal ? Icons.auto_awesome : Icons.compare_rounded,
                color: Colors.amberAccent,
                size: 18,
              ),
              label: Text(
                _showOriginal
                    ? (widget.isHi ? 'सुधरी हुई देखें' : 'Edited')
                    : (widget.isHi ? 'असली देखें' : 'Original'),
                style: const TextStyle(color: Colors.amberAccent, fontWeight: FontWeight.w700),
              ),
            ),
        ],
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: url.isEmpty
              ? const Icon(Icons.image_not_supported_outlined, color: Colors.white54, size: 64)
              : InteractiveViewer(
                  minScale: 0.9,
                  maxScale: 5.0,
                  child: Image.network(
                    '$url${url.contains('?') ? '&' : '?'}v=${s.cacheVersion}',
                    key: ValueKey('${url}_${s.cacheVersion}'),
                    fit: BoxFit.contain,
                    width: double.infinity,
                    height: double.infinity,
                  loadingBuilder: (_, child, progress) {
                    if (progress == null) return child;
                    return const Center(
                      child: CircularProgressIndicator(color: Colors.white),
                    );
                  },
                  errorBuilder: (_, __, ___) => Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.broken_image_outlined, color: Colors.white70, size: 52),
                      const SizedBox(height: 8),
                      Text(
                        widget.isHi ? 'फोटो लोड नहीं हो सकी' : 'Could not load preview',
                        style: const TextStyle(color: Colors.white70),
                      ),
                    ],
                    ),
                  ),
                ),
              ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          color: const Color(0xFF161616),
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          child: Row(
            children: [
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Colors.white38),
                ),
                onPressed: () => Navigator.pop(context, 'retake'),
                icon: const Icon(Icons.camera_alt_outlined, size: 17),
                label: Text(widget.isHi ? 'बदलें' : 'Replace'),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.amberAccent,
                  side: const BorderSide(color: Colors.amberAccent),
                ),
                onPressed: () => Navigator.pop(context, 'edit'),
                icon: const Icon(Icons.tune_rounded, size: 17),
                label: Text(widget.isHi ? 'सुधारें' : 'Edit'),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.oliveGreen,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () => Navigator.pop(context, 'use'),
                  icon: const Icon(Icons.check_circle_outline, size: 18),
                  label: Text(
                    widget.isHi ? 'यह फोटो चुनें' : 'Use This Image',
                    overflow: TextOverflow.ellipsis,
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
