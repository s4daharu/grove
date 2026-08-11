const workCategories = <String>[
  'Build',
  'Meetings',
  'Planning',
  'Learning',
  'Other',
];

DateTime calendarDate(DateTime value) {
  final local = value.toLocal();
  return DateTime(local.year, local.month, local.day);
}

class WorkEntry {
  const WorkEntry({
    required this.id,
    required this.title,
    required this.project,
    required this.duration,
    required this.date,
    required this.category,
    this.note = '',
  });

  final String id;
  final String title;
  final String project;
  final Duration duration;
  final DateTime date;
  final String category;
  final String note;

  int get minutes => duration.inMinutes;

  WorkEntry copyWith({
    String? id,
    String? title,
    String? project,
    Duration? duration,
    DateTime? date,
    String? category,
    String? note,
  }) {
    return WorkEntry(
      id: id ?? this.id,
      title: title ?? this.title,
      project: project ?? this.project,
      duration: duration ?? this.duration,
      date: date ?? this.date,
      category: category ?? this.category,
      note: note ?? this.note,
    );
  }

  factory WorkEntry.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final title = json['title'];
    final project = json['project'];
    final durationSeconds = json['durationSeconds'];
    final durationMinutes = json['durationMinutes'];
    final dateValue = json['date'];
    final category = json['category'];
    final date = dateValue is String ? DateTime.tryParse(dateValue) : null;

    if (id is! String ||
        id.trim().isEmpty ||
        title is! String ||
        title.trim().isEmpty ||
        project is! String ||
        project.trim().isEmpty ||
        durationSeconds == null && durationMinutes == null ||
        date == null ||
        category is! String ||
        category.trim().isEmpty) {
      throw const FormatException('Invalid work entry data');
    }

    final seconds = durationSeconds ?? (durationMinutes as num) * 60;
    if (seconds is! num || seconds <= 0 || seconds != seconds.toInt()) {
      throw const FormatException('Invalid work entry duration');
    }

    return WorkEntry(
      id: id.trim(),
      title: title.trim(),
      project: project.trim(),
      duration: Duration(seconds: seconds.toInt()),
      date: calendarDate(date),
      category: workCategories.contains(category) ? category : 'Other',
      note: json['note'] is String ? json['note'] as String : '',
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'project': project,
    'durationSeconds': duration.inSeconds,
    'durationMinutes': minutes,
    'date': date.toIso8601String(),
    'category': category,
    'note': note,
  };
}
