import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

import '../theme/app_text.dart';
import '../theme/app_tokens.dart';
import 'work_entry_tile.dart';

class DonutSegment {
  const DonutSegment({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final int value;
  final Color color;

  @override
  bool operator ==(Object other) =>
      other is DonutSegment &&
      label == other.label &&
      value == other.value &&
      color == other.color;
  @override
  int get hashCode => Object.hash(label, value, color);
}

class DonutChart extends StatefulWidget {
  const DonutChart({
    required this.segments,
    required this.totalMinutes,
    this.selectedIndex,
    this.onSegmentSelected,
    super.key,
  });

  final List<DonutSegment> segments;
  final int totalMinutes;
  final int? selectedIndex;
  final ValueChanged<int?>? onSegmentSelected;

  @override
  State<DonutChart> createState() => _DonutChartState();
}

class _DonutChartState extends State<DonutChart>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late CurvedAnimation _animation;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(vsync: this, duration: Motion.chart);
    _animation = CurvedAnimation(parent: _animController, curve: Motion.curve);
    _animController.forward();
  }

  @override
  void didUpdateWidget(covariant DonutChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.totalMinutes != widget.totalMinutes ||
        !listEquals(oldWidget.segments, widget.segments)) {
      if (MediaQuery.disableAnimationsOf(context)) {
        _animController.value = 1;
      } else {
        _animController.forward(from: 0.0);
      }
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) _animController.value = 1;
  }

  @override
  void dispose() {
    _animation.dispose();
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final activeIndex = widget.selectedIndex;

    String centerTitle = 'Total';
    String centerSubtitle = formatDuration(
      Duration(minutes: widget.totalMinutes),
    );

    if (activeIndex != null &&
        activeIndex >= 0 &&
        activeIndex < widget.segments.length) {
      final seg = widget.segments[activeIndex];
      final pct = widget.totalMinutes == 0
          ? 0
          : ((seg.value / widget.totalMinutes) * 100).round();
      centerTitle = seg.label;
      centerSubtitle =
          '${formatDuration(Duration(minutes: seg.value))} ($pct%)';
    }

    return Column(
      children: [
        Center(
          child: SizedBox(
            width: 176,
            height: 176,
            child: AnimatedBuilder(
              animation: _animation,
              builder: (context, _) {
                return GestureDetector(
                  onTapUp: (details) {
                    final local = details.localPosition;
                    const center = Offset(88, 88);
                    final diff = local - center;
                    final distance = diff.distance;
                    if (distance < 45 || distance > 85) {
                      widget.onSegmentSelected?.call(null);
                      return;
                    }
                    var angle = math.atan2(diff.dy, diff.dx) + math.pi / 2;
                    if (angle < 0) angle += 2 * math.pi;

                    var curAngle = 0.0;
                    final total = widget.totalMinutes == 0
                        ? 1
                        : widget.totalMinutes;
                    int? foundIndex;
                    for (var i = 0; i < widget.segments.length; i++) {
                      final sweep =
                          (widget.segments[i].value / total) * 2 * math.pi;
                      if (angle >= curAngle && angle <= curAngle + sweep) {
                        foundIndex = i;
                        break;
                      }
                      curAngle += sweep;
                    }
                    widget.onSegmentSelected?.call(
                      foundIndex == widget.selectedIndex ? null : foundIndex,
                    );
                  },
                  child: CustomPaint(
                    painter: _DonutChartPainter(
                      segments: widget.segments,
                      totalMinutes: widget.totalMinutes,
                      progress: MediaQuery.disableAnimationsOf(context)
                          ? 1
                          : _animation.value,
                      selectedIndex: activeIndex,
                      trackColor: theme.colorScheme.surfaceContainerHighest,
                    ),
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(Space.s6),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              centerTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                                fontSize: AppText.chartCenterLabelSize,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              centerSubtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                                fontSize: AppText.chartCenterValueSize,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _DonutChartPainter extends CustomPainter {
  const _DonutChartPainter({
    required this.segments,
    required this.totalMinutes,
    required this.progress,
    required this.selectedIndex,
    required this.trackColor,
  });

  final List<DonutSegment> segments;
  final int totalMinutes;
  final double progress;
  final int? selectedIndex;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - 24) / 2;
    const baseStrokeWidth = 20.0;

    if (segments.isEmpty || totalMinutes == 0) {
      final emptyPaint = Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = baseStrokeWidth;
      canvas.drawCircle(center, radius, emptyPaint);
      return;
    }

    var startAngle = -math.pi / 2;
    final total = totalMinutes;

    for (var i = 0; i < segments.length; i++) {
      final seg = segments[i];
      final isSelected = selectedIndex == i;
      final sweepAngle = (seg.value / total) * 2 * math.pi * progress;
      final strokeWidth = isSelected ? baseStrokeWidth + 5 : baseStrokeWidth;

      final paint = Paint()
        ..color = isSelected
            ? seg.color
            : (selectedIndex != null
                  ? seg.color.withValues(alpha: 0.45)
                  : seg.color)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle + math.min(sweepAngle / 2, .026),
        math.max(0, sweepAngle - .052),
        false,
        paint,
      );

      startAngle += sweepAngle;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutChartPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.selectedIndex != selectedIndex ||
        oldDelegate.totalMinutes != totalMinutes ||
        !listEquals(oldDelegate.segments, segments) ||
        oldDelegate.trackColor != trackColor;
  }
}
