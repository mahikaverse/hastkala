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
    this.arrowLength = 1.0,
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
    this.productInsets = const EdgeInsets.fromLTRB(36, 64, 110, 64),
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
    const double borderGap = 2.0;
    final double arrowGap = isInside
        ? -14.0
        : (state.arrowPosition == 'compact' ? borderGap : borderGap + 4.0);
    final len = state.arrowLength.clamp(0.5, 1.15);
    final halfStroke = state.arrowThickness / 2;

    if (state.width.trim().isNotEmpty) {
      final labelText = 'W: ${state.width.trim()} ${state.unit}';
      final tp = _measureLabel(labelText);
      final boxW = tp.width + 14;
      final boxH = tp.height + 6;
      final halfW = boxW / 2;
      final halfH = boxH / 2;

      final span = pRect.width * len;
      final x1 = pRect.center.dx - span / 2;
      final x2 = x1 + span;

      final canSplit = !isInside &&
          state.labelPosition == 'center' &&
          span > boxW + 34.0;

      final rawY = isInside
          ? pRect.bottom + arrowGap
          : (canSplit
              ? pRect.bottom + borderGap + halfH
              : pRect.bottom + arrowGap + halfStroke);
      final maxArrowY = isInside
          ? h - 14.0
          : (canSplit ? h - halfH - 4.0 : h - boxH - halfStroke - 10.0);
      final y = rawY.clamp(24.0, math.max(24.0, maxArrowY)).toDouble();

      if (canSplit) {
        final center = Offset(
          ((x1 + x2) / 2).clamp(halfW + 4, math.max(halfW + 4, w - halfW - 4)),
          y,
        );
        _splitArrowHorizontal(canvas, x1, x2, y, center.dx - halfW - 5, center.dx + halfW + 5, paint);
        _drawLabelBox(canvas, tp, center);
      } else {
        _arrow(canvas, Offset(x1, y), Offset(x2, y), paint);
        final labelY = isInside
            ? (state.labelPosition == 'above' ? y - halfStroke - 6 - halfH : y)
            : y + halfStroke + 4 + halfH;
        final center = Offset(
          ((x1 + x2) / 2).clamp(halfW + 4, math.max(halfW + 4, w - halfW - 4)),
          labelY.clamp(halfH + 4, math.max(halfH + 4, h - halfH - 4)),
        );
        _drawLabelBox(canvas, tp, center);
      }
    }

    if (state.height.trim().isNotEmpty) {
      final labelText = 'H: ${state.height.trim()} ${state.unit}';
      final tp = _measureLabel(labelText);
      final boxW = tp.width + 14;
      final boxH = tp.height + 6;
      final halfW = boxW / 2;
      final halfH = boxH / 2;

      final span = pRect.height * len;
      final y1 = (pRect.center.dy - span / 2).clamp(16.0, h - 16.0).toDouble();
      final y2 = (pRect.center.dy + span / 2).clamp(16.0, h - 16.0).toDouble();
      final actualSpan = y2 - y1;

      final canSplit = !isInside &&
          state.labelPosition == 'center' &&
          actualSpan > boxH + 24.0;

      final rawX = isInside
          ? pRect.right + arrowGap
          : (canSplit
              ? pRect.right + borderGap + halfW
              : pRect.right + arrowGap + halfStroke);
      final maxArrowX = isInside
          ? w - 14.0
          : (canSplit ? w - halfW - 4.0 : w - boxW - halfStroke - 10.0);
      final x = rawX.clamp(24.0, math.max(24.0, maxArrowX)).toDouble();

      if (canSplit) {
        final center = Offset(
          x.clamp(halfW + 4, math.max(halfW + 4, w - halfW - 4)),
          ((y1 + y2) / 2).clamp(halfH + 4, math.max(halfH + 4, h - halfH - 4)),
        );
        _splitArrowVertical(canvas, x, y1, y2, center.dy - halfH - 5, center.dy + halfH + 5, paint);
        _drawLabelBox(canvas, tp, center);
      } else {
        _arrow(canvas, Offset(x, y1), Offset(x, y2), paint);
        final labelX = isInside
            ? x
            : (x + halfStroke + 4 + halfW);
        final center = Offset(
          labelX.clamp(halfW + 4, math.max(halfW + 4, w - halfW - 4)),
          ((y1 + y2) / 2).clamp(halfH + 4, math.max(halfH + 4, h - halfH - 4)),
        );
        _drawLabelBox(canvas, tp, center);
      }
    }

    if (state.length.trim().isNotEmpty) {
      final labelText = 'L: ${state.length.trim()} ${state.unit}';
      final tp = _measureLabel(labelText);
      final boxW = tp.width + 14;
      final boxH = tp.height + 6;
      final halfW = boxW / 2;
      final halfH = boxH / 2;

      final span = pRect.width * len;
      final x1 = pRect.center.dx - span / 2;
      final x2 = x1 + span;

      final canSplit = !isInside &&
          state.labelPosition == 'center' &&
          span > boxW + 34.0;

      final rawY = isInside
          ? pRect.top - arrowGap
          : (canSplit
              ? pRect.top - borderGap - halfH
              : pRect.top - arrowGap - halfStroke);
      final minArrowY = isInside
          ? 14.0
          : (canSplit ? halfH + 4.0 : boxH + halfStroke + 10.0);
      final y = rawY.clamp(minArrowY, math.max(minArrowY, h - 24.0)).toDouble();

      if (canSplit) {
        final center = Offset(
          ((x1 + x2) / 2).clamp(halfW + 4, math.max(halfW + 4, w - halfW - 4)),
          y,
        );
        _splitArrowHorizontal(canvas, x1, x2, y, center.dx - halfW - 5, center.dx + halfW + 5, paint);
        _drawLabelBox(canvas, tp, center);
      } else {
        _arrow(canvas, Offset(x1, y), Offset(x2, y), paint);
        final labelY = isInside
            ? (state.labelPosition == 'above' ? y - halfStroke - 6 - halfH : y)
            : y - halfStroke - 4 - halfH;
        final center = Offset(
          ((x1 + x2) / 2).clamp(halfW + 4, math.max(halfW + 4, w - halfW - 4)),
          labelY.clamp(halfH + 4, math.max(halfH + 4, h - halfH - 4)),
        );
        _drawLabelBox(canvas, tp, center);
      }
    }
  }

  void _arrowHead(Canvas canvas, Offset tip, double angle, Paint paint) {
    const head = 8.5;
    const sp = 0.45;
    canvas.drawLine(tip, Offset(tip.dx + head * math.cos(angle + sp), tip.dy + head * math.sin(angle + sp)), paint);
    canvas.drawLine(tip, Offset(tip.dx + head * math.cos(angle - sp), tip.dy + head * math.sin(angle - sp)), paint);
  }

  void _arrow(Canvas canvas, Offset a, Offset b, Paint paint) {
    canvas.drawLine(a, b, paint);
    final ang = math.atan2(b.dy - a.dy, b.dx - a.dx);
    _arrowHead(canvas, a, ang, paint);
    _arrowHead(canvas, b, ang + math.pi, paint);
  }

  void _splitArrowHorizontal(
    Canvas canvas,
    double x1,
    double x2,
    double y,
    double gapLeft,
    double gapRight,
    Paint paint,
  ) {
    if (gapLeft > x1 + 4) {
      canvas.drawLine(Offset(x1, y), Offset(gapLeft, y), paint);
    }
    if (x2 > gapRight + 4) {
      canvas.drawLine(Offset(gapRight, y), Offset(x2, y), paint);
    }
    _arrowHead(canvas, Offset(x1, y), 0, paint);
    _arrowHead(canvas, Offset(x2, y), math.pi, paint);
  }

  void _splitArrowVertical(
    Canvas canvas,
    double x,
    double y1,
    double y2,
    double gapTop,
    double gapBottom,
    Paint paint,
  ) {
    if (gapTop > y1 + 4) {
      canvas.drawLine(Offset(x, y1), Offset(x, gapTop), paint);
    }
    if (y2 > gapBottom + 4) {
      canvas.drawLine(Offset(x, gapBottom), Offset(x, y2), paint);
    }
    _arrowHead(canvas, Offset(x, y1), math.pi / 2, paint);
    _arrowHead(canvas, Offset(x, y2), -math.pi / 2, paint);
  }

  void _drawLabelBox(Canvas canvas, TextPainter tp, Offset center) {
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
