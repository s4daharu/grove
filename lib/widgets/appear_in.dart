import 'package:flutter/material.dart';

/// Fades and slides [child] into place the first time it is built.
///
/// List views key their children with this widget so entries that are newly
/// inserted animate in, while entries that were already on screen stay put.
class AppearIn extends StatefulWidget {
  const AppearIn({
    required this.child,
    this.duration = const Duration(milliseconds: 220),
    this.offset = const Offset(0, 0.05),
    super.key,
  });

  final Widget child;
  final Duration duration;
  final Offset offset;

  @override
  State<AppearIn> createState() => _AppearInState();
}

class _AppearInState extends State<AppearIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final CurvedAnimation _curve;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
    _curve = CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic);
    _controller.forward();
  }

  @override
  void dispose() {
    _curve.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _curve,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: widget.offset,
          end: Offset.zero,
        ).animate(_curve),
        child: widget.child,
      ),
    );
  }
}
