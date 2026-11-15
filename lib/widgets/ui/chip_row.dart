import 'package:flutter/material.dart';
import '../../theme/app_tokens.dart';

class ChipRow extends StatefulWidget {
  const ChipRow({required this.children, this.selectedIndex, super.key});
  final List<Widget> children;
  final int? selectedIndex;
  @override
  State<ChipRow> createState() => _ChipRowState();
}

class _ChipRowState extends State<ChipRow> {
  final _controller = ScrollController();
  List<GlobalKey> _keys = [];
  @override
  void initState() {
    super.initState();
    _controller.addListener(_onScroll);
    _revealSelected();
  }

  void _onScroll() {
    if (mounted) setState(() {});
  }

  void _revealSelected() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_controller.hasClients) return;
      final index = widget.selectedIndex;
      if (index != null && index >= 0 && index < _keys.length) {
        final target = _keys[index].currentContext?.findRenderObject();
        if (target != null) {
          _controller.position.ensureVisible(
            target,
            alignment: .5,
            duration: Motion.duration(context),
            curve: Motion.curve,
          );
        }
      }
      setState(() {});
    });
  }

  @override
  void didUpdateWidget(covariant ChipRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedIndex != widget.selectedIndex ||
        oldWidget.children.length != widget.children.length) {
      _revealSelected();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_keys.length != widget.children.length) {
      _keys = List.generate(widget.children.length, (_) => GlobalKey());
    }
    final left = _controller.hasClients && _controller.offset > 1;
    final right =
        _controller.hasClients &&
        _controller.position.hasContentDimensions &&
        _controller.offset < _controller.position.maxScrollExtent - 1;
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (bounds) => LinearGradient(
        colors: [
          left ? Colors.transparent : Colors.black,
          Colors.black,
          Colors.black,
          right ? Colors.transparent : Colors.black,
        ],
        stops: const [0, .04, .96, 1],
      ).createShader(bounds),
      child: SingleChildScrollView(
        controller: _controller,
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (var index = 0; index < widget.children.length; index++)
              Padding(
                key: _keys[index],
                padding: const EdgeInsets.only(right: 8),
                child: widget.children[index],
              ),
          ],
        ),
      ),
    );
  }
}
