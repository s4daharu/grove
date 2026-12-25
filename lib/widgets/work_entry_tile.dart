import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/work_entry.dart';
import '../theme/app_theme.dart';
import 'ui/category_icon.dart';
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

/// One row of a day's card. [isFirst] and [isLast] round the card's corners,
/// so a long day can build its rows lazily. Its actions live in the detail
/// sheet and the swipes.
class WorkEntryTile extends StatelessWidget {
  const WorkEntryTile({
    required this.entry,
    this.onTap,
    this.onEdit,
    this.onDelete,
    this.isFirst = true,
    this.isLast = true,
    super.key,
  });

  final WorkEntry entry;
  final bool isFirst, isLast;
  final VoidCallback? onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) =>
        _buildTile(context, constraints.maxWidth),
  );

  Widget _buildTile(BuildContext context, double maxWidth) {
    final theme = Theme.of(context);
    final g = theme.grove;
    final durationText = formatEntryDuration(entry.duration);
    final durationStyle = theme.textTheme.titleMedium?.copyWith(
      fontFeatures: AppText.numeralM.fontFeatures,
      fontWeight: FontWeight.w600,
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
    const iconSize = 40.0;
    const textStart = Space.s4 + iconSize + Space.s3;
    final availableTitleWidth =
        maxWidth - textStart - Space.s2 - trailingWidth - Space.s4;
    final stackDuration = availableTitleWidth < scaler.scale(98);

    final title = Text(
      entry.title,
      maxLines: stackDuration ? 3 : 2,
      overflow: TextOverflow.ellipsis,
      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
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
          '${entry.project} · ${entry.category}',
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
    final tileContent = Material(
      color: g.surfaceRaised,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: Space.s4,
            vertical: Space.s3,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CategoryIcon(entry.category, size: iconSize),
              const SizedBox(width: Space.s3),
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
                    const SizedBox(height: 2),
                    metadata,
                    if (stackDuration)
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: duration,
                      ),
                  ],
                ),
              ),
            ],
          ),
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
        decoration: BoxDecoration(color: Theme.of(context).appForestLight),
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
        decoration: BoxDecoration(color: Theme.of(context).grove.dangerSoft),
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

    final corner = const Radius.circular(Radii.lg);
    return ClipRRect(
      borderRadius: BorderRadius.vertical(
        top: isFirst ? corner : Radius.zero,
        bottom: isLast ? corner : Radius.zero,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (onEdit == null && onDelete == null)
            tileContent
          else
            dismissibleTile,
          if (!isLast)
            ColoredBox(
              color: g.surfaceRaised,
              child: const Divider(height: 1, indent: textStart),
            ),
        ],
      ),
    );
  }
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
