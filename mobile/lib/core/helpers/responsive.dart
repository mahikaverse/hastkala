import 'package:flutter/material.dart';

/// Design baseline the UI was authored against (iPhone 14-ish logical size).
const double kDesignWidth = 390;
const double kDesignHeight = 844;

/// Below this the app is treated as a small phone.
const double kSmallBreakpoint = 360;

/// Phones are < 600dp, tablets < 1024dp, desktop >= 1024dp (Material spec).
const double kTabletBreakpoint = 600;
const double kDesktopBreakpoint = 1024;

/// Content wider than this gets centred instead of stretching (avoids the
/// "tablet looks like a stretched phone" problem).
const double kMaxContentWidth = 640;

/// Context extensions that make it trivial to build responsive layouts.
extension ResponsiveContext on BuildContext {
  Size get screen => MediaQuery.sizeOf(this);

  double get screenWidth => screen.width;
  double get screenHeight => screen.height;

  double get safeTop => MediaQuery.of(this).padding.top;
  double get safeBottom => MediaQuery.of(this).padding.bottom;

  bool get isSmallPhone => screenWidth < kSmallBreakpoint;
  bool get isPhone => screenWidth < kTabletBreakpoint;
  bool get isTablet =>
      screenWidth >= kTabletBreakpoint && screenWidth < kDesktopBreakpoint;
  bool get isDesktop => screenWidth >= kDesktopBreakpoint;
  bool get isWide => screenWidth >= kTabletBreakpoint;

  bool get isLandscape =>
      MediaQuery.of(this).orientation == Orientation.landscape;
  bool get isPortrait =>
      MediaQuery.of(this).orientation == Orientation.portrait;

  /// Scale a design-px value against the real screen width.
  double sw(double px) => px * screenWidth / kDesignWidth;

  /// Scale a design-px value against the real screen height.
  double sh(double px) => px * screenHeight / kDesignHeight;

  /// Font size that gently scales with the device without blowing up on
  /// tablets (clamped so text never gets silly).
  double fs(double px) {
    final scale = (screenWidth / kDesignWidth).clamp(0.9, 1.18);
    return px * scale;
  }

  /// Horizontal page padding that tightens up on small phones and grows a
  /// little on tablets.
  double get hPadding {
    if (isSmallPhone) return 14;
    if (isTablet || isDesktop) return 32;
    return 20;
  }

  EdgeInsets get pagePadding =>
      EdgeInsets.symmetric(horizontal: hPadding, vertical: 16);

  /// Number of grid columns for the available width. Keeps product/category
  /// grids sensible from a 320px phone up to a desktop window.
  int gridColumns({
    double itemWidth = 170,
    int min = 2,
    int max = 5,
  }) {
    final cols = (screenWidth / itemWidth).floor();
    return cols.clamp(min, max);
  }
}

/// Static helpers for places without a `BuildContext` handy.
abstract final class Responsive {
  static bool isWide(double width) => width >= kTabletBreakpoint;
  static bool isDesktop(double width) => width >= kDesktopBreakpoint;

  static double scale(double px, double width) =>
      px * width / kDesignWidth;

  static int columns(double width, {double itemWidth = 170, int min = 2, int max = 5}) =>
      (width / itemWidth).floor().clamp(min, max);
}

/// Gives the child the available width so layouts can branch on breakpoints.
///
/// ```dart
/// ResponsiveBuilder(
///   builder: (context, constraints, child) {
///     final crossAxisCount = constraints.maxWidth >= 900 ? 4 : 2;
///     return GridView(...);
///   },
/// )
/// ```
class ResponsiveBuilder extends StatelessWidget {
  const ResponsiveBuilder({super.key, required this.builder, this.child});

  final Widget Function(BuildContext context, BoxConstraints constraints, Widget? child)
      builder;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => builder(context, constraints, child),
    );
  }
}

/// Constrains content to [kMaxContentWidth] and centres it on tablets and
/// desktops while leaving phones untouched.
///
/// Use it around a whole screen body when the layout is phone-first.
class ConstrainedContent extends StatelessWidget {
  const ConstrainedContent({super.key, required this.child, this.maxWidth = kMaxContentWidth});

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    if (!context.isWide) return child;
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}

/// App-level shell: caps the visible app width on very wide windows so every
/// page stays readable, and fills the leftover space with the background.
class ResponsiveShell extends StatelessWidget {
  const ResponsiveShell({super.key, required this.child, this.maxWidth = kMaxContentWidth});

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth <= maxWidth) return child;
        return ColoredBox(
          color: const Color(0xFFF5F4F7),
          child: Center(
            child: Container(
              width: maxWidth,
              decoration: BoxDecoration(
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.18),
                    blurRadius: 40,
                    offset: const Offset(0, 0),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: child,
            ),
          ),
        );
      },
    );
  }
}
