import 'package:flutter/material.dart';

/// Text for numeric values that tweens between updates.
///
/// The first build renders the final value immediately — nothing animates on
/// mount, so first paint and golden tests stay stable — while later changes
/// roll from the previous value instead of jumping.
class AnimatedCount extends StatelessWidget {
  const AnimatedCount({
    required this.value,
    required this.format,
    this.style,
    this.builder,
    this.duration = const Duration(milliseconds: 420),
    super.key,
  });

  final num value;
  final String Function(num value) format;
  final TextStyle? style;
  final Duration duration;

  /// Optionally render styled units without losing the animation or motion preference.
  final Widget Function(String formattedValue)? builder;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: value.toDouble()),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : duration,
      curve: Curves.easeOutCubic,
      builder: (context, animatedValue, _) {
        final text = format(animatedValue);
        return builder?.call(text) ?? Text(text, style: style);
      },
    );
  }
}
