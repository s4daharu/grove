import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;

import '../../theme/app_tokens.dart';

/// Flat, selection-independent chrome for the dock, rail and mini timer.
class GroveNavigationChrome extends StatelessWidget {
  const GroveNavigationChrome({
    required this.child,
    this.radius = Radii.lg,
    this.shape,
    super.key,
  });

  final Widget child;
  final double radius;
  final ShapeBorder? shape;

  @override
  Widget build(BuildContext context) {
    final g = Theme.of(context).grove;
    return Material(
      color: g.surfaceRaised,
      surfaceTintColor: Colors.transparent,
      elevation: g.dark ? 0 : 3,
      shadowColor: Colors.black.withValues(alpha: .12),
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

  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final VoidCallback onLog, onLogLongPress;

  static const _items = [
    (Icons.grid_view_outlined, Icons.grid_view_rounded, 'Today'),
    (Icons.view_agenda_outlined, Icons.view_agenda_rounded, 'Timeline'),
    (Icons.insights_outlined, Icons.insights_rounded, 'Insights'),
    (Icons.tune_outlined, Icons.tune_rounded, 'Settings'),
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
        fontSize: 10,
        letterSpacing: 0,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        color: selected ? g.onBrandSoft : g.inkMuted,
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
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    // A Scaffold can give its bottom bar a finite maximum
                    // height. Size to the tab contents, not that whole slot.
                    Center(
                      heightFactor: 1,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AnimatedContainer(
                            duration: Motion.duration(context),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: selected
                                  ? g.brandSoft
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(Radii.sm),
                              border: Border.all(
                                color: selected
                                    ? g.selectionOutline
                                    : Colors.transparent,
                              ),
                            ),
                            child: Icon(
                              selected ? item.$2 : item.$1,
                              size: 20,
                              color: selected ? g.onBrandSoft : g.inkMuted,
                            ),
                          ),
                          if (showLabels) ...[
                            const SizedBox(height: 4),
                            label(item.$3, selected: selected),
                          ],
                        ],
                      ),
                    ),
                    if (selected)
                      Positioned(
                        top: 0,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: g.onBrandSoft,
                            borderRadius: BorderRadius.circular(Radii.full),
                          ),
                          child: const SizedBox(width: 14, height: 2),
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

    return SafeArea(
      top: false,
      // Android's gesture zone can extend above its visible navigation bar.
      // SafeArea takes the larger inset, never their sum.
      minimum: EdgeInsets.fromLTRB(
        12,
        4,
        12,
        math.max(8, MediaQuery.systemGestureInsetsOf(context).bottom),
      ),
      child: GroveNavigationChrome(
        child: Row(
          children: [
            tab(0),
            tab(1),
            Expanded(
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
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: height),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton.filled(
                            key: const ValueKey('log-work-button'),
                            style: IconButton.styleFrom(
                              minimumSize: const Size(48, 48),
                              backgroundColor: g.brandFill,
                              foregroundColor: g.onBrandFill,
                            ),
                            onPressed: onLog,
                            icon: const Icon(Icons.add_rounded),
                          ),
                          if (showLabels) label('Log'),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            tab(2),
            tab(3),
          ],
        ),
      ),
    );
  }
}
