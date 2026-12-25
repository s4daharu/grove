import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import '../theme/timer_display.dart';
import '../widgets/ui/grove_sheet.dart';
import '../widgets/ui/discard_review_sheet.dart';
import '../widgets/ui/chip_row.dart';
import '../widgets/ui/category_pill.dart';
import '../widgets/ui/project_picker.dart';
import '../models/work_entry.dart';
import 'workspace_controller.dart';

enum _FocusMenuAction { discard }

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
          scrollHeader: true,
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
                final dial = Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        'Focus session',
                        textAlign: TextAlign.center,
                        style: AppText.ledgerHeading.copyWith(color: g.ink),
                      ),
                    ),
                    if (timerTitle.isNotEmpty) ...[
                      const SizedBox(height: Space.s2),
                      Text(
                        timerTitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: AppText.body.copyWith(color: g.inkMuted),
                      ),
                    ],
                    const SizedBox(height: Space.s8),
                    Semantics(
                      liveRegion: true,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            running ? Icons.circle : Icons.pause_circle_outline,
                            size: running ? 9 : 16,
                            color: g.brand,
                          ),
                          const SizedBox(width: Space.s2),
                          Flexible(
                            child: Text(
                              running ? 'Running' : 'Paused',
                              style: AppText.title3.copyWith(color: g.brand),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: Space.s4),
                    Semantics(
                      label: 'Focus session elapsed time',
                      value: spokenTime,
                      excludeSemantics: true,
                      child: _ElapsedClock(digits),
                    ),
                    const SizedBox(height: Space.s1),
                    ExcludeSemantics(
                      child: Text(
                        'Elapsed time',
                        style: AppText.body.copyWith(color: g.inkMuted),
                      ),
                    ),
                  ],
                );
                final pause = FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(48, 52),
                    padding: const EdgeInsets.symmetric(
                      horizontal: Space.s3,
                      vertical: Space.s3,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(Radii.sm),
                    ),
                    backgroundColor: g.brandFill,
                    foregroundColor: g.onBrandFill,
                  ),
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    running ? workspace.pauseTimer() : workspace.startTimer();
                  },
                  icon: Icon(
                    running ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  ),
                  label: Text(running ? 'Pause' : 'Resume'),
                );
                final review = FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(48, 52),
                    padding: const EdgeInsets.symmetric(
                      horizontal: Space.s3,
                      vertical: Space.s3,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(Radii.sm),
                    ),
                    backgroundColor: g.brandSoft,
                    foregroundColor: g.onBrandSoft,
                  ),
                  onPressed: () {
                    Navigator.pop(context);
                    widget.onLog();
                  },
                  icon: const Icon(Icons.check_rounded),
                  label: const Text(
                    'Review & log',
                    textAlign: TextAlign.center,
                  ),
                );
                final focusActions = Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    LayoutBuilder(
                      builder: (context, constraints) {
                        if (constraints.maxWidth <
                            MediaQuery.textScalerOf(context).scale(310)) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              pause,
                              const SizedBox(height: Space.s2),
                              review,
                            ],
                          );
                        }
                        return Row(
                          children: [
                            Expanded(flex: 3, child: pause),
                            const SizedBox(width: Space.s2),
                            Expanded(flex: 4, child: review),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: Space.s8),
                    Divider(height: 1, color: g.hairline),
                    const SizedBox(height: Space.s5),
                    Semantics(
                      header: true,
                      child: Text(
                        'Session details',
                        style: AppText.ledgerSection.copyWith(color: g.ink),
                      ),
                    ),
                    const SizedBox(height: Space.s4),
                    Text(
                      'Session title',
                      style: AppText.label.copyWith(color: g.inkMuted),
                    ),
                    const SizedBox(height: Space.s1),
                    TextField(
                      controller: _title,
                      textCapitalization: TextCapitalization.sentences,
                      onChanged: (value) =>
                          workspace.updateTimerDetails(title: value),
                      decoration: InputDecoration(
                        hintText: 'What are you working on?',
                        isDense: true,
                        fillColor: g.canvas,
                      ),
                    ),
                    const SizedBox(height: Space.s3),
                    TextButton(
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: Space.s1,
                          vertical: Space.s2,
                        ),
                      ),
                      onPressed: _editDetails,
                      child: Row(
                        children: [
                          const Icon(Icons.tune_rounded, size: 18),
                          const SizedBox(width: Space.s2),
                          Expanded(child: Text(details)),
                          const Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 18,
                          ),
                        ],
                      ),
                    ),
                  ],
                );
                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: Space.s3),
                      child: Row(
                        children: [
                          Flexible(
                            fit: FlexFit.tight,
                            child: Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: TextButton.icon(
                                style: TextButton.styleFrom(
                                  foregroundColor: g.brand,
                                  minimumSize: const Size(48, 48),
                                ),
                                onPressed: () => Navigator.pop(context),
                                icon: const Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                ),
                                label: const Text('Minimize'),
                              ),
                            ),
                          ),
                          PopupMenuButton<_FocusMenuAction>(
                            tooltip: 'Focus actions',
                            icon: const Icon(Icons.more_horiz_rounded),
                            style: IconButton.styleFrom(
                              minimumSize: const Size.square(48),
                              foregroundColor: g.brand,
                            ),
                            popUpAnimationStyle:
                                MediaQuery.disableAnimationsOf(context)
                                ? AnimationStyle.noAnimation
                                : null,
                            itemBuilder: (context) => const [
                              PopupMenuItem(
                                value: _FocusMenuAction.discard,
                                child: Text('Discard session'),
                              ),
                            ],
                            onSelected: (_) => _discard(),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: Space.s6),
                      child: Divider(height: 1, color: g.hairline),
                    ),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, constraints) =>
                            SingleChildScrollView(
                              padding: EdgeInsets.fromLTRB(
                                Space.s6,
                                Space.s7,
                                Space.s6,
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
                                        const SizedBox(height: Space.s7),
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

/// Not every font size and weight has even digits. Measure advances once, not every tick,
/// and space each glyph to the widest digit without splitting the time into
/// separate labels. Keep separators narrow and scale the whole clock only
/// when an unusually long session or large text would exceed the viewport.
class _ElapsedClock extends StatefulWidget {
  const _ElapsedClock(this.digits);
  final String digits;

  @override
  State<_ElapsedClock> createState() => _ElapsedClockState();
}

class _ElapsedClockState extends State<_ElapsedClock> {
  late TextStyle _style;
  late Map<String, double> _spacing;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _style = AppText.ledgerDisplay.copyWith(
      color: Theme.of(context).grove.ink,
      fontSize: 76,
      height: 1.1,
      letterSpacing: 0,
      fontFeatures: const [
        FontFeature.tabularFigures(),
        FontFeature.disable('kern'),
      ],
    );
    final painter = TextPainter(
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    );
    final widths = <String, double>{};
    for (var number = 0; number <= 9; number++) {
      painter.text = TextSpan(text: '$number', style: _style);
      painter.layout();
      widths['$number'] = painter.computeLineMetrics().single.width;
    }
    painter.dispose();
    final widest = widths.values.reduce((a, b) => a > b ? a : b);
    _spacing = widths.map((digit, width) => MapEntry(digit, widest - width));
  }

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text.rich(
      TextSpan(
        children: [
          for (final glyph in widget.digits.split(''))
            TextSpan(
              text: glyph,
              style: TextStyle(letterSpacing: _spacing[glyph] ?? 0),
            ),
        ],
      ),
      style: _style,
      textDirection: TextDirection.ltr,
      maxLines: 1,
    ),
  );
}
