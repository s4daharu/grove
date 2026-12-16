import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/app_text.dart';
import '../../theme/app_tokens.dart';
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
    child: IconButton.outlined(
      tooltip: direction < 0 ? 'Decrease duration' : 'Increase duration',
      style: IconButton.styleFrom(
        minimumSize: const Size(48, 48),
        backgroundColor: Theme.of(context).grove.surface,
        foregroundColor: Theme.of(context).grove.ink,
        side: BorderSide(color: Theme.of(context).grove.hairline),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.sm),
        ),
      ),
      onPressed: () => _tick(direction * 5),
      icon: Icon(direction < 0 ? Icons.remove_rounded : Icons.add_rounded),
    ),
  );
  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      _button(-1),
      const SizedBox(width: Space.s4),
      Flexible(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            formatDuration(Duration(minutes: widget.minutes)),
            style: AppText.numeralL.copyWith(
              color: Theme.of(context).grove.ink,
            ),
          ),
        ),
      ),
      const SizedBox(width: Space.s4),
      _button(1),
    ],
  );
}
