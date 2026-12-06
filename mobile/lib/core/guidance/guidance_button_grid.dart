import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';

class GuideGridItem {
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  const GuideGridItem({
    required this.label,
    required this.icon,
    required this.onTap,
  });
}

/// Responsive 3-column rectangular button grid (e.g. 3 top + 3 bottom).
class GuidanceButtonGrid extends StatelessWidget {
  final List<GuideGridItem> items;
  final int columns;

  const GuidanceButtonGrid({
    super.key,
    required this.items,
    this.columns = 3,
  });

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();

    final rows = <Widget>[];
    for (var i = 0; i < items.length; i += columns) {
      final chunk = items.sublist(
        i,
        (i + columns) > items.length ? items.length : (i + columns),
      );
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var col = 0; col < columns; col++) ...[
                if (col > 0) const SizedBox(width: 8),
                if (col < chunk.length)
                  Expanded(child: _RectGuideButton(item: chunk[col]))
                else
                  const Expanded(child: SizedBox.shrink()),
              ],
            ],
          ),
        ),
      );
      if (i + columns < items.length) {
        rows.add(const SizedBox(height: 8));
      }
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: rows,
    );
  }
}

class _RectGuideButton extends StatelessWidget {
  final GuideGridItem item;
  const _RectGuideButton({required this.item});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.cream,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: item.onTap,
        borderRadius: BorderRadius.circular(14),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 66),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(item.icon, size: 20, color: AppColors.terracotta),
                const SizedBox(height: 5),
                Text(
                  item.label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    height: 1.15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.charcoal,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
