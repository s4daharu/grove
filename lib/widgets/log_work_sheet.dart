import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/recent_work.dart';
import '../models/work_entry.dart';
import '../screens/workspace_controller.dart';
import 'work_entry_editor.dart';

/// Opens the sheet for new work on [date], with recent work one tap away.
Future<void> showLogWorkSheet(
  BuildContext context, {
  required WorkspaceController workspace,
  required List<WorkEntry> entries,
  required List<String> projects,
  required DateTime date,
  required ValueChanged<WorkEntry> onAdd,
  DateTime? now,
}) async {
  final today = calendarDate(now ?? DateTime.now());
  final latest = entries.isEmpty
      ? null
      : entries.reduce((a, b) => b.date.isAfter(a.date) ? b : a);
  WorkEntry? repeated;
  final entry = await showWorkEntryEditorSheet(
    context: context,
    builder: (_) => WorkEntryEditor(
      projects: projects,
      initialDate: date,
      suggestedProject: latest?.project,
      suggestedCategory: latest?.category,
      recentWork: recentWork(entries, day: date, today: today),
      onLogAgain: (work) => repeated = work,
      now: now,
    ),
  );
  if (!context.mounted) return;
  if (repeated != null) {
    await _logAgain(context, workspace, repeated!, now: now);
  } else if (entry != null) {
    onAdd(entry);
  }
}

/// Confirms only after the entry is stored, then offers to undo that entry.
Future<void> _logAgain(
  BuildContext context,
  WorkspaceController workspace,
  WorkEntry work, {
  DateTime? now,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final saved = await workspace.addQuickLog(
    work.copyWith(id: 'quick-log:${DateTime.now().microsecondsSinceEpoch}'),
    now: now,
  );
  if (!messenger.mounted) return;
  messenger.hideCurrentSnackBar();
  if (saved == null) {
    messenger.showSnackBar(
      const SnackBar(content: Text('Work could not be logged. Try again.')),
    );
    return;
  }
  HapticFeedback.selectionClick();
  messenger.showSnackBar(
    SnackBar(
      persist: false,
      duration: const Duration(seconds: 6),
      content: Text(
        'Logged "${saved.title}" ${logTargetLabel(saved.date, now: now)}',
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
      ),
      action: SnackBarAction(
        label: 'Undo',
        onPressed: () async {
          final undone = await workspace.undoQuickLog(saved);
          if (!undone && messenger.mounted) {
            messenger.showSnackBar(
              const SnackBar(content: Text('Work could not be undone.')),
            );
          }
        },
      ),
    ),
  );
}
