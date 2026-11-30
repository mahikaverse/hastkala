import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_dimensions.dart';
import '../../app/theme/app_text_styles.dart';

/// A professional blue microphone button with smooth expanding pulsing ripple animations
/// while recording, and clear idle/listening state indicators.
class PulsingMicButton extends StatefulWidget {
  final bool isRecording;
  final VoidCallback onTap;
  final String? timerText;
  final String? idleLabel;
  final String? listeningLabel;
  final double size;

  const PulsingMicButton({
    super.key,
    required this.isRecording,
    required this.onTap,
    this.timerText,
    this.idleLabel,
    this.listeningLabel,
    this.size = 88.0,
  });

  // Professional blue color scheme for the microphone
  static const Color primaryBlue = Color(0xFF2563EB); // Royal Blue
  static const Color darkBlue = Color(0xFF1D4ED8);
  static const Color lightBlue = Color(0xFF3B82F6);
  static const Color rippleBlue = Color(0xFF60A5FA);

  @override
  State<PulsingMicButton> createState() => _PulsingMicButtonState();
}

class _PulsingMicButtonState extends State<PulsingMicButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _rippleController;

  @override
  void initState() {
    super.initState();
    _rippleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );

    if (widget.isRecording) {
      _rippleController.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant PulsingMicButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isRecording != oldWidget.isRecording) {
      if (widget.isRecording) {
        _rippleController.repeat();
      } else {
        _rippleController.stop();
        _rippleController.reset();
      }
    }
  }

  @override
  void dispose() {
    _rippleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Ripple & Mic Container
        SizedBox(
          width: widget.size * 1.8,
          height: widget.size * 1.8,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Concentric Pulsing Ripples (only while recording)
              if (widget.isRecording) ...[
                AnimatedBuilder(
                  animation: _rippleController,
                  builder: (context, child) {
                    return CustomPaint(
                      size: Size(widget.size * 1.8, widget.size * 1.8),
                      painter: _RipplePainter(
                        animationValue: _rippleController.value,
                        baseRadius: widget.size * 0.5,
                      ),
                    );
                  },
                ),
              ],

              // Central Professional Blue Microphone Button
              GestureDetector(
                onTap: widget.onTap,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  width: widget.size,
                  height: widget.size,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        PulsingMicButton.lightBlue,
                        PulsingMicButton.primaryBlue,
                        PulsingMicButton.darkBlue,
                      ],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: PulsingMicButton.primaryBlue.withValues(
                          alpha: widget.isRecording ? 0.55 : 0.35,
                        ),
                        blurRadius: widget.isRecording ? 24 : 14,
                        offset: const Offset(0, 6),
                        spreadRadius: widget.isRecording ? 3 : 0,
                      ),
                    ],
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.9),
                      width: 3.0,
                    ),
                  ),
                  child: Center(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      child: widget.isRecording
                          ? Container(
                              key: const ValueKey('stop_icon'),
                              width: widget.size * 0.36,
                              height: widget.size * 0.36,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(6),
                              ),
                            )
                          : Icon(
                              Icons.mic_rounded,
                              key: const ValueKey('mic_icon'),
                              color: Colors.white,
                              size: widget.size * 0.52,
                            ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 10),

        // Live State & Instructions
        if (widget.isRecording) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: PulsingMicButton.primaryBlue.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(AppDimensions.radiusFull),
              border: Border.all(
                color: PulsingMicButton.primaryBlue.withValues(alpha: 0.3),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: PulsingMicButton.primaryBlue,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  widget.listeningLabel ?? 'Listening... Speak now',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: PulsingMicButton.primaryBlue,
                  ),
                ),
                if (widget.timerText != null && widget.timerText!.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  Text(
                    widget.timerText!,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: PulsingMicButton.darkBlue,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Tap button to stop recording',
            style: TextStyle(
              fontSize: 11,
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ] else ...[
          Text(
            widget.idleLabel ?? 'Tap to Speak Details',
            style: AppTextStyles.titleMedium.copyWith(
              color: PulsingMicButton.primaryBlue,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Speak clearly in your preferred language',
            style: TextStyle(
              fontSize: 11,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ],
    );
  }
}

class _RipplePainter extends CustomPainter {
  final double animationValue;
  final double baseRadius;

  _RipplePainter({
    required this.animationValue,
    required this.baseRadius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2.0, size.height / 2.0);
    final maxRadius = size.width * 0.48;

    // Draw 3 expanding concentric translucent rings
    for (int i = 0; i < 3; i++) {
      final progress = (animationValue + (i * 0.33)) % 1.0;
      final currentRadius = baseRadius + (maxRadius - baseRadius) * progress;
      final opacity = (1.0 - progress).clamp(0.0, 1.0) * 0.45;

      final paint = Paint()
        ..color = PulsingMicButton.primaryBlue.withValues(alpha: opacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5 * (1.0 - progress * 0.5);

      canvas.drawCircle(center, currentRadius, paint);

      // Light inner fill on the closest ripple
      if (i == 0) {
        final fillPaint = Paint()
          ..color = PulsingMicButton.rippleBlue.withValues(alpha: opacity * 0.25)
          ..style = PaintingStyle.fill;
        canvas.drawCircle(center, currentRadius, fillPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _RipplePainter oldDelegate) {
    return oldDelegate.animationValue != animationValue;
  }
}
