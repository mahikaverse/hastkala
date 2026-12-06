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

  DimensionsOverlayPainter({required this.state});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final pad = math.min(w, h) * 0.14;
    final drawW = w - pad * 2;
    final drawH = h - pad * 2;

    final paint = Paint()
      ..color = state.arrowColor
      ..strokeWidth = state.arrowThickness
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final gap = state.arrowPosition == 'inside'
        ? -14.0
        : (state.arrowPosition == 'compact' ? 10.0 : 22.0);
    final len = state.arrowLength.clamp(0.5, 1.0);

    if (state.width.trim().isNotEmpty) {
      final y = (pad + drawH + gap).clamp(24.0, h - 24.0);
      final span = drawW * len;
      final x1 = (w - span) / 2;
      final x2 = x1 + span;
      _arrow(canvas, Offset(x1, y), Offset(x2, y), paint);
      _label(canvas, 'W: ${state.width.trim()} ${state.unit}', Offset((x1 + x2) / 2, y));
    }

    if (state.height.trim().isNotEmpty) {
      final x = (pad + drawW + gap).clamp(28.0, w - 28.0);
      final span = drawH * len;
      final y1 = (h - span) / 2;
      final y2 = y1 + span;
      _arrow(canvas, Offset(x, y1), Offset(x, y2), paint);
      _label(canvas, 'H: ${state.height.trim()} ${state.unit}', Offset(x, (y1 + y2) / 2));
    }

    if (state.length.trim().isNotEmpty) {
      final y = (pad - gap).clamp(24.0, h - 24.0);
      final span = drawW * len * 0.8;
      final x1 = (w - span) / 2;
      final x2 = x1 + span;
      _arrow(canvas, Offset(x1, y), Offset(x2, y), paint);
      _label(canvas, 'L: ${state.length.trim()} ${state.unit}', Offset((x1 + x2) / 2, y));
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

  void _label(Canvas canvas, String text, Offset anchor) {
    final tp = TextPainter(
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

    final center = state.labelPosition == 'above'
        ? Offset(anchor.dx, anchor.dy - tp.height / 2 - 10)
        : anchor;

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
