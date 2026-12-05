import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../screens/workspace_controller.dart';
import '../theme/app_theme.dart';

class TimerMiniPlayer extends StatelessWidget {
  const TimerMiniPlayer({
    required this.workspace,
    required this.onLogSession,
    this.onOpenFocus,
    super.key,
  });

  final WorkspaceController workspace;
  final VoidCallback onLogSession;
  final VoidCallback? onOpenFocus;

  String _formatDigits(Duration duration) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (hours > 0) {
      return '$hours:$minutes:$seconds';
    }
    return '$minutes:$seconds';
  }

  String _spokenElapsed(Duration duration) {
    String unit(int n, String singular) => '$n $singular${n == 1 ? '' : 's'}';
    return [
      if (duration.inHours > 0) unit(duration.inHours, 'hour'),
      unit(duration.inMinutes.remainder(60), 'minute'),
      unit(duration.inSeconds.remainder(60), 'second'),
    ].join(', ');
  }

  @override
  Widget build(BuildContext context) {
    if (!workspace.hasTimerActive) {
      return const SizedBox.shrink();
    }

    final theme = Theme.of(context);
    final isRunning = workspace.isTimerRunning;
    final title = workspace.timerTitle.trim().isEmpty
        ? 'Live Focus Session'
        : workspace.timerTitle.trim();
    final details = '${workspace.timerProject} · ${workspace.timerCategory}';
    final elapsed = workspace.timerElapsed;
    final status = isRunning ? 'Running' : 'Paused';
    final stackTime = MediaQuery.textScalerOf(context).scale(13) >= 22;
    final time = Text(
      _formatDigits(elapsed),
      style: theme.textTheme.titleMedium?.copyWith(
        fontWeight: FontWeight.w800,
        fontFeatures: const [FontFeature.tabularFigures()],
        color: isRunning ? theme.appForest : theme.appInk,
      ),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Material(
        elevation: theme.grove.dark ? 0 : 6,
        shadowColor: Colors.black.withValues(alpha: 0.25),
        color: theme.grove.surfaceRaised,
        borderRadius: BorderRadius.circular(Radii.lg),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(Radii.lg),
            border: Border.all(
              color: isRunning ? theme.appForest : theme.appLine,
              width: 1.5,
            ),
          ),
          child: Stack(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Semantics(
                      container: true,
                      button: onOpenFocus != null,
                      label: 'Focus session: $title',
                      value:
                          '$status, ${workspace.timerProject}, '
                          '${workspace.timerCategory}, ${_spokenElapsed(elapsed)}',
                      onTap: onOpenFocus,
                      excludeSemantics: true,
                      child: InkWell(
                        onTap: onOpenFocus,
                        borderRadius: BorderRadius.circular(Radii.lg),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 56),
                          child: Padding(
                            padding: const EdgeInsetsDirectional.fromSTEB(
                              14,
                              4,
                              0,
                              4,
                            ),
                            child: Row(
                              children: [
                                _PulsingDot(isRunning: isRunning),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        title,
                                        maxLines: stackTime ? 2 : 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.titleMedium
                                            ?.copyWith(fontSize: 13),
                                      ),
                                      Text(
                                        details,
                                        maxLines: stackTime ? 2 : 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(fontSize: 13),
                                      ),
                                      if (stackTime) time,
                                    ],
                                  ),
                                ),
                                if (!stackTime) ...[
                                  const SizedBox(width: 8),
                                  time,
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(8, 4, 18, 4),
                    child: IconButton(
                      iconSize: 22,
                      padding: EdgeInsets.zero,
                      tooltip: isRunning ? 'Pause timer' : 'Resume timer',
                      constraints: const BoxConstraints(
                        minWidth: 48,
                        minHeight: 48,
                      ),
                      icon: Icon(
                        isRunning
                            ? Icons.pause_circle_filled_rounded
                            : Icons.play_circle_fill_rounded,
                        color: theme.appForest,
                      ),
                      onPressed: () {
                        HapticFeedback.lightImpact();
                        if (isRunning) {
                          workspace.pauseTimer();
                        } else {
                          workspace.startTimer();
                        }
                      },
                    ),
                  ),
                ],
              ),
              Positioned(
                left: 18,
                right: 18,
                bottom: 0,
                child: IgnorePointer(
                  child: ExcludeSemantics(
                    child: LinearProgressIndicator(
                      value: elapsed.inSeconds.remainder(3600) / 3600,
                      minHeight: 2,
                      color: theme.grove.brand,
                      backgroundColor: theme.grove.hairline,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PulsingDot extends StatefulWidget {
  const _PulsingDot({required this.isRunning});

  final bool isRunning;

  @override
  State<_PulsingDot> createState() => _PulsingDotState();
}

class _PulsingDotState extends State<_PulsingDot>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  void _syncAnimation() {
    final animate =
        widget.isRunning && !MediaQuery.disableAnimationsOf(context);
    if (animate && !_controller.isAnimating) {
      _controller.repeat(reverse: true);
    } else if (!animate) {
      _controller.stop();
    }
  }

  @override
  void didUpdateWidget(covariant _PulsingDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncAnimation();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isRunning || MediaQuery.disableAnimationsOf(context)) {
      return Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(
          color: widget.isRunning
              ? Theme.of(context).grove.accent
              : Theme.of(context).grove.inkMuted,
          shape: BoxShape.circle,
        ),
      );
    }

    final dotColor = Theme.of(context).grove.accent;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: dotColor,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: dotColor.withValues(
                  alpha: 0.4 + 0.5 * _controller.value,
                ),
                blurRadius: 4 + 6 * _controller.value,
                spreadRadius: 1 + 2 * _controller.value,
              ),
            ],
          ),
        );
      },
    );
  }
}
