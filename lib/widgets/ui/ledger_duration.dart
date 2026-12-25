import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../animated_count.dart';
import '../work_entry_tile.dart';

/// The same heavy time treatment on Today and in the weekly report.
class LedgerDuration extends StatelessWidget {
  const LedgerDuration({required this.minutes, this.fontSize = 64, super.key});

  final int minutes;
  final double fontSize;

  @override
  Widget build(BuildContext context) => AnimatedCount(
    value: minutes,
    format: (value) => formatDuration(Duration(minutes: value.round())),
    builder: (value) => Text(
      value,
      style: AppText.ledgerDisplay.copyWith(
        color: Theme.of(context).grove.ink,
        fontSize: fontSize,
        letterSpacing: -fontSize * .03,
      ),
    ),
  );
}
