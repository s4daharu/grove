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

DateTime weekStartFor(DateTime value, {bool monday = true}) {
  final today = calendarDate(value);
  final daysFromStart = monday ? today.weekday - 1 : today.weekday % 7;
  return DateTime(today.year, today.month, today.day - daysFromStart);
}

int activeDaysIn(List<WorkEntry> entries) {
  final days = entries
      .map(
        (entry) => '${entry.date.year}-${entry.date.month}-${entry.date.day}',
      )
      .toSet();
  return days.length;
}

const _monthNames = <String>[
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

String shortMonth(int month) => _monthNames[month - 1];

const _fullMonthNames = <String>[
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

String monthName(int month) => _fullMonthNames[month - 1];

String shortDayLabel(DateTime value, {DateTime? now}) {
  final today = calendarDate(now ?? DateTime.now());
  final day = calendarDate(value);
  final difference = DateTime.utc(
    today.year,
    today.month,
    today.day,
  ).difference(DateTime.utc(day.year, day.month, day.day)).inDays;
  if (difference == 0) return 'Today';
  if (difference == 1) return 'Yesterday';
  return '${shortMonth(day.month)} ${day.day}';
}

const _weekdayNames = <String>['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

const _fullWeekdayNames = <String>[
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

String weekdayName(int weekday) => _fullWeekdayNames[weekday - 1];

String shortWeekday(int weekday) => _weekdayNames[weekday - 1];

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
    final noteValue = json['note'];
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
        category.trim().isEmpty ||
        noteValue != null && noteValue is! String) {
      throw const FormatException('Invalid work entry data');
    }

    final seconds =
        durationSeconds ??
        (durationMinutes is num ? durationMinutes * 60 : null);
    if (seconds is! num || seconds <= 0 || seconds != seconds.toInt()) {
      throw const FormatException('Invalid work entry duration');
    }
    if ((durationSeconds != null && durationSeconds is! num) ||
        (durationMinutes != null && durationMinutes is! num) ||
        (durationMinutes is num &&
            (durationMinutes < 0 ||
                durationMinutes != durationMinutes.toInt())) ||
        (durationSeconds is num &&
            durationMinutes is num &&
            durationMinutes.toInt() != durationSeconds.toInt() ~/ 60)) {
      throw const FormatException('Invalid work entry duration');
    }

    return WorkEntry(
      id: id.trim(),
      title: title.trim(),
      project: project.trim(),
      duration: Duration(seconds: seconds.toInt()),
      date: calendarDate(date),
      category: workCategories.contains(category) ? category : 'Other',
      note: noteValue as String? ?? '',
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
