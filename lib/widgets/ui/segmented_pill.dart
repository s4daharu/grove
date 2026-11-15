import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/app_tokens.dart';

class SegmentedPill<T> extends StatelessWidget {
  const SegmentedPill({
    required this.options,
    required this.value,
    required this.onChanged,
    super.key,
  }) : assert(options.length >= 2 && options.length <= 4);
  final Map<T, String> options;
  final T value;
  final ValueChanged<T> onChanged;
  @override
  Widget build(BuildContext context) {
    final g = Theme.of(context).grove;
    final index = options.keys
        .toList()
        .indexOf(value)
        .clamp(0, options.length - 1);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: g.surfaceSunken,
        borderRadius: BorderRadius.circular(Radii.md),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: AnimatedAlign(
              duration: Motion.duration(context),
              curve: Motion.curve,
              alignment: AlignmentDirectional(
                -1 + index * 2 / (options.length - 1),
                0,
              ),
              child: FractionallySizedBox(
                widthFactor: 1 / options.length,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: g.brandFill,
                    borderRadius: BorderRadius.circular(Radii.sm),
                  ),
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (final option in options.entries)
                Expanded(
                  child: Semantics(
                    selected: option.key == value,
                    child: TextButton(
                      style: TextButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        backgroundColor: Colors.transparent,
                        foregroundColor: option.key == value
                            ? g.onBrandFill
                            : g.inkMuted,
                      ),
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        onChanged(option.key);
                      },
                      child: Text(option.value, textAlign: TextAlign.center),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
