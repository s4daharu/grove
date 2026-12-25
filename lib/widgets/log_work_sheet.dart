import 'package:flutter/material.dart';

import '../models/work_entry.dart';
import 'work_entry_editor.dart';

/// Opens the sheet for new work on [date], starting from the project and
/// category of the latest entry.
Future<void> showLogWorkSheet(
  BuildContext context, {
  required List<WorkEntry> entries,
  required List<String> projects,
  required DateTime date,
  required ValueChanged<WorkEntry> onAdd,
  DateTime? now,
}) async {
  final latest = entries.isEmpty
      ? null
      : entries.reduce((a, b) => b.date.isAfter(a.date) ? b : a);
  final entry = await showWorkEntryEditorSheet(
    context: context,
    builder: (_) => WorkEntryEditor(
      projects: projects,
      initialDate: date,
      suggestedProject: latest?.project,
      suggestedCategory: latest?.category,
      now: now,
    ),
  );
  if (context.mounted && entry != null) onAdd(entry);
}
