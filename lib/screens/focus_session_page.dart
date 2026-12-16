import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import '../theme/timer_display.dart';
import '../widgets/ui/grove_card.dart';
import '../widgets/ui/ring_progress.dart';
import '../widgets/ui/grove_sheet.dart';
import '../widgets/ui/discard_review_sheet.dart';
import '../widgets/ui/chip_row.dart';
import '../widgets/ui/category_pill.dart';
import '../widgets/ui/project_picker.dart';
import '../models/work_entry.dart';
import 'workspace_controller.dart';

Future<void> showFocusSession(
  BuildContext context, {
  required WorkspaceController workspace,
  required VoidCallback onLog,
}) => Navigator.of(context).push(
  PageRouteBuilder<void>(
    transitionDuration: Motion.duration(context, Motion.slow),
    reverseTransitionDuration: Motion.duration(context),
    pageBuilder: (_, _, _) =>
        FocusSessionPage(workspace: workspace, onLog: onLog),
    transitionsBuilder: (_, animation, _, child) => FadeTransition(
      opacity: animation,
      child: SlideTransition(
        position: Tween(
          begin: const Offset(0, .04),
          end: Offset.zero,
        ).animate(CurvedAnimation(parent: animation, curve: Motion.curve)),
        child: child,
      ),
    ),
  ),
);

class FocusSessionPage extends StatefulWidget {
  const FocusSessionPage({
    required this.workspace,
    required this.onLog,
    super.key,
  });
  final WorkspaceController workspace;
  final VoidCallback onLog;
  @override
  State<FocusSessionPage> createState() => _FocusSessionPageState();
}

class _FocusSessionPageState extends State<FocusSessionPage> {
  late final _title = TextEditingController(text: widget.workspace.timerTitle);
  late final _project = TextEditingController(
    text: widget.workspace.timerProject,
  );
  @override
  void dispose() {
    _title.dispose();
    _project.dispose();
    super.dispose();
  }

  Future<void> _editDetails() async {
    final workspace = widget.workspace;
    final project = _project..text = workspace.timerProject;
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => GroveSheet(
          title: 'Session details',
          actions: FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Done'),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Category', style: Theme.of(context).textTheme.titleMedium),
              ChipRow(
                selectedIndex: workCategories.indexOf(workspace.timerCategory),
                children: [
                  for (final category in workCategories)
                    CategoryPill(
                      category: category,
                      selected: category == workspace.timerCategory,
                      onTap: () => update(
                        () => workspace.updateTimerDetails(category: category),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Text('Project', style: Theme.of(context).textTheme.titleMedium),
              ProjectPicker(
                projects: workspace.projects,
                controller: project,
                onChanged: (value) {
                  if (value.trim().isNotEmpty) {
                    workspace.updateTimerDetails(project: value);
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _discard() async {
    final discard = await showDiscardReviewSheet(
      context,
      title: 'Discard session?',
      explanation: 'The timer will reset without logging an entry.',
      keepLabel: 'Keep session',
      discardLabel: 'Discard',
    );
    if (discard != true || !mounted) return;
    HapticFeedback.mediumImpact();
    widget.workspace.resetTimer();
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final g = theme.grove;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: g.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: g.canvas,
        body: SafeArea(
          child: GestureDetector(
            onVerticalDragEnd: (details) {
              if ((details.primaryVelocity ?? 0) > 400) {
                Navigator.pop(context);
              }
            },
            child: ListenableBuilder(
              listenable: widget.workspace,
              builder: (context, _) {
                final workspace = widget.workspace;
                final running = workspace.isTimerRunning;
                final elapsed = workspace.timerElapsed;
                final digits = formatLiveTimer(elapsed);
                final timerTitle = workspace.timerTitle.trim();
                final details =
                    '${workspace.timerProject} · ${workspace.timerCategory}';
                final seconds = elapsed.isNegative ? 0 : elapsed.inSeconds;
                final hours = seconds ~/ 3600;
                final minutes = seconds ~/ 60 % 60;
                final withinMinute = seconds % 60;
                final spokenTime = [
                  if (hours > 0) '$hours ${hours == 1 ? 'hour' : 'hours'}',
                  '$minutes ${minutes == 1 ? 'minute' : 'minutes'}',
                  '$withinMinute ${withinMinute == 1 ? 'second' : 'seconds'}',
                ].join(' ');
                final headerStyle = TextButton.styleFrom(
                  foregroundColor: g.ink,
                  minimumSize: const Size(48, 48),
                );

                final dial = Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        'Focus session',
                        textAlign: TextAlign.center,
                        style: AppText.title1.copyWith(
                          color: g.ink,
                          fontSize: 34,
                        ),
                      ),
                    ),
                    if (timerTitle.isNotEmpty) ...[
                      const SizedBox(height: Space.s1),
                      Text(
                        timerTitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: AppText.body.copyWith(color: g.inkMuted),
                      ),
                    ],
                    const SizedBox(height: Space.s5),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 256),
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: LayoutBuilder(
                          builder: (context, constraints) => DecoratedBox(
                            decoration: BoxDecoration(
                              color: g.surface,
                              shape: BoxShape.circle,
                            ),
                            child: RingProgress(
                              size: constraints.maxWidth,
                              semanticLabel: 'Focus session elapsed time',
                              color: g.brandFill,
                              value: (seconds % 3600) / 3600,
                              child: Padding(
                                padding: const EdgeInsets.all(Space.s6),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Semantics(
                                      value: spokenTime,
                                      child: ExcludeSemantics(
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text(
                                            digits,
                                            style: AppText.numeralXL.copyWith(
                                              color: g.ink,
                                              fontSize: 56,
                                              height: 1.12,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: Space.s3),
                                    Semantics(
                                      liveRegion: true,
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          color: running
                                              ? g.brandSoft
                                              : g.surface,
                                          border: Border.all(
                                            color: running
                                                ? g.brandSoft
                                                : theme.colorScheme.outline,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            Radii.full,
                                          ),
                                        ),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: Space.s3,
                                            vertical: Space.s2,
                                          ),
                                          child: Text(
                                            running ? 'RUNNING' : 'PAUSED',
                                            style: AppText.eyebrow.copyWith(
                                              color: running
                                                  ? g.brand
                                                  : g.inkMuted,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
                final controls = Wrap(
                  alignment: WrapAlignment.center,
                  spacing: Space.s2,
                  runSpacing: Space.s3,
                  children: [
                    _FocusControl(
                      label: 'Discard',
                      actionLabel: 'Discard session',
                      icon: Icons.close_rounded,
                      intent: _FocusControlIntent.destructive,
                      onTap: _discard,
                    ),
                    _FocusControl(
                      label: running ? 'Pause' : 'Resume',
                      icon: running
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                      intent: _FocusControlIntent.primary,
                      onTap: () {
                        HapticFeedback.lightImpact();
                        running
                            ? workspace.pauseTimer()
                            : workspace.startTimer();
                      },
                    ),
                    _FocusControl(
                      label: 'Log',
                      actionLabel: 'Log session',
                      icon: Icons.check_rounded,
                      intent: _FocusControlIntent.complete,
                      onTap: () {
                        Navigator.pop(context);
                        widget.onLog();
                      },
                    ),
                  ],
                );
                final sessionDetails = GroveCard(
                  radius: Radii.sm,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          'SESSION DETAILS',
                          style: AppText.eyebrow.copyWith(color: g.inkMuted),
                        ),
                      ),
                      const SizedBox(height: Space.s2),
                      TextField(
                        controller: _title,
                        textCapitalization: TextCapitalization.sentences,
                        onChanged: (value) =>
                            workspace.updateTimerDetails(title: value),
                        decoration: const InputDecoration(
                          labelText: 'Session title',
                          hintText: 'What are you working on?',
                        ),
                      ),
                      const SizedBox(height: Space.s2),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: TextButton.icon(
                          onPressed: _editDetails,
                          icon: const Icon(Icons.tune_rounded, size: 18),
                          label: Text(details),
                        ),
                      ),
                    ],
                  ),
                );
                final focusActions = Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Center(child: controls),
                    const SizedBox(height: Space.s6),
                    sessionDetails,
                  ],
                );
                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: Space.s2),
                      child: Row(
                        children: [
                          TextButton.icon(
                            style: headerStyle,
                            onPressed: () => Navigator.pop(context),
                            icon: const Icon(Icons.keyboard_arrow_down_rounded),
                            label: const Text('Minimize'),
                          ),
                          Expanded(
                            child: Tooltip(
                              message: 'Session details: $details',
                              excludeFromSemantics: true,
                              child: TextButton(
                                style: headerStyle,
                                onPressed: _editDetails,
                                child: Text(
                                  details,
                                  textAlign: TextAlign.end,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, constraints) =>
                            SingleChildScrollView(
                              padding: EdgeInsets.fromLTRB(
                                Space.gutter(context),
                                Space.s5,
                                Space.gutter(context),
                                Space.s6,
                              ),
                              child: constraints.maxWidth > 600
                                  ? Row(
                                      children: [
                                        Expanded(child: Center(child: dial)),
                                        const SizedBox(width: Space.s6),
                                        Expanded(child: focusActions),
                                      ],
                                    )
                                  : Column(
                                      children: [
                                        dial,
                                        const SizedBox(height: Space.s6),
                                        focusActions,
                                      ],
                                    ),
                            ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

enum _FocusControlIntent { primary, complete, destructive }

class _FocusControl extends StatelessWidget {
  const _FocusControl({
    required this.label,
    required this.icon,
    required this.onTap,
    required this.intent,
    this.actionLabel,
  });

  final String label;
  final String? actionLabel;
  final IconData icon;
  final VoidCallback onTap;
  final _FocusControlIntent intent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final g = theme.grove;
    final primary = intent == _FocusControlIntent.primary;
    final (background, foreground) = switch (intent) {
      _FocusControlIntent.primary => (g.brandFill, g.onBrandFill),
      _FocusControlIntent.complete => (g.surfaceRaised, g.brand),
      _FocusControlIntent.destructive => (g.dangerSoft, g.danger),
    };

    return SizedBox(
      width: primary ? 92 : 76,
      child: Column(
        children: [
          SizedBox(
            height: 76,
            child: Center(
              child: IconButton.filled(
                tooltip: actionLabel ?? label,
                onPressed: onTap,
                style: IconButton.styleFrom(
                  minimumSize: Size.square(primary ? 76 : 52),
                  backgroundColor: background,
                  foregroundColor: foreground,
                  side: intent == _FocusControlIntent.complete
                      ? BorderSide(color: theme.colorScheme.outline)
                      : null,
                ),
                icon: Icon(icon, size: primary ? 32 : 22),
              ),
            ),
          ),
          const SizedBox(height: Space.s1),
          ExcludeSemantics(
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: AppText.caption.copyWith(color: g.inkMuted),
            ),
          ),
        ],
      ),
    );
  }
}
