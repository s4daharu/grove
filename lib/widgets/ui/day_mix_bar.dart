import 'package:flutter/material.dart';

import '../../models/work_entry.dart';
import '../../theme/app_theme.dart';
import '../work_entry_tile.dart';

/// A day's time by category, as one bar. Bars share a scale, so a longer bar
/// is a longer day, and keep one category order so days compare at a glance.
class DayMixBar extends StatelessWidget {
  const DayMixBar({
    required this.timeByCategory,
    required this.longestDay,
    super.key,
  });

  final Map<String, Duration> timeByCategory;

  /// The longest day shown alongside this one.
  final Duration longestDay;

  /// As in WeekBlocks, a six-hour day fills the space unless a longer day
  /// rescales it. Past twelve hours, one mistyped entry would flatten the rest.
  static const _shortestScale = Duration(hours: 6);
  static const _longestScale = Duration(hours: 12);
  static const _gap = 2.0;
  static const _minSegmentWidth = 4.0;

  @override
  Widget build(BuildContext context) {
    final g = Theme.of(context).grove;
    final categories = [
      for (final category in {...workCategories, ...timeByCategory.keys})
        if ((timeByCategory[category]?.inSeconds ?? 0) > 0) category,
    ];
    if (categories.isEmpty) return const SizedBox.shrink();
    final totalSeconds = categories.fold(
      0,
      (sum, category) => sum + timeByCategory[category]!.inSeconds,
    );
    final scaleSeconds = longestDay.inSeconds.clamp(
      _shortestScale.inSeconds,
      _longestScale.inSeconds,
    );
    return Semantics(
      label: [
        for (final category in categories)
          '$category ${formatEntryDuration(timeByCategory[category]!)}',
      ].join(', '),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final gaps = _gap * (categories.length - 1);
          final narrowest = gaps + _minSegmentWidth * categories.length;
          final barWidth = (constraints.maxWidth * totalSeconds / scaleSeconds)
              .clamp(narrowest, constraints.maxWidth);
          // Give every category a visible sliver, then share what is left.
          final sharedWidth = barWidth - narrowest;
          return Row(
            spacing: _gap,
            children: [
              for (final category in categories)
                Container(
                  width:
                      _minSegmentWidth +
                      sharedWidth *
                          timeByCategory[category]!.inSeconds /
                          totalSeconds,
                  height: 12,
                  decoration: BoxDecoration(
                    color: g.category(category).solid,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
