import 'package:flutter/material.dart';
import '../../theme/app_tokens.dart';

/// The one container for grouped content: a flat raised surface on the page
/// canvas, with the same corner and padding on every screen.
class GroveCard extends StatelessWidget {
  const GroveCard({
    required this.child,
    this.padding = const EdgeInsets.all(Space.s4),
    this.onTap,
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).grove.surfaceRaised,
    borderRadius: BorderRadius.circular(Radii.lg),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(padding: padding, child: child),
    ),
  );
}
