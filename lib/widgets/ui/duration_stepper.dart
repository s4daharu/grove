import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/app_text.dart';
import '../../theme/app_tokens.dart';
import '../work_entry_tile.dart' show formatEntryDuration;

class DurationStepper extends StatefulWidget {
  const DurationStepper({
    required this.minutes,
    required this.onChanged,
    this.onCustomize,
    this.seconds = 0,
    super.key,
  });
  final int minutes;
  final int seconds;
  final VoidCallback? onCustomize;
  final ValueChanged<int> onChanged;
  @override
  State<DurationStepper> createState() => _DurationStepperState();
}

class _DurationStepperState extends State<DurationStepper> {
  Timer? _repeat;
  void _tick(int delta) {
    HapticFeedback.lightImpact();
    final nextMinutes = widget.minutes + delta;
    final minimum = widget.seconds == 0 ? 1 : 0;
    widget.onChanged(nextMinutes < minimum ? minimum : nextMinutes);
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
        side: BorderSide(color: Theme.of(context).colorScheme.outline),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.sm),
        ),
      ),
      onPressed: () => _tick(direction * 5),
      icon: Icon(direction < 0 ? Icons.remove_rounded : Icons.add_rounded),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final readout = FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        formatEntryDuration(
          Duration(minutes: widget.minutes, seconds: widget.seconds),
        ),
        style: AppText.numeralL.copyWith(color: theme.grove.ink),
      ),
    );
    // Hold both targets still as a new digit or unit changes the readout.
    return SizedBox(
      width: 296,
      child: Row(
        children: [
          _button(-1),
          const SizedBox(width: Space.s2),
          Expanded(
            child: widget.onCustomize == null
                ? readout
                : TextButton(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.all(Space.s1),
                    ),
                    onPressed: widget.onCustomize,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          height:
                              MediaQuery.textScalerOf(
                                context,
                              ).scale(AppText.numeralL.fontSize!) *
                              AppText.numeralL.height!,
                          child: readout,
                        ),
                        Text(
                          'Custom',
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: theme.grove.brand,
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
          const SizedBox(width: Space.s2),
          _button(1),
        ],
      ),
    );
  }
}
