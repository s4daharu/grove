import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';
import '../widgets/ui/ring_progress.dart';
import '../widgets/ui/grove_sheet.dart';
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
    final discard = await showModalBottomSheet<bool>(
      context: context,
      useSafeArea: true,
      builder: (context) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Discard session?',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            const Text('This timer will be reset without logging an entry.'),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).grove.danger,
                foregroundColor: Theme.of(context).grove.canvas,
              ),
              child: const Text('Discard'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Keep session'),
            ),
          ],
        ),
      ),
    );
    if (discard != true || !mounted) return;
    HapticFeedback.mediumImpact();
    widget.workspace.resetTimer();
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    const g = GroveTokens.night;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Theme(
        data: buildAppTheme(brightness: Brightness.dark),
        child: Scaffold(
          body: DecoratedBox(
            decoration: BoxDecoration(gradient: g.heroGradient),
            child: SafeArea(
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
                    final elapsed = workspace.timerElapsed;
                    final digits =
                        '${elapsed.inMinutes.toString().padLeft(2, '0')}:'
                        '${elapsed.inSeconds.remainder(60).toString().padLeft(2, '0')}';
                    final ring = RingProgress(
                      size: 260,
                      semanticLabel: 'Focus session, 60 minute cycle',
                      value: elapsed.inSeconds.remainder(3600) / 3600,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Semantics(
                            value:
                                '${elapsed.inMinutes} minutes '
                                '${elapsed.inSeconds.remainder(60)} seconds',
                            child: ExcludeSemantics(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                ),
                                child: FittedBox(
                                  child: Text(
                                    digits,
                                    style: AppText.numeralXL.copyWith(
                                      color: workspace.isTimerRunning
                                          ? g.heroText
                                          : g.heroMuted,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Semantics(
                            liveRegion: true,
                            child: Text(
                              workspace.isTimerRunning ? 'RUNNING' : 'PAUSED',
                              style: AppText.eyebrow.copyWith(
                                color: g.heroMuted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                    final controls = Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextField(
                          controller: _title,
                          textAlign: TextAlign.center,
                          onChanged: (value) =>
                              workspace.updateTimerDetails(title: value),
                          decoration: const InputDecoration(
                            hintText: 'What are you working on?',
                            border: InputBorder.none,
                          ),
                        ),
                        const SizedBox(height: 32),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            _FocusControl(
                              label: 'Discard',
                              icon: Icons.close_rounded,
                              onTap: _discard,
                            ),
                            _FocusControl(
                              label: workspace.isTimerRunning
                                  ? 'Pause'
                                  : 'Resume',
                              icon: workspace.isTimerRunning
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              primary: true,
                              onTap: () {
                                HapticFeedback.lightImpact();
                                workspace.isTimerRunning
                                    ? workspace.pauseTimer()
                                    : workspace.startTimer();
                              },
                            ),
                            _FocusControl(
                              label: 'Log',
                              icon: Icons.check_rounded,
                              onTap: () {
                                Navigator.pop(context);
                                widget.onLog();
                              },
                            ),
                          ],
                        ),
                      ],
                    );
                    return Column(
                      children: [
                        Row(
                          children: [
                            TextButton.icon(
                              onPressed: () => Navigator.pop(context),
                              icon: const Icon(
                                Icons.keyboard_arrow_down_rounded,
                              ),
                              label: const Text('Minimize'),
                            ),
                            Expanded(
                              child: TextButton(
                                onPressed: _editDetails,
                                child: Text(
                                  '${workspace.timerProject} · ${workspace.timerCategory}',
                                  textAlign: TextAlign.end,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                            const SizedBox(width: 16),
                          ],
                        ),
                        Expanded(
                          child: LayoutBuilder(
                            builder: (context, constraints) =>
                                SingleChildScrollView(
                                  child: Padding(
                                    padding: const EdgeInsets.all(24),
                                    child: constraints.maxWidth > 600
                                        ? Row(
                                            children: [
                                              Expanded(
                                                child: Center(child: ring),
                                              ),
                                              Expanded(child: controls),
                                            ],
                                          )
                                        : Column(
                                            children: [
                                              const SizedBox(height: 24),
                                              ring,
                                              const SizedBox(height: 32),
                                              controls,
                                            ],
                                          ),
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
        ),
      ),
    );
  }
}

class _FocusControl extends StatelessWidget {
  const _FocusControl({
    required this.label,
    required this.icon,
    required this.onTap,
    this.primary = false,
  });
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool primary;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      IconButton.filled(
        tooltip: label,
        onPressed: onTap,
        style: IconButton.styleFrom(
          minimumSize: Size.square(primary ? 88 : 56),
          backgroundColor: primary
              ? Theme.of(context).grove.brandFill
              : Theme.of(context).grove.accent,
          foregroundColor: primary
              ? Theme.of(context).grove.onBrandFill
              : Theme.of(context).grove.onAccent,
        ),
        icon: Icon(icon, size: primary ? 36 : 24),
      ),
      const SizedBox(height: 8),
      SizedBox(
        width: primary ? 88 : 72,
        child: Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 2,
          style: AppText.caption.copyWith(
            color: Theme.of(context).grove.heroMuted,
          ),
        ),
      ),
    ],
  );
}
