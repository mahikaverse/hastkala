import 'package:flutter/material.dart';

/// Clean rounded vertical audio-lines icon (matching Lucide `audio-lines`).
class AudioLinesIcon extends StatelessWidget {
  final double size;
  final Color color;

  const AudioLinesIcon({
    super.key,
    this.size = 26,
    this.color = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _AudioLinesPainter(color: color),
    );
  }
}

class _AudioLinesPainter extends CustomPainter {
  final Color color;
  const _AudioLinesPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = size.width * 0.1
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    // 5 balanced vertical bars with heights matching audio-lines
    const heights = [0.34, 0.62, 0.90, 0.56, 0.34];
    final count = heights.length;
    final paddingX = size.width * 0.14;
    final step = (size.width - paddingX * 2) / (count - 1);
    final centerY = size.height / 2;

    for (var i = 0; i < count; i++) {
      final x = paddingX + (step * i);
      final halfH = (size.height * heights[i]) / 2;
      canvas.drawLine(
        Offset(x, centerY - halfH),
        Offset(x, centerY + halfH),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _AudioLinesPainter oldDelegate) =>
      oldDelegate.color != color;
}
