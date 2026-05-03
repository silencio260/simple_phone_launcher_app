import 'dart:math' as math;

import 'package:flutter/material.dart';

class AmoledGlowBackground extends StatefulWidget {
  const AmoledGlowBackground({super.key});

  @override
  State<AmoledGlowBackground> createState() => _AmoledGlowBackgroundState();
}

class _AmoledGlowBackgroundState extends State<AmoledGlowBackground>
    with TickerProviderStateMixin {
  late final AnimationController _pulse1;
  late final AnimationController _pulse2;

  @override
  void initState() {
    super.initState();
    _pulse1 = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4200),
    )..repeat(reverse: true);

    _pulse2 = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 5800),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulse1.dispose();
    _pulse2.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([_pulse1, _pulse2]),
      builder: (context, _) => CustomPaint(
        painter: _GlowPainter(
          pulse1: _pulse1.value,
          pulse2: _pulse2.value,
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _GlowPainter extends CustomPainter {
  final double pulse1;
  final double pulse2;

  const _GlowPainter({required this.pulse1, required this.pulse2});

  @override
  void paint(Canvas canvas, Size size) {
    // Pure black AMOLED base
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = Colors.black,
    );

    // Top-left purple/indigo glow
    final scale1 = 0.75 + 0.25 * _ease(pulse1);
    final radius1 = size.width * 0.65 * scale1;
    final paint1 = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xFF6750A4).withValues(alpha: 0.22 * _ease(pulse1) + 0.08),
          const Color(0xFF3D2B7A).withValues(alpha: 0.10 * _ease(pulse1) + 0.04),
          Colors.transparent,
        ],
        stops: const [0.0, 0.45, 1.0],
      ).createShader(Rect.fromCircle(
        center: Offset(size.width * 0.15, size.height * 0.2),
        radius: radius1,
      ));
    canvas.drawCircle(
      Offset(size.width * 0.15, size.height * 0.2),
      radius1,
      paint1,
    );

    // Bottom-right blue/teal glow
    final scale2 = 0.75 + 0.25 * _ease(pulse2);
    final radius2 = size.width * 0.70 * scale2;
    final paint2 = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xFF1565C0).withValues(alpha: 0.18 * _ease(pulse2) + 0.06),
          const Color(0xFF0D47A1).withValues(alpha: 0.10 * _ease(pulse2) + 0.03),
          Colors.transparent,
        ],
        stops: const [0.0, 0.45, 1.0],
      ).createShader(Rect.fromCircle(
        center: Offset(size.width * 0.85, size.height * 0.78),
        radius: radius2,
      ));
    canvas.drawCircle(
      Offset(size.width * 0.85, size.height * 0.78),
      radius2,
      paint2,
    );
  }

  // Smooth ease-in-out interpolation
  double _ease(double t) => (1 - math.cos(t * math.pi)) / 2;

  @override
  bool shouldRepaint(_GlowPainter old) =>
      old.pulse1 != pulse1 || old.pulse2 != pulse2;
}
