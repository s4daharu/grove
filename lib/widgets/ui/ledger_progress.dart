import 'package:flutter/material.dart';

import '../../theme/app_tokens.dart';

/// The weekly goal as one rounded bar.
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
    return LinearProgressIndicator(
      key: const Key('ledger-goal-progress'),
      value: value.clamp(0.0, 1.0),
      minHeight: 8,
      backgroundColor: colors.track,
      color: colors.brandFill,
      borderRadius: BorderRadius.circular(Radii.full),
      stopIndicatorRadius: 0,
      trackGap: 0,
      semanticsLabel: semanticsLabel,
    );
  }
}
