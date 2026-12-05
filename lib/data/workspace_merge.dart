import '../models/work_entry.dart';
import 'grove_repository.dart';

class WorkspaceMergeResult {
  const WorkspaceMergeResult({
    required this.snapshot,
    required this.addedEntries,
    required this.addedProjects,
  });

  final WorkspaceSnapshot snapshot;
  final int addedEntries;
  final int addedProjects;
  bool get hasChanges => addedEntries != 0 || addedProjects != 0;
}

typedef _EntryContents = (String, String, Duration, DateTime, String, String);

_EntryContents _contents(WorkEntry entry) => (
  entry.title,
  entry.project.trim().toLowerCase(),
  entry.duration,
  calendarDate(entry.date),
  entry.category,
  entry.note,
);

// Recognize the copy IDs written by previous versions of Grove. Do not
// compare unrelated IDs merely because their contents happen to match.
final _importedId = RegExp(r'^(.+)-imported(?:-([1-9][0-9]*))?$');

/// Merges validated snapshots without changing any current preferences.
WorkspaceMergeResult mergeWorkspaceBackups(
  WorkspaceSnapshot current,
  WorkspaceSnapshot incoming,
) {
  final originals = {
    for (final entry in current.entries ?? const <WorkEntry>[]) entry.id: entry,
  };
  final entries = Map<String, WorkEntry>.of(originals);
  final imported = incoming.entries ?? const <WorkEntry>[];
  final incomingIds = imported.map((entry) => entry.id).toSet();
  // A new conflict copy must not take another incoming entry's original ID.
  final occupied = {...originals.keys, ...incomingIds};
  final previousCopies = <String, Set<_EntryContents>>{};
  for (final entry in originals.values) {
    if (incomingIds.contains(entry.id)) continue;
    final match = _importedId.firstMatch(entry.id);
    if (match == null || match.group(2) == '1') continue;
    previousCopies.putIfAbsent(match.group(1)!, () => {}).add(_contents(entry));
  }

  for (final entry in imported) {
    final original = originals[entry.id];
    if (original == null) {
      entries[entry.id] = entry;
      continue;
    }
    final content = _contents(entry);
    if (_contents(original) == content ||
        previousCopies[entry.id]?.contains(content) == true) {
      continue;
    }

    var id = '${entry.id}-imported';
    for (var suffix = 2; !occupied.add(id); suffix++) {
      id = '${entry.id}-imported-$suffix';
    }
    entries[id] = entry.copyWith(id: id);
  }

  final projects = <String, String>{};
  void addProject(String name) {
    final trimmed = name.trim();
    if (trimmed.isNotEmpty) {
      projects.putIfAbsent(trimmed.toLowerCase(), () => trimmed);
    }
  }

  for (final project in current.projects ?? const <String>[]) {
    addProject(project);
  }
  for (final entry in originals.values) {
    addProject(entry.project);
  }
  final previousProjectCount = projects.length;
  for (final project in incoming.projects ?? const <String>[]) {
    addProject(project);
  }
  for (final entry in entries.values) {
    addProject(entry.project);
  }

  final normalized = entries.values
      .map((entry) {
        final canonical = projects[entry.project.trim().toLowerCase()]!;
        return entry.project == canonical
            ? entry
            : entry.copyWith(project: canonical);
      })
      .toList(growable: false);
  return WorkspaceMergeResult(
    snapshot: current.copyWith(
      entries: normalized,
      projects: projects.values.toList(growable: false),
      isInitialized: true,
    ),
    addedEntries: entries.length - originals.length,
    addedProjects: projects.length - previousProjectCount,
  );
}
