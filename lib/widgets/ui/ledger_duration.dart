import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../animated_count.dart';
import '../work_entry_tile.dart';

/// The same editorial time treatment on Today and in the weekly report.
/// Keep the units in a single Text node for selection and accessibility.
class LedgerDuration extends StatelessWidget {
  const LedgerDuration({required this.minutes, this.fontSize = 64, super.key});

  final int minutes;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final g = Theme.of(context).grove;
    final style = AppText.ledgerDisplay.copyWith(
      color: g.ink,
      fontSize: fontSize,
      height: 1.1,
      letterSpacing: -fontSize * .04,
    );
    final unitStyle = style.copyWith(
      color: g.brand,
      fontSize: fontSize * .52,
      fontStyle: FontStyle.italic,
      letterSpacing: -fontSize * .01,
    );
    return AnimatedCount(
      value: minutes,
      format: (value) => formatDuration(Duration(minutes: value.round())),
      builder: (value) => Text.rich(
        TextSpan(
          children: [
            for (final (index, part) in value.split(' ').indexed) ...[
              if (index > 0) TextSpan(text: ' ', style: unitStyle),
              TextSpan(text: part.substring(0, part.length - 1)),
              TextSpan(text: part[part.length - 1], style: unitStyle),
            ],
          ],
        ),
        style: style,
      ),
    );
  }
}
