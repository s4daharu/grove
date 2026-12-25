import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';

/// Shared, offline wordmark for the journal, section headers and tablet rail.
class LedgerWordmark extends StatelessWidget {
  const LedgerWordmark({super.key, this.fontSize = 26, this.markOnly = false});

  final double fontSize;
  final bool markOnly;

  @override
  Widget build(BuildContext context) {
    final g = Theme.of(context).grove;
    final sprig = CustomPaint(
      size: Size.square(fontSize * 1.12),
      painter: _SprigPainter(g.brand),
    );
    if (markOnly) return sprig;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        sprig,
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            'Grove',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.ledgerHeading.copyWith(
              fontSize: fontSize,
              letterSpacing: -1.1,
              color: g.ink,
            ),
          ),
        ),
      ],
    );
  }
}

class _SprigPainter extends CustomPainter {
  const _SprigPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final sprig = Path()
      ..moveTo(10.9, 20.5)
      ..cubicTo(5, 20, 1.6, 16.8, 1.5, 10.3)
      ..cubicTo(7.5, 10.3, 10.6, 13.7, 10.9, 20.5)
      ..close()
      ..moveTo(13.1, 20.5)
      ..cubicTo(13.5, 13.6, 17.6, 10.3, 22.5, 10.3)
      ..cubicTo(22.5, 16.2, 18.9, 20.3, 13.1, 20.5)
      ..close()
      ..moveTo(12, 13.6)
      ..cubicTo(8.2, 10, 8.6, 5.5, 12, 1.3)
      ..cubicTo(15.4, 5.5, 15.8, 10, 12, 13.6)
      ..close();
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    canvas.drawPath(sprig, Paint()..color = color);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SprigPainter oldDelegate) => oldDelegate.color != color;
}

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
    this.showWordmark = true,
    super.key,
  });
  final String title;
  final String? subtitle;
  final List<Widget>? actions;
  final PreferredSizeWidget? pinnedBottom;
  final bool showWordmark;
  @override
  Widget build(BuildContext context) => GroveAdaptiveHeader(
    delegate: _LargeTitleHeader(
      title: title,
      subtitle: subtitle,
      actions: actions ?? const [],
      bottom: pinnedBottom,
      showWordmark: showWordmark,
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
    required this.showWordmark,
    required this.textScale,
  });
  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final PreferredSizeWidget? bottom;
  final bool showWordmark;
  final double textScale;
  double get _bottomHeight => bottom?.preferredSize.height ?? 0;
  double get _headingHeight => 56 * textScale;
  double get _wordmarkHeight => showWordmark ? 52 * textScale : 0;
  double get _subtitleHeight => subtitle == null ? 0 : 44 * textScale;
  @override
  double get minExtent => _headingHeight + _bottomHeight;
  @override
  double get maxExtent => minExtent + _wordmarkHeight + _subtitleHeight;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final collapsibleHeight = maxExtent - minExtent;
    final fraction = collapsibleHeight == 0
        ? 0.0
        : (shrinkOffset / collapsibleHeight).clamp(0.0, 1.0);
    final g = Theme.of(context).grove;
    final gutter = Space.gutter(context);
    final brandHeight = _wordmarkHeight * (1 - fraction);
    // Leave space for the full page name next to the export action even
    // at 200% text on a narrow phone. The user’s text scale still applies.
    final compactTitle =
        actions.isNotEmpty &&
        MediaQuery.sizeOf(context).width < 350 &&
        textScale > 1.6;
    final titleStyle = TextStyle.lerp(
      compactTitle
          ? AppText.ledgerHeading.copyWith(fontSize: 28)
          : AppText.ledgerHeading,
      AppText.ledgerHeading.copyWith(fontSize: 21, letterSpacing: -.5),
      fraction,
    )!.copyWith(color: g.ink);
    return ColoredBox(
      color: g.canvas,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (showWordmark && fraction < .5)
            Positioned(
              left: gutter,
              right: gutter,
              top: brandHeight - _wordmarkHeight,
              height: _wordmarkHeight,
              child: ExcludeSemantics(
                child: Opacity(
                  opacity: 1 - fraction * 2,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border(bottom: BorderSide(color: g.hairline)),
                    ),
                    child: const Align(
                      alignment: Alignment.centerLeft,
                      child: LedgerWordmark(),
                    ),
                  ),
                ),
              ),
            ),
          Positioned(
            left: gutter,
            right: actions.isEmpty ? gutter : 12,
            top: brandHeight,
            height: _headingHeight,
            child: Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: titleStyle,
                    ),
                  ),
                ),
                ...actions,
              ],
            ),
          ),
          if (subtitle != null && fraction < .5)
            Positioned(
              left: gutter,
              right: gutter,
              top: brandHeight + _headingHeight,
              height: _subtitleHeight * (1 - fraction),
              child: Opacity(
                opacity: 1 - fraction * 2,
                child: Text(
                  subtitle!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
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
      showWordmark != oldDelegate.showWordmark ||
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
