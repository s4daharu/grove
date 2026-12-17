import 'package:flutter/material.dart';

import '../../theme/app_tokens.dart';

/// A continuous goal fraction, divided visually into forty printed ticks.
/// Keep the real progress indicator for semantics and fractional values.
class LedgerProgress extends StatelessWidget {
  const LedgerProgress({
    required this.value,
    this.semanticsLabel = 'Weekly goal progress',
    super.key,
  });

  final double value;
  final String semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).grove;
    return ClipPath(
      key: const Key('ledger-goal-ticks'),
      clipper: const _LedgerTickClipper(),
      child: LinearProgressIndicator(
        value: value.clamp(0.0, 1.0),
        minHeight: 14,
        backgroundColor: colors.track,
        color: colors.brandFill,
        borderRadius: BorderRadius.zero,
        stopIndicatorRadius: 0,
        trackGap: 0,
        semanticsLabel: semanticsLabel,
      ),
    );
  }
}

class _LedgerTickClipper extends CustomClipper<Path> {
  const _LedgerTickClipper();

  @override
  Path getClip(Size size) {
    const ticks = 40;
    final stride = size.width / ticks;
    final path = Path();
    for (var i = 0; i < ticks; i++) {
      path.addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH((i + 0.15) * stride, 0, stride * 0.7, size.height),
          const Radius.circular(1.8),
        ),
      );
    }
    return path;
  }

  @override
  bool shouldReclip(_LedgerTickClipper oldClipper) => false;
}
