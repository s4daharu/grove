import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/work_entry.dart';
import '../theme/app_theme.dart';
import 'ui/category_pill.dart';

Color categoryColor(String category, {bool dark = false}) {
  return (dark ? GroveTokens.night : GroveTokens.light)
      .category(category)
      .solid;
}

IconData categoryIcon(String category) {
  return groveCategoryIcon(category);
}

String formatDuration(Duration duration) {
  final hours = duration.inHours;
  final minutes = duration.inMinutes.remainder(60);
  if (hours == 0) return '${minutes}m';
  if (minutes == 0) return '${hours}h';
  return '${hours}h ${minutes}m';
}

/// Stored entries may include seconds even though new logs default to minutes.
String formatEntryDuration(Duration duration) {
  final seconds = duration.inSeconds.remainder(60);
  if (seconds == 0) return formatDuration(duration);
  if (duration.inMinutes == 0) return '${seconds}s';
  return '${formatDuration(duration)} ${seconds}s';
}

String formatEntryDate(DateTime date) => shortDayLabel(date);

class WorkEntryTile extends StatefulWidget {
  const WorkEntryTile({
    required this.entry,
    this.showDate = true,
    this.showTimelineNode = false,
    this.showBlock = false,
    this.isFirstInGroup = false,
    this.isLastInGroup = false,
    this.onTap,
    this.onEdit,
    this.onDelete,
    this.onDuplicate,
    super.key,
  });

  final WorkEntry entry;
  final bool showDate;
  final bool showTimelineNode;

  /// Marks the entry with a block sized by its time, as in [WeekBlocks]. The
  /// actions then live in the detail sheet and swipes, not an inline menu.
  final bool showBlock;
  final bool isFirstInGroup;
  final bool isLastInGroup;
  final VoidCallback? onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onDuplicate;

  @override
  State<WorkEntryTile> createState() => _WorkEntryTileState();
}

class _WorkEntryTileState extends State<WorkEntryTile> {
  final menuKey = GlobalKey<PopupMenuButtonState<String>>();
  WorkEntry get entry => widget.entry;
  bool get showDate => widget.showDate;
  bool get showTimelineNode => widget.showTimelineNode;
  bool get showBlock => widget.showBlock;
  bool get isFirstInGroup => widget.isFirstInGroup;
  bool get isLastInGroup => widget.isLastInGroup;
  VoidCallback? get onTap => widget.onTap;
  VoidCallback? get onEdit => widget.onEdit;
  VoidCallback? get onDelete => widget.onDelete;
  VoidCallback? get onDuplicate => widget.onDuplicate;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) =>
        _buildTile(context, constraints.maxWidth),
  );

  Widget _buildTile(BuildContext context, double maxWidth) {
    final theme = Theme.of(context);
    final g = theme.grove;
    final hasMenu =
        !showBlock &&
        (onEdit != null || onDelete != null || onDuplicate != null);
    final menuWidth = hasMenu ? 48.0 : 0.0;
    final durationText = formatEntryDuration(entry.duration);
    final durationStyle = theme.textTheme.titleMedium?.copyWith(
      fontFeatures: AppText.numeralM.fontFeatures,
      fontWeight: FontWeight.w500,
    );
    final scaler = MediaQuery.textScalerOf(context);
    final durationMeasurement = TextPainter(
      text: TextSpan(text: durationText, style: durationStyle),
      textDirection: Directionality.of(context),
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    final trailingWidth = durationMeasurement.width;
    durationMeasurement.dispose();
    // A normal tile scans in two rows. Give the title the full text column
    // before the duration when a large text scale or duration crowds it.
    final leadingWidth = showBlock ? 24.0 : 40.0;
    final availableTitleWidth =
        maxWidth - leadingWidth - Space.s2 - menuWidth - trailingWidth;
    final stackDuration = availableTitleWidth < scaler.scale(98);

    final title = Text(
      entry.title,
      maxLines: stackDuration ? 3 : 2,
      overflow: TextOverflow.ellipsis,
      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
    );
    final duration = Text(
      durationText,
      textAlign: TextAlign.end,
      style: durationStyle,
    );
    final metadata = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          showDate
              ? '${entry.project} · ${entry.category} · ${formatEntryDate(entry.date)}'
              : '${entry.project} · ${entry.category}',
          maxLines: stackDuration ? 2 : 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodyMedium,
        ),
        if (entry.note.trim().isNotEmpty) ...[
          const SizedBox(height: 3),
          Text(
            entry.note.trim(),
            maxLines: stackDuration ? 2 : 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium?.copyWith(color: g.inkSubtle),
          ),
        ],
      ],
    );
    // Paint the connecting rule around the category icon instead of
    // asking every lazy row (and its popup) for a second intrinsic layout.
    final tileContent = Material(
      color: g.canvas,
      child: InkWell(
        onTap: onTap,
        onLongPress: hasMenu
            ? () => menuKey.currentState?.showButtonMenu()
            : null,
        child: Stack(
          children: [
            if (showTimelineNode && !isFirstInGroup)
              PositionedDirectional(
                start: 13.5,
                top: 0,
                height: 10,
                width: 1,
                child: ColoredBox(color: g.hairline),
              ),
            if (showTimelineNode && !isLastInGroup) ...[
              PositionedDirectional(
                start: 13.5,
                top: 36,
                bottom: 0,
                width: 1,
                child: ColoredBox(color: g.hairline),
              ),
              PositionedDirectional(
                start: leadingWidth,
                end: 0,
                bottom: 0,
                height: 1,
                child: ColoredBox(color: g.hairline),
              ),
            ],
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                crossAxisAlignment: showBlock
                    ? CrossAxisAlignment.center
                    : CrossAxisAlignment.start,
                children: [
                  if (showBlock) ...[
                    Container(
                      width: 10,
                      height: (entry.minutes * .4).clamp(12.0, 44.0),
                      decoration: BoxDecoration(
                        color: g.category(entry.category).solid,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(width: 14),
                  ] else ...[
                    SizedBox(
                      width: 28,
                      height: 26,
                      child: Icon(
                        categoryIcon(entry.category),
                        color: g.category(entry.category).ink,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: Space.s3),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (stackDuration)
                          title
                        else
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: title),
                              const SizedBox(width: Space.s2),
                              duration,
                            ],
                          ),
                        const SizedBox(height: Space.s1),
                        metadata,
                        if (stackDuration)
                          Row(
                            children: [
                              Expanded(
                                child: Align(
                                  alignment: hasMenu
                                      ? AlignmentDirectional.centerStart
                                      : AlignmentDirectional.centerEnd,
                                  child: duration,
                                ),
                              ),
                              if (hasMenu) _entryMenu(),
                            ],
                          ),
                      ],
                    ),
                  ),
                  if (!stackDuration && hasMenu) _entryMenu(),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    final dismissibleTile = Dismissible(
      key: ValueKey('swipe-entry-${entry.id}'),
      onUpdate: (details) {
        if (details.reached && !details.previousReached) {
          HapticFeedback.selectionClick();
        }
      },
      background: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        alignment: Alignment.centerLeft,
        decoration: BoxDecoration(
          color: Theme.of(context).appForestLight,
          borderRadius: BorderRadius.circular(Radii.md),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.edit_outlined, color: Theme.of(context).appForest),
            const SizedBox(width: 8),
            const Text('Edit'),
          ],
        ),
      ),
      secondaryBackground: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        alignment: Alignment.centerRight,
        decoration: BoxDecoration(
          color: Theme.of(context).grove.dangerSoft,
          borderRadius: BorderRadius.circular(Radii.md),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Delete',
              style: TextStyle(color: Theme.of(context).grove.danger),
            ),
            const SizedBox(width: 8),
            Icon(
              Icons.delete_outline_rounded,
              color: Theme.of(context).grove.danger,
            ),
          ],
        ),
      ),
      confirmDismiss: (direction) async {
        if (direction == DismissDirection.startToEnd) {
          onEdit?.call();
          return false;
        } else {
          onDelete?.call();
          return false;
        }
      },
      child: tileContent,
    );

    return onEdit == null && onDelete == null ? tileContent : dismissibleTile;
  }

  Widget _entryMenu() => PopupMenuButton<String>(
    key: menuKey,
    padding: EdgeInsets.zero,
    style: IconButton.styleFrom(
      minimumSize: const Size(48, 48),
      padding: EdgeInsets.zero,
    ),
    icon: const Icon(Icons.more_horiz_rounded, size: 19),
    tooltip: 'Entry actions',
    onSelected: (value) {
      if (value == 'edit') onEdit?.call();
      if (value == 'duplicate') onDuplicate?.call();
      if (value == 'delete') onDelete?.call();
    },
    itemBuilder: (context) => [
      if (onEdit != null)
        const PopupMenuItem(
          value: 'edit',
          child: _EntryActionLabel(Icons.edit_outlined, 'Edit entry'),
        ),
      if (onDuplicate != null)
        const PopupMenuItem(
          value: 'duplicate',
          child: _EntryActionLabel(Icons.copy_rounded, 'Log again today'),
        ),
      if (onDelete != null)
        const PopupMenuItem(
          value: 'delete',
          child: _EntryActionLabel(
            Icons.delete_outline_rounded,
            'Delete entry',
          ),
        ),
    ],
  );
}

class _EntryActionLabel extends StatelessWidget {
  const _EntryActionLabel(this.icon, this.label);

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon),
      const SizedBox(width: Space.s3),
      Flexible(child: Text(label)),
    ],
  );
}

Future<void> showEntryDetailSheet(
  BuildContext context, {
  required WorkEntry entry,
  DateTime? dayLabelNow,
  VoidCallback? onEdit,
  VoidCallback? onDuplicate,
  VoidCallback? onDelete,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    useSafeArea: true,
    isScrollControlled: true,
    constraints: BoxConstraints(
      maxHeight: MediaQuery.sizeOf(context).height * .85,
    ),
    builder: (context) {
      final theme = Theme.of(context);
      final g = theme.grove;
      final day = calendarDate(entry.date);
      final relative = shortDayLabel(day, now: dayLabelNow);
      final date = '${shortMonth(day.month)} ${day.day}, ${day.year}';
      final dateLabel = relative == 'Today' || relative == 'Yesterday'
          ? '$relative · $date'
          : '${shortWeekday(day.weekday)}, $date';
      return SingleChildScrollView(
        child: SafeArea(
          top: false,
          minimum: const EdgeInsets.fromLTRB(22, 4, 22, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text(entry.title, style: theme.textTheme.headlineSmall),
              ),
              const SizedBox(height: Space.s1),
              Text(dateLabel, style: theme.textTheme.bodyMedium),
              const SizedBox(height: Space.s4),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: Space.s2,
                children: [
                  Text(
                    formatEntryDuration(entry.duration),
                    style: AppText.numeralL.copyWith(color: g.ink),
                  ),
                  CategoryPill(category: entry.category),
                ],
              ),
              const SizedBox(height: Space.s2),
              Row(
                children: [
                  Icon(Icons.folder_outlined, size: 18, color: g.inkMuted),
                  const SizedBox(width: Space.s2),
                  Expanded(
                    child: Text(
                      entry.project,
                      style: theme.textTheme.bodyLarge,
                    ),
                  ),
                ],
              ),
              if (entry.note.trim().isNotEmpty) ...[
                const Divider(height: Space.s6),
                Text('Note', style: theme.textTheme.labelLarge),
                const SizedBox(height: Space.s1),
                Text(entry.note.trim(), style: theme.textTheme.bodyLarge),
              ],
              const SizedBox(height: Space.s5),
              OverflowBar(
                spacing: Space.s2,
                overflowSpacing: Space.s2,
                alignment: MainAxisAlignment.center,
                overflowAlignment: OverflowBarAlignment.center,
                children: [
                  if (onEdit != null)
                    FilledButton(
                      onPressed: () {
                        Navigator.pop(context);
                        onEdit();
                      },
                      child: const Text('Edit'),
                    ),
                  if (onDuplicate != null)
                    OutlinedButton(
                      onPressed: () {
                        Navigator.pop(context);
                        onDuplicate();
                      },
                      child: const Text('Log again'),
                    ),
                ],
              ),
              if (onDelete != null)
                Center(
                  child: TextButton(
                    style: TextButton.styleFrom(foregroundColor: g.danger),
                    onPressed: () {
                      Navigator.pop(context);
                      onDelete();
                    },
                    child: const Text('Delete entry'),
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );
}
