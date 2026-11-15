import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../theme/app_tokens.dart';

class RingProgress extends StatelessWidget {
  const RingProgress({
    required this.value,
    this.size = 64,
    this.child,
    this.color,
    this.semanticLabel,
    super.key,
  });
  final double value, size;
  final Widget? child;
  final Color? color;
  final String? semanticLabel;
  @override
  Widget build(BuildContext context) => Semantics(
    label: semanticLabel ?? '${(value * 100).round()} percent',
    child: SizedBox.square(
      dimension: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value.clamp(0, 1)),
        duration: Motion.duration(context, Motion.chart),
        builder: (context, progress, _) => CustomPaint(
          painter: _RingPainter(
            progress,
            color ?? Theme.of(context).grove.accent,
          ),
          child: Center(child: child),
        ),
      ),
    ),
  );
}

class _RingPainter extends CustomPainter {
  const _RingPainter(this.value, this.color);
  final double value;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    canvas.drawOval(
      rect.deflate(4),
      paint..color = color.withValues(alpha: .2),
    );
    canvas.drawArc(
      rect.deflate(4),
      -math.pi / 2,
      math.pi * 2 * value,
      false,
      paint..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) =>
      oldDelegate.value != value || oldDelegate.color != color;
}
