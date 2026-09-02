import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'work_entry_tile.dart';

class RadialGoalGauge extends StatelessWidget {
  const RadialGoalGauge({
    required this.goalHours,
    required this.loggedMinutes,
    this.onTap,
    super.key,
  });

  final int goalHours;
  final int loggedMinutes;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final goalMinutes = goalHours * 60;
    final progress = goalMinutes == 0
        ? 0.0
        : (loggedMinutes / goalMinutes).clamp(0.0, 1.0);
    final percent = (progress * 100).round();
    final remainingMinutes = math.max(0, goalMinutes - loggedMinutes);
    final isGoalReached = progress >= 1.0;

    final isDark = theme.brightness == Brightness.dark;
    final reachedColor = isDark ? AppColors.darkCoral : AppColors.coral;

    return Material(
      color: theme.appSurface,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: theme.appLine),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 76,
                height: 76,
                child: CustomPaint(
                  painter: _RadialGoalPainter(
                    progress: progress,
                    trackColor: theme.colorScheme.surfaceContainerHighest,
                    progressColor: isGoalReached ? reachedColor : theme.appForest,
                    glowColor: (isGoalReached ? reachedColor : theme.appForest)
                        .withValues(alpha: 0.3),
                  ),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '$percent%',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                        if (isGoalReached)
                          Icon(
                            Icons.check_rounded,
                            size: 14,
                            color: reachedColor,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.flag_outlined,
                          size: 16,
                          color: theme.appForest,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Weekly Goal',
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: theme.appForest,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${formatDuration(Duration(minutes: loggedMinutes))} of ${goalHours}h',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isGoalReached
                          ? 'Target crushed for this week! 🎉'
                          : '${formatDuration(Duration(minutes: remainingMinutes))} remaining to goal',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                Icons.chevron_right_rounded,
                color: theme.appMutedInk,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RadialGoalPainter extends CustomPainter {
  const _RadialGoalPainter({
    required this.progress,
    required this.trackColor,
    required this.progressColor,
    required this.glowColor,
  });

  final double progress;
  final Color trackColor;
  final Color progressColor;
  final Color glowColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - 12) / 2;
    const strokeWidth = 8.0;

    // Track
    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, trackPaint);

    if (progress <= 0) return;

    // Progress Arc
    final sweepAngle = 2 * math.pi * progress;
    final progressPaint = Paint()
      ..color = progressColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      sweepAngle,
      false,
      progressPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _RadialGoalPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.progressColor != progressColor ||
        oldDelegate.trackColor != trackColor;
  }
}
