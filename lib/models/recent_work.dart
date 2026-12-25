import 'work_entry.dart';

/// The user's repeated work, most frequent first and then most recent. Each
/// entry is a template: it has no ID or note, and [day] as its date.
List<WorkEntry> recentWork(
  List<WorkEntry> entries, {
  required DateTime day,
  required DateTime today,
  int limit = 4,
}) {
  final counts =
      <
        ({String title, String project, String category, Duration duration}),
        int
      >{};
  final newestFirst = [...entries]..sort((a, b) => b.date.compareTo(a.date));
  for (final entry in newestFirst) {
    if (calendarDate(entry.date).isAfter(calendarDate(today))) continue;
    final work = (
      title: entry.title,
      project: entry.project,
      category: entry.category,
      duration: entry.duration,
    );
    counts[work] = (counts[work] ?? 0) + 1;
  }
  // The index keeps the order of equally frequent work stable.
  final ranked = counts.entries.indexed.toList()
    ..sort((a, b) {
      final byCount = b.$2.value.compareTo(a.$2.value);
      return byCount != 0 ? byCount : a.$1.compareTo(b.$1);
    });
  return [
    for (final (_, MapEntry(key: work)) in ranked.take(limit))
      WorkEntry(
        id: '',
        title: work.title,
        project: work.project,
        duration: work.duration,
        date: day,
        category: work.category,
      ),
  ];
}
