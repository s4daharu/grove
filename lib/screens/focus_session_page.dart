import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import '../theme/timer_display.dart';
import '../widgets/ui/grove_sheet.dart';
import '../widgets/ui/discard_review_sheet.dart';
import '../widgets/ui/chip_row.dart';
import '../widgets/ui/category_pill.dart';
import '../widgets/ui/project_picker.dart';
import '../widgets/work_entry_tile.dart' show formatDuration;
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

/// The live session, on top of the work already logged today. It is dark in
/// both themes, so a running session looks unlike the rest of the app.
class FocusSessionPage extends StatelessWidget {
  const FocusSessionPage({
    required this.workspace,
    required this.onLog,
    this.now,
    super.key,
  });
  final WorkspaceController workspace;
  final VoidCallback onLog;
  final DateTime? now;

  static final _theme = buildAppTheme(brightness: Brightness.dark);

  @override
  Widget build(BuildContext context) => Theme(
    data: _theme,
    child: _FocusSession(workspace: workspace, onLog: onLog, now: now),
  );
}

class _FocusSession extends StatefulWidget {
  const _FocusSession({
    required this.workspace,
    required this.onLog,
    required this.now,
  });
  final WorkspaceController workspace;
  final VoidCallback onLog;
  final DateTime? now;
  @override
  State<_FocusSession> createState() => _FocusSessionState();
}

class _FocusSessionState extends State<_FocusSession> {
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

  static const _wideLayout = 600;

  @override
  Widget build(BuildContext context) {
    final g = Theme.of(context).grove;
    final media = MediaQuery.of(context);
    final width = media.size.width - media.padding.horizontal;
    final height = media.size.height - media.padding.vertical;
    // Keep the buttons in reach. When large text or a short screen leaves too
    // little room to pin them, they follow the clock instead.
    final pinsActions =
        width <= _wideLayout && height >= media.textScaler.scale(510);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: g.canvas,
        // As the bottom bar, the buttons stay clear of messages such as a
        // failed save, which would otherwise cover them.
        bottomNavigationBar: pinsActions
            ? SafeArea(
                top: false,
                child: ListenableBuilder(
                  listenable: widget.workspace,
                  builder: (context, _) => _paddedActions(context, width),
                ),
              )
            : null,
        body: SafeArea(
          child: GestureDetector(
            onVerticalDragEnd: (details) {
              if ((details.primaryVelocity ?? 0) > 400) {
                Navigator.pop(context);
              }
            },
            child: ListenableBuilder(
              listenable: widget.workspace,
              builder: (context, _) => Column(
                children: [
                  _header(g),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) => _body(
                        context,
                        constraints,
                        showsActions: !pinsActions,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(GroveTokens g) {
    final style = IconButton.styleFrom(
      minimumSize: const Size.square(48),
      backgroundColor: g.brandSoft,
      foregroundColor: g.ink,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.md),
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: Space.s4,
        vertical: Space.s3,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            tooltip: 'Minimize',
            style: style,
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.keyboard_arrow_down_rounded),
          ),
          PopupMenuButton<_FocusMenuAction>(
            tooltip: 'Focus actions',
            icon: const Icon(Icons.more_horiz_rounded),
            style: style,
            popUpAnimationStyle: MediaQuery.disableAnimationsOf(context)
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
    );
  }

  Widget _paddedActions(BuildContext context, double width) => Padding(
    padding: const EdgeInsets.fromLTRB(Space.s3, Space.s3, Space.s3, Space.s4),
    child: _actions(context, width: width - 2 * Space.s3),
  );

  Widget _body(
    BuildContext context,
    BoxConstraints constraints, {
    required bool showsActions,
  }) {
    final blocks = _TodayBlocks(
      entries: widget.workspace.entries,
      today: calendarDate(widget.now ?? DateTime.now()),
      elapsed: widget.workspace.timerElapsed,
      isRunning: widget.workspace.isTimerRunning,
    );
    final isWide = constraints.maxWidth > _wideLayout;
    if (isWide) {
      return SingleChildScrollView(
        padding: const EdgeInsets.all(Space.s6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _session(context),
                  const SizedBox(height: Space.s7),
                  _actions(
                    context,
                    width: (constraints.maxWidth - 2 * Space.s6 - Space.s8) / 2,
                  ),
                ],
              ),
            ),
            const SizedBox(width: Space.s8),
            Expanded(child: blocks),
          ],
        ),
      );
    }
    return CustomScrollView(
      slivers: [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  Space.s6,
                  Space.s3,
                  Space.s6,
                  Space.s6,
                ),
                child: _session(context),
              ),
              if (showsActions) _paddedActions(context, constraints.maxWidth),
              const Spacer(),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.s3),
                child: blocks,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _session(BuildContext context) {
    final g = Theme.of(context).grove;
    final workspace = widget.workspace;
    final running = workspace.isTimerRunning;
    final elapsed = workspace.timerElapsed;
    final titleStyle = AppText.ledgerHeading.copyWith(
      color: g.ink,
      fontSize: 26,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          label: 'Session title',
          child: TextField(
            controller: _title,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.done,
            minLines: 1,
            maxLines: 2,
            style: titleStyle,
            onChanged: (value) => workspace.updateTimerDetails(title: value),
            decoration: InputDecoration(
              hintText: 'What are you working on?',
              hintMaxLines: 2,
              hintStyle: titleStyle.copyWith(color: g.inkSubtle),
              filled: false,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(vertical: Space.s2),
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: UnderlineInputBorder(
                borderSide: BorderSide(color: g.focusRing, width: 2),
              ),
            ),
          ),
        ),
        Tooltip(
          message: 'Change project and category',
          child: TextButton(
            style: TextButton.styleFrom(
              foregroundColor: g.inkMuted,
              minimumSize: const Size(48, 48),
              padding: EdgeInsets.zero,
            ),
            onPressed: _editDetails,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    '${workspace.timerProject} · ${workspace.timerCategory}',
                    style: AppText.body.copyWith(color: g.inkMuted),
                  ),
                ),
                const SizedBox(width: Space.s1),
                const Icon(Icons.keyboard_arrow_down_rounded, size: 18),
              ],
            ),
          ),
        ),
        const SizedBox(height: Space.s4),
        Semantics(
          liveRegion: true,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                running ? Icons.circle : Icons.pause_rounded,
                size: running ? 10 : 18,
                color: running ? g.live : g.inkMuted,
              ),
              const SizedBox(width: Space.s2),
              Flexible(
                child: Text(
                  running ? 'Running' : 'Paused',
                  style: AppText.title3.copyWith(
                    color: running ? g.live : g.inkMuted,
                  ),
                ),
              ),
            ],
          ),
        ),
        Semantics(
          label: 'Focus session elapsed time',
          value: _spokenTime(elapsed),
          excludeSemantics: true,
          child: _ElapsedClock(
            formatLiveTimer(elapsed),
            color: running ? g.live : g.ink,
          ),
        ),
      ],
    );
  }

  String _spokenTime(Duration elapsed) {
    final seconds = elapsed.isNegative ? 0 : elapsed.inSeconds;
    final hours = seconds ~/ 3600;
    final minutes = seconds ~/ 60 % 60;
    final withinMinute = seconds % 60;
    return [
      if (hours > 0) '$hours ${hours == 1 ? 'hour' : 'hours'}',
      '$minutes ${minutes == 1 ? 'minute' : 'minutes'}',
      '$withinMinute ${withinMinute == 1 ? 'second' : 'seconds'}',
    ].join(' ');
  }

  /// Takes its width, as a scroll view that fills its height cannot measure a
  /// child that uses LayoutBuilder.
  Widget _actions(BuildContext context, {required double width}) {
    final g = Theme.of(context).grove;
    final workspace = widget.workspace;
    final running = workspace.isTimerRunning;
    ButtonStyle style(Color background, Color foreground) =>
        FilledButton.styleFrom(
          minimumSize: const Size(48, 60),
          padding: const EdgeInsets.symmetric(
            horizontal: Space.s3,
            vertical: Space.s3,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Radii.md),
          ),
          backgroundColor: background,
          foregroundColor: foreground,
        );
    final pause = FilledButton.icon(
      style: style(g.brandSoft, g.ink),
      onPressed: () {
        HapticFeedback.lightImpact();
        running ? workspace.pauseTimer() : workspace.startTimer();
      },
      icon: Icon(running ? Icons.pause_rounded : Icons.play_arrow_rounded),
      label: Text(running ? 'Pause' : 'Resume'),
    );
    final finish = FilledButton.icon(
      style: style(g.ink, g.canvas),
      onPressed: () {
        Navigator.pop(context);
        widget.onLog();
      },
      icon: const Icon(Icons.check_rounded),
      label: const Text('Finish and log', textAlign: TextAlign.center),
    );
    final stacks = width < MediaQuery.textScalerOf(context).scale(290);
    if (stacks) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.s2,
        children: [pause, finish],
      );
    }
    return Row(
      spacing: Space.s2,
      children: [
        Expanded(flex: 2, child: pause),
        Expanded(flex: 3, child: finish),
      ],
    );
  }
}

/// Today as a stack: this session above the entries already logged, each as
/// tall as its time.
class _TodayBlocks extends StatelessWidget {
  const _TodayBlocks({
    required this.entries,
    required this.today,
    required this.elapsed,
    required this.isRunning,
  });

  final List<WorkEntry> entries;
  final DateTime today;
  final Duration elapsed;
  final bool isRunning;

  /// More would push the clock away; the rest share one block.
  static const _maximumEntries = 4;

  @override
  Widget build(BuildContext context) {
    final g = Theme.of(context).grove;
    final logged =
        entries.where((entry) => calendarDate(entry.date) == today).toList()
          ..sort((a, b) => b.date.compareTo(a.date));
    final hasRest = logged.length > _maximumEntries;
    final shown = logged.take(hasRest ? _maximumEntries - 1 : _maximumEntries);
    final rest = logged.skip(shown.length).toList();
    Duration sum(Iterable<WorkEntry> work) =>
        work.fold(Duration.zero, (total, entry) => total + entry.duration);
    final session = elapsed.isNegative ? Duration.zero : elapsed;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(Space.s3, 0, Space.s3, Space.s3),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Today, with this session',
                  style: AppText.body.copyWith(color: g.inkMuted),
                ),
              ),
              const SizedBox(width: Space.s3),
              Text(
                formatDuration(sum(logged) + session),
                key: const ValueKey('focus-day-total'),
                style: AppText.title3.copyWith(color: g.ink),
              ),
            ],
          ),
        ),
        _DayBlock(
          key: const ValueKey('focus-session-block'),
          label: 'This session',
          duration: session,
          color: isRunning ? g.live : g.surfaceRaised,
          ink: isRunning ? g.onLive : g.ink,
        ),
        for (final entry in shown)
          _DayBlock(
            label: entry.title,
            duration: entry.duration,
            color: g.category(entry.category).solid,
            ink: g.canvas,
          ),
        if (rest.isNotEmpty)
          _DayBlock(
            label: '${rest.length} more',
            duration: sum(rest),
            color: g.brandSoft,
            ink: g.ink,
          ),
      ],
    );
  }
}

class _DayBlock extends StatelessWidget {
  const _DayBlock({
    required this.label,
    required this.duration,
    required this.color,
    required this.ink,
    super.key,
  });

  final String label;
  final Duration duration;
  final Color color, ink;

  @override
  Widget build(BuildContext context) {
    final style = AppText.label.copyWith(color: ink, fontSize: 15);
    return Container(
      margin: const EdgeInsets.only(bottom: 3),
      constraints: BoxConstraints(
        minHeight: (duration.inSeconds / 60 * 1.2).clamp(36.0, 108.0),
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: Space.s4,
        vertical: Space.s2,
      ),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(Radii.sm),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: style,
            ),
          ),
          const SizedBox(width: Space.s3),
          Text(formatDuration(duration), style: style),
        ],
      ),
    );
  }
}

/// Not every font size and weight has even digits. Measure advances once, not
/// every tick, and space each glyph to the widest digit without splitting the time into
/// separate labels. Keep separators narrow and scale the whole clock only
/// when an unusually long session or large text would exceed the viewport.
class _ElapsedClock extends StatefulWidget {
  const _ElapsedClock(this.digits, {required this.color});
  final String digits;
  final Color color;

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
      fontSize: 80,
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
    alignment: AlignmentDirectional.centerStart,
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
      style: _style.copyWith(color: widget.color),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    ),
  );
}
