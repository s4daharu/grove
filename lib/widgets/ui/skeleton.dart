import 'dart:async';
import 'package:flutter/material.dart';
import '../../theme/app_tokens.dart';

class SkeletonLine extends StatefulWidget {
  const SkeletonLine({this.width, this.height = 16, super.key});
  final double? width;
  final double height;
  @override
  State<SkeletonLine> createState() => _SkeletonLineState();
}

class _SkeletonLineState extends State<SkeletonLine>
    with SingleTickerProviderStateMixin {
  late final _animation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _animation.stop();
    } else if (!_animation.isAnimating) {
      _animation.repeat();
    }
  }

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final g = Theme.of(context).grove;
    final block = Container(
      width: widget.width,
      height: widget.height,
      decoration: BoxDecoration(
        color: g.hairline,
        borderRadius: BorderRadius.circular(Radii.xs),
      ),
    );
    if (MediaQuery.disableAnimationsOf(context)) {
      return ExcludeSemantics(child: block);
    }
    return ExcludeSemantics(
      child: AnimatedBuilder(
        animation: _animation,
        child: block,
        builder: (context, child) => ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) =>
              LinearGradient(
                colors: [
                  g.hairline,
                  Color.lerp(g.hairline, g.surface, .7)!,
                  g.hairline,
                ],
              ).createShader(
                Rect.fromLTWH(
                  bounds.left + bounds.width * (_animation.value * 3 - 1),
                  bounds.top,
                  bounds.width,
                  bounds.height,
                ),
              ),
          child: child,
        ),
      ),
    );
  }
}

class SkeletonCard extends StatelessWidget {
  const SkeletonCard({this.height = 88, super.key});
  final double height;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: SkeletonLine(height: height),
  );
}

/// Delays the skeleton to avoid a flash during fast local loads.
class HomeLoadingState extends StatefulWidget {
  const HomeLoadingState({super.key});
  @override
  State<HomeLoadingState> createState() => _HomeLoadingStateState();
}

class _HomeLoadingStateState extends State<HomeLoadingState> {
  Timer? _delay;
  bool _ready = false;
  @override
  void initState() {
    super.initState();
    _delay = Timer(const Duration(milliseconds: 150), () {
      if (mounted) setState(() => _ready = true);
    });
  }

  @override
  void dispose() {
    _delay?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => !_ready
      ? const Center(child: CircularProgressIndicator())
      : Semantics(
          label: 'Loading workspace',
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: const [
                  SkeletonLine(width: 128, height: 28),
                  SizedBox(height: 20),
                  SkeletonCard(height: 48),
                  SkeletonCard(height: 172),
                  SkeletonCard(),
                  SkeletonCard(),
                  SkeletonCard(),
                ],
              ),
            ),
          ),
        );
}
