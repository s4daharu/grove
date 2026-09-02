import 'package:flutter/material.dart';

import '../models/work_entry.dart';
import '../theme/app_theme.dart';

Color categoryColor(String category, {bool dark = false}) {
  switch (category) {
    case 'Build':
      return dark ? AppColors.darkCoral : AppColors.coral;
    case 'Meetings':
      return AppColors.blue;
    case 'Planning':
      return AppColors.yellow;
    case 'Learning':
      return AppColors.lavender;
    default:
      return dark ? AppColors.darkForestLight : AppColors.forestLight;
  }
}

IconData categoryIcon(String category) {
  switch (category) {
    case 'Build':
      return Icons.code_rounded;
    case 'Meetings':
      return Icons.forum_outlined;
    case 'Planning':
      return Icons.route_rounded;
    case 'Learning':
      return Icons.auto_stories_outlined;
    default:
      return Icons.work_outline_rounded;
  }
}

String formatDuration(Duration duration) {
  final hours = duration.inHours;
  final minutes = duration.inMinutes.remainder(60);
  if (hours == 0) return '${minutes}m';
  if (minutes == 0) return '${hours}h';
  return '${hours}h ${minutes}m';
}

String formatEntryDate(DateTime date) => shortDayLabel(date);

class WorkEntryTile extends StatelessWidget {
  const WorkEntryTile({
    required this.entry,
    this.showDate = true,
    this.showTimelineNode = false,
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
  final bool isFirstInGroup;
  final bool isLastInGroup;
  final VoidCallback? onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onDuplicate;

  @override
  Widget build(BuildContext context) {
    final color = categoryColor(
      entry.category,
      dark: Theme.of(context).brightness == Brightness.dark,
    );
    final surface = Theme.of(context).colorScheme.surface;
    final borderColor = Theme.of(context).colorScheme.outline;

    final tileContent = Material(
      color: surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  categoryIcon(entry.category),
                  color: Theme.of(context).appInk,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      showDate
                          ? '${entry.project}  ·  ${formatEntryDate(entry.date)}'
                          : entry.project,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    if (entry.note.trim().isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        entry.note.trim(),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatDuration(entry.duration),
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  if (onEdit != null || onDelete != null || onDuplicate != null)
                    PopupMenuButton<String>(
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 44,
                        minHeight: 36,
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
                            child: Row(
                              children: [
                                Icon(Icons.edit_outlined),
                                SizedBox(width: 12),
                                Text('Edit entry'),
                              ],
                            ),
                          ),
                        if (onDuplicate != null)
                          const PopupMenuItem(
                            value: 'duplicate',
                            child: Row(
                              children: [
                                Icon(Icons.copy_rounded),
                                SizedBox(width: 12),
                                Text('Log again today'),
                              ],
                            ),
                          ),
                        if (onDelete != null)
                          const PopupMenuItem(
                            value: 'delete',
                            child: Row(
                              children: [
                                Icon(Icons.delete_outline_rounded),
                                SizedBox(width: 12),
                                Text('Delete entry'),
                              ],
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    final dismissibleTile = Dismissible(
      key: ValueKey('swipe-entry-${entry.id}'),
      background: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        alignment: Alignment.centerLeft,
        decoration: BoxDecoration(
          color: Theme.of(context).appForestLight,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Icon(
          Icons.edit_outlined,
          color: Theme.of(context).appForest,
        ),
      ),
      secondaryBackground: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        alignment: Alignment.centerRight,
        decoration: BoxDecoration(
          color: AppColors.danger.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(18),
        ),
        child: const Icon(
          Icons.delete_outline_rounded,
          color: AppColors.danger,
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

    final finalTile = onEdit == null && onDelete == null ? tileContent : dismissibleTile;

    if (!showTimelineNode) {
      return finalTile;
    }

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 24,
            child: Column(
              children: [
                Expanded(
                  flex: 1,
                  child: Container(
                    width: 2,
                    color: isFirstInGroup
                        ? Colors.transparent
                        : Theme.of(context).appLine,
                  ),
                ),
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Theme.of(context).appSurface,
                      width: 2,
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Container(
                    width: 2,
                    color: isLastInGroup
                        ? Colors.transparent
                        : Theme.of(context).appLine,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Expanded(child: finalTile),
        ],
      ),
    );
  }
}

Future<void> showEntryDetailSheet(
  BuildContext context, {
  required WorkEntry entry,
  VoidCallback? onEdit,
  VoidCallback? onDuplicate,
  VoidCallback? onDelete,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    useSafeArea: true,
    builder: (context) {
      final color = categoryColor(
        entry.category,
        dark: Theme.of(context).brightness == Brightness.dark,
      );
      return Padding(
        padding: const EdgeInsets.fromLTRB(22, 4, 22, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    categoryIcon(entry.category),
                    color: Theme.of(context).appInk,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.title,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${entry.project}  ·  ${formatEntryDate(entry.date)}',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                _DetailChip(
                  icon: Icons.schedule_rounded,
                  label: formatDuration(entry.duration),
                ),
                const SizedBox(width: 8),
                _DetailChip(icon: Icons.label_outline_rounded, label: entry.category),
              ],
            ),
            if (entry.note.trim().isNotEmpty) ...[
              const SizedBox(height: 16),
              Text('Note', style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: 5),
              Text(entry.note.trim(), style: Theme.of(context).textTheme.bodyLarge),
            ],
            const SizedBox(height: 20),
            Row(
              children: [
                if (onDuplicate != null) ...[
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        onDuplicate();
                      },
                      icon: const Icon(Icons.copy_rounded),
                      label: const Text('Log again'),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                if (onEdit != null)
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        onEdit();
                      },
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Edit'),
                    ),
                  ),
                if (onEdit != null && onDelete != null) const SizedBox(width: 8),
                if (onDelete != null)
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        onDelete();
                      },
                      icon: const Icon(Icons.delete_outline_rounded),
                      label: const Text('Delete'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.danger,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      );
    },
  );
}

class _DetailChip extends StatelessWidget {
  const _DetailChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 6),
          Text(label, style: Theme.of(context).textTheme.labelLarge),
        ],
      ),
    );
  }
}
