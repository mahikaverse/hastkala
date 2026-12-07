import 'dart:math' as math;
import 'package:flutter/material.dart';

class DimensionStyleState {
  String width;
  String height;
  String length;
  String unit;
  String arrowPosition; // 'outside', 'compact', 'inside'
  double arrowLength; // 0.5 to 1.0
  double arrowThickness; // 1.5 to 8.0
  Color arrowColor;
  String labelPosition; // 'center', 'above'
  double fontSize; // 12 to 32
  FontWeight fontWeight;
  Color fontColor;
  bool showLabelBg;
  Color labelBgColor;
  double safeMargin;

  DimensionStyleState({
    this.width = '',
    this.height = '',
    this.length = '',
    this.unit = 'cm',
    this.arrowPosition = 'outside',
    this.arrowLength = 0.85,
    this.arrowThickness = 3.5,
    this.arrowColor = const Color(0xFF1F2937),
    this.labelPosition = 'center',
    this.fontSize = 20.0,
    this.fontWeight = FontWeight.w700,
    this.fontColor = const Color(0xFF111827),
    this.showLabelBg = true,
    this.labelBgColor = const Color(0xFFFFFFFF),
    this.safeMargin = 16.0,
  });

  String _toHex(Color c) {
    final argb = c.toARGB32();
    return '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }

  Map<String, dynamic> toBackendStyle() => {
        'arrow_position': arrowPosition,
        'arrow_length': arrowLength,
        'arrow_thickness': arrowThickness * 1.4,
        'arrow_color': _toHex(arrowColor),
        'label_position': labelPosition,
        'font_size': fontSize * 1.6,
        'font_weight': fontWeight == FontWeight.w700 ? 'bold' : 'normal',
        'font_color': _toHex(fontColor),
        'show_label_bg': showLabelBg,
        'label_bg_color': _toHex(labelBgColor),
      };
}

class DimensionsOverlayPainter extends CustomPainter {
  final DimensionStyleState state;
  final double? productAspectRatio;
  final EdgeInsets productInsets;

  DimensionsOverlayPainter({
    required this.state,
    this.productAspectRatio,
    this.productInsets = const EdgeInsets.fromLTRB(36, 56, 86, 56),
  });

  /// Computes the exact rendered product rectangle inside [canvasSize] using [BoxFit.contain]
  /// within [productInsets], so arrows and labels align to the true product boundary.
  static Rect computeProductRect(
    Size canvasSize,
    EdgeInsets insets,
    double? aspectRatio,
  ) {
    final availW = math.max(40.0, canvasSize.width - insets.horizontal);
    final availH = math.max(40.0, canvasSize.height - insets.vertical);
    final ar = (aspectRatio != null && aspectRatio > 0.05 && aspectRatio < 20.0)
        ? aspectRatio
        : 1.0;

    double pw;
    double ph;
    if (availW / availH > ar) {
      ph = availH;
      pw = ph * ar;
    } else {
      pw = availW;
      ph = pw / ar;
    }
    final left = insets.left + (availW - pw) / 2;
    final top = insets.top + (availH - ph) / 2;
    return Rect.fromLTWH(left, top, pw, ph);
  }

  TextPainter _measureLabel(String text) {
    return TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: state.fontSize,
          fontWeight: state.fontWeight,
          color: state.fontColor,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final pRect = computeProductRect(size, productInsets, productAspectRatio);

    final paint = Paint()
      ..color = state.arrowColor
      ..strokeWidth = state.arrowThickness
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final bool isInside = state.arrowPosition == 'inside';
    final double baseGap = isInside
        ? -14.0
        : (state.arrowPosition == 'compact' ? state.safeMargin * 0.75 : state.safeMargin * 1.25);
    final len = state.arrowLength.clamp(0.5, 1.0);

    if (state.width.trim().isNotEmpty) {
      final labelText = 'W: ${state.width.trim()} ${state.unit}';
      final tp = _measureLabel(labelText);
      final minSafeY = isInside
          ? pRect.bottom + baseGap
          : pRect.bottom + math.max(baseGap, state.safeMargin);
      final maxY = h - tp.height / 2 - 8.0;
      final y = minSafeY.clamp(24.0, math.max(24.0, maxY)).toDouble();
      final span = pRect.width * len;
      final x1 = pRect.center.dx - span / 2;
      final x2 = x1 + span;
      _arrow(canvas, Offset(x1, y), Offset(x2, y), paint);
      _label(
        canvas,
        size,
        pRect,
        tp,
        Offset((x1 + x2) / 2, y),
        side: 'bottom',
        enforceOutside: !isInside,
      );
    }

    if (state.height.trim().isNotEmpty) {
      final labelText = 'H: ${state.height.trim()} ${state.unit}';
      final tp = _measureLabel(labelText);
      final minSafeX = isInside
          ? pRect.right + baseGap
          : pRect.right + math.max(baseGap, state.safeMargin);
      final maxX = w - 18.0;
      final x = minSafeX.clamp(24.0, math.max(24.0, maxX)).toDouble();
      final span = pRect.height * len;
      final y1 = pRect.center.dy - span / 2;
      final y2 = y1 + span;
      _arrow(canvas, Offset(x, y1), Offset(x, y2), paint);
      _label(
        canvas,
        size,
        pRect,
        tp,
        Offset(x, (y1 + y2) / 2),
        side: 'right',
        enforceOutside: !isInside,
      );
    }

    if (state.length.trim().isNotEmpty) {
      final labelText = 'L: ${state.length.trim()} ${state.unit}';
      final tp = _measureLabel(labelText);
      final maxSafeY = isInside
          ? pRect.top - baseGap
          : pRect.top - math.max(baseGap, state.safeMargin);
      final minY = tp.height / 2 + 8.0;
      final y = maxSafeY.clamp(minY, math.max(minY, h - 24.0)).toDouble();
      final span = pRect.width * len * 0.85;
      final x1 = pRect.center.dx - span / 2;
      final x2 = x1 + span;
      _arrow(canvas, Offset(x1, y), Offset(x2, y), paint);
      _label(
        canvas,
        size,
        pRect,
        tp,
        Offset((x1 + x2) / 2, y),
        side: 'top',
        enforceOutside: !isInside,
      );
    }
  }

  void _arrow(Canvas canvas, Offset a, Offset b, Paint paint) {
    canvas.drawLine(a, b, paint);
    final ang = math.atan2(b.dy - a.dy, b.dx - a.dx);
    const head = 8.5;
    const sp = 0.45;
    canvas.drawLine(a, Offset(a.dx + head * math.cos(ang + sp), a.dy + head * math.sin(ang + sp)), paint);
    canvas.drawLine(a, Offset(a.dx + head * math.cos(ang - sp), a.dy + head * math.sin(ang - sp)), paint);
    canvas.drawLine(b, Offset(b.dx - head * math.cos(ang + sp), b.dy - head * math.sin(ang + sp)), paint);
    canvas.drawLine(b, Offset(b.dx - head * math.cos(ang - sp), b.dy - head * math.sin(ang - sp)), paint);
  }

  void _label(
    Canvas canvas,
    Size canvasSize,
    Rect productRect,
    TextPainter tp,
    Offset anchor, {
    required String side,
    required bool enforceOutside,
  }) {
    final halfW = tp.width / 2 + 10;
    final halfH = tp.height / 2 + 6;
    Offset rawCenter = state.labelPosition == 'above'
        ? Offset(anchor.dx, anchor.dy - halfH - 4)
        : anchor;

    if (enforceOutside) {
      if (side == 'right') {
        final minRightX = productRect.right + state.safeMargin + halfW;
        if (minRightX + halfW <= canvasSize.width - 4) {
          rawCenter = Offset(math.max(rawCenter.dx, minRightX), rawCenter.dy);
        } else {
          // If right edge is tight for a very long label, place it above/below the right arrow
          // outside the product's right/top boundary rather than overlapping the product.
          final altY = math.max(halfH + 4, productRect.top - state.safeMargin - halfH);
          rawCenter = Offset(
            (canvasSize.width - halfW - 6).clamp(halfW + 4, canvasSize.width - halfW - 4),
            altY,
          );
        }
      } else if (side == 'top') {
        final maxTopY = productRect.top - state.safeMargin - halfH;
        rawCenter = Offset(rawCenter.dx, math.min(rawCenter.dy, maxTopY));
      } else if (side == 'bottom') {
        final minBotY = productRect.bottom + state.safeMargin + halfH;
        rawCenter = Offset(rawCenter.dx, math.max(rawCenter.dy, minBotY));
      }
    }

    final center = Offset(
      rawCenter.dx.clamp(halfW + 4, math.max(halfW + 4, canvasSize.width - halfW - 4)),
      rawCenter.dy.clamp(halfH + 4, math.max(halfH + 4, canvasSize.height - halfH - 4)),
    );

    if (state.showLabelBg) {
      final rr = RRect.fromRectAndRadius(
        Rect.fromCenter(center: center, width: tp.width + 14, height: tp.height + 6),
        const Radius.circular(6),
      );
      canvas.drawRRect(rr, Paint()..color = state.labelBgColor);
      canvas.drawRRect(
        rr,
        Paint()
          ..color = state.arrowColor.withValues(alpha: 0.3)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
    }
    tp.paint(canvas, Offset(center.dx - tp.width / 2, center.dy - tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant DimensionsOverlayPainter oldDelegate) => true;
}
