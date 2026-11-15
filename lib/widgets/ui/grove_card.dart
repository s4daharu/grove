import 'package:flutter/material.dart';
import '../../theme/app_tokens.dart';

enum GroveCardTone { surface, raised, tinted }

class GroveCard extends StatefulWidget {
  const GroveCard({
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.onLongPress,
    this.tone = GroveCardTone.surface,
    this.radius = Radii.md,
    super.key,
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap, onLongPress;
  final GroveCardTone tone;
  final double radius;
  @override
  State<GroveCard> createState() => _GroveCardState();
}

class _GroveCardState extends State<GroveCard> {
  bool _pressed = false;
  @override
  Widget build(BuildContext context) {
    final g = Theme.of(context).grove;
    return AnimatedScale(
      scale: _pressed ? .985 : 1,
      duration: Motion.duration(context, Motion.fast),
      curve: Motion.curve,
      child: Material(
        color: switch (widget.tone) {
          GroveCardTone.surface => g.surface,
          GroveCardTone.raised => g.surfaceRaised,
          GroveCardTone.tinted => g.brandSoft,
        },
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(widget.radius),
          side: BorderSide(color: g.hairline),
        ),
        elevation: g.dark ? 0 : (widget.tone == GroveCardTone.raised ? 6 : 1),
        shadowColor: Colors.black.withValues(alpha: .12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onTap,
          onLongPress: widget.onLongPress,
          onHighlightChanged: (pressed) => setState(() => _pressed = pressed),
          child: Padding(padding: widget.padding, child: widget.child),
        ),
      ),
    );
  }
}
