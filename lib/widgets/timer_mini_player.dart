import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../screens/workspace_controller.dart';
import '../theme/app_theme.dart';

class TimerMiniPlayer extends StatelessWidget {
  const TimerMiniPlayer({
    required this.workspace,
    required this.onLogSession,
    super.key,
  });

  final WorkspaceController workspace;
  final VoidCallback onLogSession;

  String _formatDigits(Duration duration) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (hours > 0) {
      return '$hours:$minutes:$seconds';
    }
    return '$minutes:$seconds';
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
    final project = workspace.timerProject;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Material(
        elevation: 6,
        shadowColor: Colors.black.withValues(alpha: 0.25),
        color: theme.appSurface,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isRunning ? theme.appForest : theme.appLine,
              width: 1.5,
            ),
          ),
          child: InkWell(
            onTap: onLogSession,
            borderRadius: BorderRadius.circular(18),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  _PulsingDot(isRunning: isRunning),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontSize: 13,
                          ),
                        ),
                        Text(
                          '$project · ${workspace.timerCategory}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _formatDigits(workspace.timerElapsed),
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: isRunning ? theme.appForest : theme.appInk,
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    iconSize: 22,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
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
                  const SizedBox(width: 4),
                  FilledButton(
                    onPressed: onLogSession,
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      minimumSize: const Size(0, 32),
                      backgroundColor: theme.brightness == Brightness.dark
                          ? AppColors.darkCoral
                          : AppColors.coral,
                      foregroundColor: theme.brightness == Brightness.dark
                          ? AppColors.darkPaper
                          : AppColors.ink,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text('Log', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
            ),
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
    )..repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant _PulsingDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isRunning && !_controller.isAnimating) {
      _controller.repeat(reverse: true);
    } else if (!widget.isRunning && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isRunning) {
      return Container(
        width: 10,
        height: 10,
        decoration: const BoxDecoration(
          color: AppColors.yellow,
          shape: BoxShape.circle,
        ),
      );
    }

    final dotColor = Theme.of(context).brightness == Brightness.dark
        ? AppColors.darkCoral
        : AppColors.coral;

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
