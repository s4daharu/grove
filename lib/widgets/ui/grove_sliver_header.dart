import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';

/// Keep headers sticky only while they leave room to read and tap the
/// list. Use the actual viewport after the dock, timer and safe insets.
class GroveAdaptiveHeader extends StatelessWidget {
  const GroveAdaptiveHeader({required this.delegate, super.key});
  final SliverPersistentHeaderDelegate delegate;

  @override
  Widget build(BuildContext context) => SliverLayoutBuilder(
    builder: (context, constraints) => SliverPersistentHeader(
      pinned: delegate.minExtent * 2 <= constraints.viewportMainAxisExtent,
      delegate: delegate,
    ),
  );
}

class GroveSliverHeader extends StatelessWidget {
  const GroveSliverHeader({
    required this.title,
    this.subtitle,
    this.actions,
    this.pinnedBottom,
    super.key,
  });
  final String title;
  final String? subtitle;
  final List<Widget>? actions;
  final PreferredSizeWidget? pinnedBottom;
  @override
  Widget build(BuildContext context) => GroveAdaptiveHeader(
    delegate: _LargeTitleHeader(
      title: title,
      subtitle: subtitle,
      actions: actions ?? const [],
      bottom: pinnedBottom,
      textScale: MediaQuery.textScalerOf(context).scale(1),
    ),
  );
}

class _LargeTitleHeader extends SliverPersistentHeaderDelegate {
  _LargeTitleHeader({
    required this.title,
    required this.subtitle,
    required this.actions,
    required this.bottom,
    required this.textScale,
  });
  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final PreferredSizeWidget? bottom;
  final double textScale;
  double get _bottomHeight => bottom?.preferredSize.height ?? 0;
  @override
  double get minExtent => 56 * textScale + _bottomHeight;
  @override
  double get maxExtent =>
      (subtitle == null ? 88 : 132) * textScale + _bottomHeight;
  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final fraction = (shrinkOffset / (maxExtent - minExtent)).clamp(0.0, 1.0);
    final g = Theme.of(context).grove;
    return ColoredBox(
      color: g.canvas,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (fraction < .33)
            Positioned(
              left: Space.gutter(context),
              top: 8,
              child: ExcludeSemantics(
                child: Opacity(
                  opacity: (1 - fraction * 3).clamp(0.0, 1.0),
                  child: Text(
                    'GROVE',
                    style: AppText.eyebrow.copyWith(color: g.brand),
                  ),
                ),
              ),
            ),
          Positioned(
            left: Space.gutter(context),
            right: 16 + actions.length * 48,
            top: 12 + (14 * textScale) * (1 - fraction),
            child: Semantics(
              header: true,
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle.lerp(
                  AppText.title1,
                  AppText.title1Collapsed,
                  fraction,
                )!.copyWith(color: g.ink),
              ),
            ),
          ),
          if (subtitle != null && fraction < .5)
            Positioned(
              left: Space.gutter(context),
              right: 20,
              top: 62 * textScale,
              child: Opacity(
                opacity: 1 - fraction * 2,
                child: Text(
                  subtitle!,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
            ),
          Positioned(
            top: 8,
            right: 12,
            child: Row(mainAxisSize: MainAxisSize.min, children: actions),
          ),
          if (bottom != null)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: _bottomHeight,
              child: bottom!,
            ),
        ],
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _LargeTitleHeader oldDelegate) =>
      title != oldDelegate.title ||
      subtitle != oldDelegate.subtitle ||
      actions != oldDelegate.actions ||
      bottom != oldDelegate.bottom ||
      textScale != oldDelegate.textScale;
}

class GrovePinnedHeader extends SliverPersistentHeaderDelegate {
  GrovePinnedHeader({required this.child, required this.height});
  final Widget child;
  final double height;
  @override
  double get minExtent => height;
  @override
  double get maxExtent => height;
  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) => ColoredBox(
    color: Theme.of(context).grove.canvas,
    child: SizedBox.expand(child: child),
  );
  @override
  bool shouldRebuild(covariant GrovePinnedHeader oldDelegate) =>
      oldDelegate.child != child || oldDelegate.height != height;
}
