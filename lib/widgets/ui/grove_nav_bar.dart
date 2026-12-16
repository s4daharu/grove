import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;

import '../../theme/app_tokens.dart';
import '../../theme/editorial_palette.dart';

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
    final g = Theme.of(context).grove;
    final editorial = selectedIndex == 0 ? EditorialPalette.of(context) : null;
    final selectedInk = editorial?.accent ?? g.brand;
    final idleInk = editorial?.inkMuted ?? g.inkMuted;
    final landscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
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
              borderRadius: BorderRadius.circular(Radii.full),
              onTap: () => onSelect(index),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedContainer(
                      duration: Motion.duration(context),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? (editorial?.accentSoft ?? g.brandSoft)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(Radii.full),
                      ),
                      child: Icon(
                        selected ? item.$2 : item.$1,
                        color: selected ? selectedInk : idleInk,
                      ),
                    ),
                    if (selected &&
                        !landscape &&
                        MediaQuery.sizeOf(context).width >= 360)
                      Text(
                        item.$3,
                        maxLines: 1,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          letterSpacing: 0,
                          color: selectedInk,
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
      minimum: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      child: Material(
        color: editorial?.surface ?? g.surfaceRaised,
        surfaceTintColor: editorial != null ? Colors.transparent : null,
        elevation: g.dark ? 0 : (editorial != null ? 3 : 6),
        shadowColor: Colors.black.withValues(
          alpha: editorial != null ? .08 : .14,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.full),
          side: BorderSide(
            color: editorial == null
                ? g.hairline
                : Color.alphaBlend(
                    editorial.line.withValues(alpha: .5),
                    editorial.surface,
                  ),
          ),
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: landscape ? 56 : 64),
          child: Row(
            children: [
              tab(0),
              tab(1),
              Tooltip(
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
                    onLongPress: onLogLongPress,
                    child: IconButton.filled(
                      key: const ValueKey('log-work-button'),
                      style: IconButton.styleFrom(
                        minimumSize: const Size(52, 52),
                        backgroundColor: g.brandFill,
                        foregroundColor: g.onBrandFill,
                      ),
                      onPressed: onLog,
                      icon: const Icon(Icons.add_rounded),
                    ),
                  ),
                ),
              ),
              tab(2),
              tab(3),
            ],
          ),
        ),
      ),
    );
  }
}
