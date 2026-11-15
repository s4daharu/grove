import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/app_text.dart';
import '../work_entry_tile.dart' show formatDuration;

class DurationStepper extends StatefulWidget {
  const DurationStepper({
    required this.minutes,
    required this.onChanged,
    super.key,
  });
  final int minutes;
  final ValueChanged<int> onChanged;
  @override
  State<DurationStepper> createState() => _DurationStepperState();
}

class _DurationStepperState extends State<DurationStepper> {
  Timer? _repeat;
  void _tick(int delta) {
    HapticFeedback.lightImpact();
    final nextMinutes = widget.minutes + delta;
    widget.onChanged(nextMinutes < 1 ? 1 : nextMinutes);
  }

  void _stop() {
    _repeat?.cancel();
    _repeat = null;
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  Widget _button(int direction) => GestureDetector(
    onLongPressStart: (_) {
      _tick(direction * 15);
      _repeat = Timer.periodic(
        const Duration(milliseconds: 180),
        (_) => _tick(direction * 15),
      );
    },
    onLongPressEnd: (_) => _stop(),
    onLongPressCancel: _stop,
    child: IconButton.filledTonal(
      tooltip: direction < 0 ? 'Decrease duration' : 'Increase duration',
      style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
      onPressed: () => _tick(direction * 5),
      icon: Icon(direction < 0 ? Icons.remove_rounded : Icons.add_rounded),
    ),
  );
  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      _button(-1),
      const SizedBox(width: 16),
      Flexible(
        child: FittedBox(
          child: Text(
            formatDuration(Duration(minutes: widget.minutes)),
            style: AppText.numeralL,
          ),
        ),
      ),
      const SizedBox(width: 16),
      _button(1),
    ],
  );
}
