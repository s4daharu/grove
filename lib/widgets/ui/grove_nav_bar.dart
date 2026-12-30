import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;

import '../../theme/app_theme.dart';

/// Flat, selection-independent chrome for the dock, rail and mini timer.
class GroveNavigationChrome extends StatelessWidget {
  const GroveNavigationChrome({
    required this.child,
    this.radius = Radii.lg,
    this.shape,
    this.color,
    super.key,
  });

  final Widget child;
  final double radius;
  final ShapeBorder? shape;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final g = Theme.of(context).grove;
    return Material(
      color: color ?? g.surfaceRaised,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shadowColor: Colors.transparent,
      shape:
          shape ??
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radius),
            side: BorderSide(color: g.hairline),
          ),
      child: child,
    );
  }
}

class GroveNavBar extends StatelessWidget {
  const GroveNavBar({
    required this.selectedIndex,
    required this.onSelect,
    required this.onLog,
    required this.onLogLongPress,
    super.key,
  });

  /// Shell tab index.
  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final VoidCallback onLog, onLogLongPress;

  static const _items = [
    (
      Icons.format_list_bulleted_outlined,
      Icons.format_list_bulleted_rounded,
      'Timeline',
    ),
    (Icons.bar_chart_outlined, Icons.bar_chart_rounded, 'Insights'),
    (Icons.settings_outlined, Icons.settings_rounded, 'Settings'),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final g = theme.grove;
    final landscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    // At large text scales these short items still have full spoken labels
    // and tooltips; only the redundant visual labels need to tuck away.
    final showLabels =
        !landscape && MediaQuery.textScalerOf(context).scale(10) <= 15;
    final height = landscape ? 56.0 : 64.0;

    Widget label(String title, {bool selected = false}) => Text(
      title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: theme.textTheme.labelSmall?.copyWith(
        fontSize: switch (MediaQuery.sizeOf(context).width) {
          < 360 => 10,
          < 390 => 11,
          _ => 12,
        },
        letterSpacing: 0,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        color: selected ? g.brand : g.inkMuted,
      ),
    );

    Widget tab(int index) {
      final item = _items[index];
      final selected = index == selectedIndex;
      return Expanded(
        child: Semantics(
          button: true,
          selected: selected,
          label: item.$3,
          excludeSemantics: true,
          onTap: () => onSelect(index),
          child: Tooltip(
            message: item.$3,
            excludeFromSemantics: true,
            child: InkWell(
              borderRadius: BorderRadius.circular(Radii.md),
              onTap: () => onSelect(index),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: height),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      selected ? item.$2 : item.$1,
                      size: 23,
                      color: selected ? g.brand : g.inkMuted,
                    ),
                    const SizedBox(height: 6),
                    if (showLabels)
                      label(item.$3, selected: selected)
                    else
                      // Retain a non-color selection cue in compact mode.
                      Container(
                        height: 3,
                        width: 16,
                        decoration: BoxDecoration(
                          color: selected ? g.brand : Colors.transparent,
                          borderRadius: BorderRadius.circular(Radii.full),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return ColoredBox(
      color: g.surfaceRaised,
      child: SafeArea(
        top: false,
        // Android's gesture zone can extend above its visible navigation bar.
        // SafeArea takes the larger inset, never their sum.
        minimum: EdgeInsets.fromLTRB(
          0,
          0,
          0,
          math.max(8, MediaQuery.systemGestureInsetsOf(context).bottom),
        ),
        child: GroveNavigationChrome(
          shape: Border(top: BorderSide(color: g.hairline)),
          child: Row(
            children: [
              for (var index = 0; index < _items.length; index++) tab(index),
              _LogButton(onLog: onLog, onLogLongPress: onLogLongPress),
            ],
          ),
        ),
      ),
    );
  }
}

/// The action at the thumb's end of the dock. A long press offers the other
/// ways to log.
class _LogButton extends StatelessWidget {
  const _LogButton({required this.onLog, required this.onLogLongPress});

  final VoidCallback onLog, onLogLongPress;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsetsDirectional.only(
      start: Space.s1,
      end: Space.gutter(context),
    ),
    child: Tooltip(
      message: 'Log work',
      excludeFromSemantics: true,
      child: Semantics(
        button: true,
        label: 'Log work',
        excludeSemantics: true,
        onTap: onLog,
        onLongPress: onLogLongPress,
        customSemanticsActions: {
          const CustomSemanticsAction(label: 'More logging options'):
              onLogLongPress,
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onLog,
          onLongPress: onLogLongPress,
          child: FilledButton(
            key: const ValueKey('log-work-button'),
            style: FilledButton.styleFrom(
              minimumSize: const Size(64, 48),
              padding: EdgeInsets.zero,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(Radii.md),
              ),
            ),
            onPressed: onLog,
            child: const Icon(Icons.add_rounded, size: 26),
          ),
        ),
      ),
    ),
  );
}
