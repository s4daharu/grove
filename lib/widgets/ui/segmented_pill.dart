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
    final theme = Theme.of(context);
    final g = theme.grove;
    final labelStyle = theme.textTheme.labelLarge;
    final textScaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = Space.s2;
        const padding = Space.s2;
        const checkSpace = 20.0;
        final cellWidth =
            (constraints.maxWidth - gap * (options.length - 1)) /
            options.length;
        final stacked = options.entries.any((option) {
          final measurement = TextPainter(
            text: TextSpan(text: option.value, style: labelStyle),
            textDirection: direction,
            textScaler: textScaler,
            maxLines: 1,
          )..layout();
          final width = measurement.width;
          measurement.dispose();
          // Reserve check space for every possible selection so selecting a
          // longer option does not unexpectedly reflow the controls.
          return width + padding * 2 + checkSpace > cellWidth;
        });

        Widget control(MapEntry<T, String> option) {
          final selected = option.key == value;
          return Semantics(
            selected: selected,
            child: TextButton(
              style: TextButton.styleFrom(
                minimumSize: const Size(48, 48),
                padding: const EdgeInsets.symmetric(
                  horizontal: padding,
                  vertical: Space.s2,
                ),
                foregroundColor: selected ? g.brand : g.ink,
                backgroundColor: selected ? g.brandSoft : g.surface,
                side: BorderSide(
                  color: selected ? g.brand : theme.colorScheme.outline,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(Radii.sm),
                ),
                textStyle: labelStyle,
              ),
              onPressed: () {
                HapticFeedback.selectionClick();
                onChanged(option.key);
              },
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (selected) ...[
                    const Icon(Icons.check_rounded, size: 14),
                    const SizedBox(width: 6),
                  ],
                  Flexible(
                    child: Text(option.value, textAlign: TextAlign.center),
                  ),
                ],
              ),
            ),
          );
        }

        final controls = options.entries.map(control).toList(growable: false);
        if (stacked) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: gap,
            children: controls,
          );
        }
        return Row(
          spacing: gap,
          children: [for (final control in controls) Expanded(child: control)],
        );
      },
    );
  }
}
