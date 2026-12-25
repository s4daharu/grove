import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../screens/workspace_controller.dart';
import '../theme/app_theme.dart';
import '../theme/timer_display.dart';
import 'ui/grove_nav_bar.dart';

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
    final g = theme.grove;
    final isRunning = workspace.isTimerRunning;
    final ink = isRunning ? g.onLive : g.ink;
    final mutedInk = isRunning ? g.onLive : g.inkMuted;
    final title = workspace.timerTitle.trim().isEmpty
        ? 'Live Focus Session'
        : workspace.timerTitle.trim();
    final measured = workspace.timerElapsed;
    final elapsed = measured.isNegative ? Duration.zero : measured;
    final status = isRunning ? 'Running' : 'Paused';
    final details = [
      status,
      workspace.timerProject,
      workspace.timerCategory,
    ].where((detail) => detail.trim().isNotEmpty);
    // On a short landscape phone a third row can take nearly all the
    // remaining space. Use the extra width for the clock instead.
    final size = MediaQuery.sizeOf(context);
    final largeText = MediaQuery.textScalerOf(context).scale(13) >= 22;
    final stackTime = largeText && !(size.width >= 480 && size.height < 480);
    final showChevron = onOpenFocus != null && !largeText && size.width >= 360;
    final time = Text(
      formatLiveTimer(elapsed),
      maxLines: 1,
      style: theme.textTheme.titleMedium?.copyWith(
        fontWeight: FontWeight.w700,
        fontFeatures: const [FontFeature.tabularFigures()],
        color: ink,
      ),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: GroveNavigationChrome(
        radius: Radii.md,
        color: isRunning ? g.live : null,
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                container: true,
                button: onOpenFocus != null,
                label: 'Focus session: $title',
                value: [...details, _spokenElapsed(elapsed)].join(', '),
                onTap: onOpenFocus,
                excludeSemantics: true,
                child: InkWell(
                  onTap: onOpenFocus,
                  borderRadius: BorderRadius.circular(Radii.md),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 56),
                    child: Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(
                        10,
                        6,
                        4,
                        6,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: isRunning
                                  ? g.onLive.withValues(alpha: .12)
                                  : g.brandSoft,
                              borderRadius: BorderRadius.circular(Radii.sm),
                            ),
                            child: Icon(
                              Icons.timer_outlined,
                              color: isRunning ? g.onLive : g.onBrandSoft,
                              size: 19,
                            ),
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  title,
                                  maxLines: stackTime ? 2 : 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontSize: 13,
                                    color: ink,
                                  ),
                                ),
                                Text(
                                  details.join(' · '),
                                  maxLines: stackTime ? 2 : 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontSize: 11,
                                    color: mutedInk,
                                  ),
                                ),
                                if (stackTime)
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: AlignmentDirectional.centerStart,
                                    child: time,
                                  ),
                              ],
                            ),
                          ),
                          if (!stackTime) ...[const SizedBox(width: 8), time],
                          if (showChevron)
                            Icon(
                              Icons.chevron_right_rounded,
                              color: mutedInk,
                              size: 16,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 2),
              child: IconButton(
                iconSize: 22,
                padding: EdgeInsets.zero,
                tooltip: isRunning ? 'Pause timer' : 'Resume timer',
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                icon: Icon(
                  isRunning ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  color: isRunning ? g.onLive : g.brand,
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
      ),
    );
  }
}
