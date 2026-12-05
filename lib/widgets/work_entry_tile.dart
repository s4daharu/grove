import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/work_entry.dart';
import '../theme/app_theme.dart';
import 'ui/grove_card.dart';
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

String formatEntryDate(DateTime date) => shortDayLabel(date);

class WorkEntryTile extends StatefulWidget {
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
  State<WorkEntryTile> createState() => _WorkEntryTileState();
}

class _WorkEntryTileState extends State<WorkEntryTile> {
  final menuKey = GlobalKey<PopupMenuButtonState<String>>();
  WorkEntry get entry => widget.entry;
  bool get showDate => widget.showDate;
  bool get showTimelineNode => widget.showTimelineNode;
  bool get isFirstInGroup => widget.isFirstInGroup;
  bool get isLastInGroup => widget.isLastInGroup;
  VoidCallback? get onTap => widget.onTap;
  VoidCallback? get onEdit => widget.onEdit;
  VoidCallback? get onDelete => widget.onDelete;
  VoidCallback? get onDuplicate => widget.onDuplicate;

  @override
  Widget build(BuildContext context) {
    final color = categoryColor(
      entry.category,
      dark: Theme.of(context).brightness == Brightness.dark,
    );

    final tileContent = GroveCard(
      onTap: onTap,
      onLongPress: () => menuKey.currentState?.showButtonMenu(),
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Theme.of(context).grove.category(entry.category).tint,
              borderRadius: BorderRadius.circular(Radii.sm),
            ),
            child: Icon(
              categoryIcon(entry.category),
              color: Theme.of(context).grove.category(entry.category).ink,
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
                      ? '${entry.project} · ${entry.category} · ${formatEntryDate(entry.date)}'
                      : '${entry.project} · ${entry.category}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                if (entry.note.trim().isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    entry.note.trim(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).grove.inkSubtle,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 120),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  formatDuration(entry.duration),
                  style: AppText.numeralM.copyWith(
                    color: Theme.of(context).grove.ink,
                  ),
                ),
                if (onEdit != null || onDelete != null || onDuplicate != null)
                  PopupMenuButton<String>(
                    key: menuKey,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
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
          ),
        ],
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

    final finalTile = onEdit == null && onDelete == null
        ? tileContent
        : dismissibleTile;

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
      final style = Theme.of(context).grove.category(entry.category);
      final dateLabel = shortDayLabel(entry.date, now: dayLabelNow);
      return SingleChildScrollView(
        child: Padding(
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
                      color: style.tint,
                      borderRadius: BorderRadius.circular(Radii.sm),
                    ),
                    child: Icon(categoryIcon(entry.category), color: style.ink),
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
                          '${entry.project}  ·  $dateLabel',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                formatDuration(entry.duration),
                style: AppText.numeralL.copyWith(
                  color: Theme.of(context).grove.ink,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  CategoryPill(category: entry.category),
                  _DetailChip(
                    icon: Icons.folder_outlined,
                    label: entry.project,
                  ),
                  _DetailChip(
                    icon: Icons.calendar_today_outlined,
                    label: dateLabel,
                  ),
                ],
              ),
              if (entry.note.trim().isNotEmpty) ...[
                const SizedBox(height: 16),
                Text('Note', style: Theme.of(context).textTheme.labelLarge),
                const SizedBox(height: 5),
                Text(
                  entry.note.trim(),
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              ],
              const SizedBox(height: 20),
              Row(
                children: [
                  if (onEdit != null) ...[
                    Expanded(
                      child: FilledButton.tonal(
                        style: FilledButton.styleFrom(
                          backgroundColor: Theme.of(context).grove.brandSoft,
                          foregroundColor: Theme.of(context).grove.brand,
                        ),
                        onPressed: () {
                          Navigator.pop(context);
                          onEdit();
                        },
                        child: const Text('Edit'),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  if (onDuplicate != null)
                    Expanded(
                      child: FilledButton.tonal(
                        style: FilledButton.styleFrom(
                          backgroundColor: Theme.of(context).grove.brandSoft,
                          foregroundColor: Theme.of(context).grove.brand,
                        ),
                        onPressed: () {
                          Navigator.pop(context);
                          onDuplicate();
                        },
                        child: const Text('Log again'),
                      ),
                    ),
                ],
              ),
              if (onDelete != null)
                Center(
                  child: TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: Theme.of(context).grove.danger,
                    ),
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
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ),
        ],
      ),
    );
  }
}
