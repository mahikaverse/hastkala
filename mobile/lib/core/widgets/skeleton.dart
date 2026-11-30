import 'package:flutter/scheduler.dart';
import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';

/// Shared ticker that drives every shimmer effect in the app.
///
/// A single ticker is used for all [Shimmer] widgets so we never pay the
/// cost of one animation controller per skeleton box. The ticker only runs
/// while at least one shimmer is mounted.
class ShimmerScope {
  ShimmerScope._();
  static final ShimmerScope instance = ShimmerScope._();

  static const Duration duration = Duration(milliseconds: 1400);

  final ValueNotifier<double> value = ValueNotifier<double>(0);
  Ticker? _ticker;
  int _refs = 0;

  void acquire() {
    _refs++;
    if (_ticker == null) {
      _ticker = Ticker(_onTick, debugLabel: 'rackai.shimmer')..start();
    }
  }

  void release() {
    _refs--;
    if (_refs <= 0) {
      _refs = 0;
      _ticker?.dispose();
      _ticker = null;
      value.value = 0;
    }
  }

  void _onTick(Duration elapsed) {
    value.value = (elapsed.inMilliseconds % duration.inMilliseconds) /
        duration.inMilliseconds;
  }
}

/// Applies a moving highlight sweep across [child].
///
/// Wrap any static placeholder in this to give it a skeleton shimmer.
class Shimmer extends StatefulWidget {
  const Shimmer({
    super.key,
    required this.child,
    this.enabled = true,
    this.baseColor,
    this.highlightColor,
    this.period,
  });

  final Widget child;
  final bool enabled;
  final Color? baseColor;
  final Color? highlightColor;
  final Duration? period;

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> {
  bool _registered = false;

  @override
  void initState() {
    super.initState();
    if (widget.enabled) _register();
  }

  @override
  void didUpdateWidget(Shimmer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.enabled && !_registered) {
      _register();
    } else if (!widget.enabled && _registered) {
      _registered = false;
      ShimmerScope.instance.release();
    }
  }

  void _register() {
    _registered = true;
    ShimmerScope.instance.acquire();
  }

  @override
  void dispose() {
    if (_registered) ShimmerScope.instance.release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;

    final base = widget.baseColor ?? AppColors.hudson;
    final highlight = widget.highlightColor ?? AppColors.frenchPorcelain;

    return ValueListenableBuilder<double>(
      valueListenable: ShimmerScope.instance.value,
      child: widget.child,
      builder: (context, t, child) {
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) {
            // Highlight travels from fully off-screen left to fully
            // off-screen right as t goes 0 -> 1.
            final beginX = -3.0 + 4.0 * t;
            return LinearGradient(
              begin: Alignment(beginX, 0),
              end: Alignment(beginX + 2.0, 0),
              colors: [base, highlight, base],
              stops: const [0.0, 0.5, 1.0],
            ).createShader(bounds);
          },
          child: child,
        );
      },
    );
  }
}

/// A shimmering rounded rectangle - the base skeleton building block.
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({
    super.key,
    this.width,
    this.height,
    this.radius = 8,
    this.margin,
    this.padding,
    this.child,
  });

  final double? width;
  final double? height;
  final double radius;
  final EdgeInsetsGeometry? margin;
  final EdgeInsetsGeometry? padding;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.hudson,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: child,
    );
  }
}

/// A shimmering circle (avatar / icon placeholder).
class SkeletonCircle extends StatelessWidget {
  const SkeletonCircle({super.key, this.size = 48, this.margin});

  final double size;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      margin: margin,
      decoration: const BoxDecoration(
        color: AppColors.hudson,
        shape: BoxShape.circle,
      ),
    );
  }
}

/// One or more shimmering text lines.
class SkeletonText extends StatelessWidget {
  const SkeletonText({
    super.key,
    this.lines = 1,
    this.width,
    this.height = 12,
    this.spacing = 8,
    this.radius = 4,
    this.lastLineWidth,
  });

  final int lines;
  final double? width;
  final double height;
  final double spacing;
  final double radius;
  final double? lastLineWidth;

  @override
  Widget build(BuildContext context) {
    if (lines <= 1) {
      return SkeletonBox(width: width, height: height, radius: radius);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: List.generate(lines, (i) {
        final isLast = i == lines - 1;
        return Padding(
          padding: EdgeInsets.only(top: i == 0 ? 0 : spacing),
          child: SkeletonBox(
            width: isLast ? (lastLineWidth ?? (width == null ? null : width! * 0.6)) : width,
            height: height,
            radius: radius,
          ),
        );
      }),
    );
  }
}

/// Avatar + two text lines - matches a typical list row.
class SkeletonListTile extends StatelessWidget {
  const SkeletonListTile({
    super.key,
    this.avatarSize = 52,
    this.titleWidth = 140,
    this.subtitleWidth = 200,
    this.padding = const EdgeInsets.symmetric(vertical: 10),
    this.trailing = false,
  });

  final double avatarSize;
  final double titleWidth;
  final double subtitleWidth;
  final EdgeInsets padding;
  final bool trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(
        children: [
          SkeletonCircle(size: avatarSize),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonBox(width: titleWidth, height: 14, radius: 4),
                const SizedBox(height: 8),
                SkeletonBox(width: subtitleWidth, height: 11, radius: 4),
              ],
            ),
          ),
          if (trailing) ...[
            const SizedBox(width: 12),
            SkeletonBox(width: 48, height: 14, radius: 4),
          ],
        ],
      ),
    );
  }
}

/// Image + title + price/meta lines - matches a product grid card.
class SkeletonProductCard extends StatelessWidget {
  const SkeletonProductCard({
    super.key,
    this.imageHeight = 130,
    this.showPrice = true,
    this.radius = 14,
  });

  final double imageHeight;
  final bool showPrice;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SkeletonBox(width: double.infinity, height: imageHeight, radius: 0),
          Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SkeletonBox(width: double.infinity, height: 13, radius: 4),
                const SizedBox(height: 8),
                const SkeletonBox(width: 70, height: 10, radius: 4),
                if (showPrice) ...[
                  const SizedBox(height: 10),
                  const SkeletonBox(width: 56, height: 15, radius: 4),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A shimmering card shell with configurable content.
class SkeletonCard extends StatelessWidget {
  const SkeletonCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.margin = const EdgeInsets.only(bottom: 12),
    this.radius = 14,
    this.color,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double radius;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? AppColors.surface,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: child,
    );
  }
}

// ─── COMPOSED PRESETS ────────────────────────────────────────────────────────

/// Vertical stack of list rows - use while a list loads.
class SkeletonListView extends StatelessWidget {
  const SkeletonListView({
    super.key,
    this.count = 5,
    this.item,
    this.padding = const EdgeInsets.symmetric(horizontal: 20),
    this.physics,
    this.scrollable = true,
    this.shrinkWrap = true,
  });

  final int count;
  final Widget Function(int index)? item;
  final EdgeInsetsGeometry padding;
  final ScrollPhysics? physics;
  final bool scrollable;
  final bool shrinkWrap;

  @override
  Widget build(BuildContext context) {
    final children = List.generate(
      count,
      (i) => item?.call(i) ?? const SkeletonListTile(),
    );

    if (!scrollable) {
      return Padding(padding: padding, child: Column(children: children));
    }

    return ListView.builder(
      padding: padding,
      shrinkWrap: shrinkWrap,
      physics: physics ?? const NeverScrollableScrollPhysics(),
      itemCount: count,
      itemBuilder: (context, i) => children[i],
    );
  }
}

/// Responsive product grid placeholder.
class SkeletonProductGrid extends StatelessWidget {
  const SkeletonProductGrid({
    super.key,
    this.count = 6,
    this.childAspectRatio = 0.68,
    this.padding = const EdgeInsets.symmetric(horizontal: 20),
    this.physics,
  });

  final int count;
  final double childAspectRatio;
  final EdgeInsetsGeometry padding;
  final ScrollPhysics? physics;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding: padding,
      physics: physics ?? const NeverScrollableScrollPhysics(),
      shrinkWrap: true,
      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 220,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: childAspectRatio,
      ),
      itemCount: count,
      itemBuilder: (context, i) => const SkeletonProductCard(),
    );
  }
}

/// Header block with back button, title and action icons.
class SkeletonAppBar extends StatelessWidget {
  const SkeletonAppBar({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
      child: Row(
        children: [
          SkeletonBox(width: 40, height: 40, radius: 12),
          const SizedBox(width: 12),
          const Expanded(child: SkeletonBox(width: 150, height: 18, radius: 6)),
          const SizedBox(width: 12),
          SkeletonBox(width: 40, height: 40, radius: 12),
        ],
      ),
    );
  }
}

/// Full-page placeholder with a shimmering bar, title and body blocks.
class SkeletonDetailBody extends StatelessWidget {
  const SkeletonDetailBody({super.key, this.imageHeight = 240});

  final double imageHeight;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SkeletonBox(width: double.infinity, height: imageHeight, radius: 0),
        const SizedBox(height: 20),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SkeletonBox(width: 220, height: 22, radius: 6),
              SizedBox(height: 12),
              SkeletonBox(width: 120, height: 16, radius: 6),
              SizedBox(height: 20),
              SkeletonText(lines: 3, width: double.infinity, height: 12, spacing: 10),
              SizedBox(height: 24),
              SkeletonBox(width: double.infinity, height: 96, radius: 14),
              SizedBox(height: 20),
              SkeletonBox(width: 180, height: 18, radius: 6),
            ],
          ),
        ),
      ],
    );
  }
}
