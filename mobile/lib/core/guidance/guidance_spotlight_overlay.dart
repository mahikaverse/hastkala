import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import 'screen_context.dart';

/// Non-blocking visual spotlight & tooltip overlay for highlighting
/// actual buttons/sections on the active screen.
class GuidanceSpotlightOverlay extends StatefulWidget {
  const GuidanceSpotlightOverlay({super.key});

  @override
  State<GuidanceSpotlightOverlay> createState() =>
      _GuidanceSpotlightOverlayState();
}

class _GuidanceSpotlightOverlayState extends State<GuidanceSpotlightOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;
  final ScreenContextController _ctx = ScreenContextController();

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  Rect? _resolveRect(GlobalKey key) {
    final targetCtx = key.currentContext;
    if (targetCtx == null) return null;
    final renderObj = targetCtx.findRenderObject();
    if (renderObj is! RenderBox || !renderObj.hasSize) return null;
    final offset = renderObj.localToGlobal(Offset.zero);
    return offset & renderObj.size;
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<GuidanceHighlight?>(
      valueListenable: _ctx.highlightNotifier,
      builder: (context, highlight, _) {
        if (highlight == null) return const SizedBox.shrink();
        final rect = _resolveRect(highlight.targetKey);
        if (rect == null) return const SizedBox.shrink();

        final size = MediaQuery.of(context).size;
        final showAbove = rect.top > size.height * 0.48;
        final tooltipTop = showAbove
            ? (rect.top - 96).clamp(48.0, size.height - 160)
            : (rect.bottom + 14).clamp(48.0, size.height - 160);

        return Stack(
          children: [
            // Pulsing spotlight border (does NOT block user taps on target)
            Positioned(
              left: (rect.left - 6).clamp(4.0, size.width - 20),
              top: (rect.top - 6).clamp(4.0, size.height - 20),
              width: rect.width + 12,
              height: rect.height + 12,
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _pulse,
                  builder: (_, _) {
                    final alpha = 0.55 + (_pulse.value * 0.45);
                    return Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AppColors.terracotta.withValues(alpha: alpha),
                          width: 3,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.mustardGold.withValues(
                              alpha: 0.35 * _pulse.value,
                            ),
                            blurRadius: 16,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
            // Tooltip banner with dismiss button
            Positioned(
              left: 16,
              right: 16,
              top: tooltipTop,
              child: Material(
                color: Colors.transparent,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.brown,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.mustardGold, width: 1.5),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.22),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Icon(
                        showAbove
                            ? Icons.arrow_downward_rounded
                            : Icons.arrow_upward_rounded,
                        color: AppColors.mustardGold,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              highlight.label,
                              style: const TextStyle(
                                color: AppColors.mustardGold,
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              highlight.message,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.cream,
                                fontSize: 12,
                                height: 1.3,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.close_rounded,
                          color: AppColors.cream,
                          size: 18,
                        ),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 28,
                          minHeight: 28,
                        ),
                        onPressed: _ctx.clearHighlight,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
