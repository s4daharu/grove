import 'package:flutter/material.dart';

import '../models/work_entry.dart';
import '../theme/app_theme.dart';

Color categoryColor(String category) {
  switch (category) {
    case 'Build':
      return AppColors.coral;
    case 'Meetings':
      return AppColors.blue;
    case 'Planning':
      return AppColors.yellow;
    case 'Learning':
      return AppColors.lavender;
    default:
      return AppColors.forestLight;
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

String formatEntryDate(DateTime date) {
  final now = DateTime.now();
  final today = calendarDate(now);
  final entryDay = calendarDate(date);
  final difference = today.difference(entryDay).inDays;

  if (difference == 0) return 'Today';
  if (difference == 1) return 'Yesterday';

  const months = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${months[date.month - 1]} ${date.day}';
}

class WorkEntryTile extends StatelessWidget {
  const WorkEntryTile({
    required this.entry,
    this.showDate = true,
    this.onEdit,
    this.onDelete,
    super.key,
  });

  final WorkEntry entry;
  final bool showDate;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final color = categoryColor(entry.category);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.line),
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
            child: Icon(categoryIcon(entry.category), color: AppColors.ink),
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
              if (onEdit != null || onDelete != null)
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
    );
  }
}
