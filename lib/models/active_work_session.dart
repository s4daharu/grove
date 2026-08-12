import 'work_entry.dart';

class TimerStartRequest {
  const TimerStartRequest({
    required this.title,
    required this.project,
    required this.category,
  });

  final String title;
  final String project;
  final String category;
}

class ActiveWorkSession {
  const ActiveWorkSession({
    required this.id,
    required this.title,
    required this.project,
    required this.category,
    required this.startedAt,
    required this.elapsed,
    this.resumedAt,
  });

  final String id;
  final String title;
  final String project;
  final String category;
  final DateTime startedAt;
  final Duration elapsed;
  final DateTime? resumedAt;

  bool get isRunning => resumedAt != null;

  Duration elapsedAt(DateTime now) {
    if (!isRunning) return elapsed;
    final segment = now.difference(resumedAt!);
    if (segment.isNegative) return elapsed;
    return elapsed + segment;
  }

  ActiveWorkSession pause(DateTime now) {
    return copyWith(elapsed: elapsedAt(now), clearResumedAt: true);
  }

  ActiveWorkSession resume(DateTime now) {
    return copyWith(resumedAt: now);
  }

  ActiveWorkSession adjustElapsed(Duration duration, DateTime now) {
    if (duration.isNegative) {
      throw ArgumentError.value(duration, 'duration', 'Cannot be negative');
    }
    return copyWith(
      elapsed: duration,
      resumedAt: isRunning ? now : null,
      clearResumedAt: !isRunning,
    );
  }

  ActiveWorkSession copyWith({
    String? id,
    String? title,
    String? project,
    String? category,
    DateTime? startedAt,
    Duration? elapsed,
    DateTime? resumedAt,
    bool clearResumedAt = false,
  }) {
    return ActiveWorkSession(
      id: id ?? this.id,
      title: title ?? this.title,
      project: project ?? this.project,
      category: category ?? this.category,
      startedAt: startedAt ?? this.startedAt,
      elapsed: elapsed ?? this.elapsed,
      resumedAt: clearResumedAt ? null : resumedAt ?? this.resumedAt,
    );
  }

  ActiveWorkSession withElapsedAt(DateTime now) {
    return isRunning ? copyWith(elapsed: elapsedAt(now)) : this;
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'project': project,
    'category': category,
    'startedAt': startedAt.toUtc().toIso8601String(),
    'elapsedSeconds': elapsed.inSeconds,
    'resumedAt': resumedAt?.toUtc().toIso8601String(),
  };

  factory ActiveWorkSession.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final title = json['title'];
    final project = json['project'];
    final category = json['category'];
    final startedAtValue = json['startedAt'];
    final elapsedSeconds = json['elapsedSeconds'];
    final resumedAtValue = json['resumedAt'];
    final startedAt = startedAtValue is String
        ? DateTime.tryParse(startedAtValue)
        : null;
    final resumedAt = resumedAtValue == null
        ? null
        : resumedAtValue is String
        ? DateTime.tryParse(resumedAtValue)
        : null;

    if (id is! String ||
        id.trim().isEmpty ||
        title is! String ||
        title.trim().isEmpty ||
        project is! String ||
        project.trim().isEmpty ||
        category is! String ||
        category.trim().isEmpty ||
        startedAt == null ||
        elapsedSeconds is! num ||
        elapsedSeconds < 0 ||
        elapsedSeconds != elapsedSeconds.toInt() ||
        resumedAtValue != null && resumedAt == null ||
        resumedAt != null && resumedAt.isBefore(startedAt)) {
      throw const FormatException('Invalid active work session');
    }

    return ActiveWorkSession(
      id: id.trim(),
      title: title.trim(),
      project: project.trim(),
      category: workCategories.contains(category) ? category : 'Other',
      startedAt: startedAt,
      elapsed: Duration(seconds: elapsedSeconds.toInt()),
      resumedAt: resumedAt,
    );
  }
}
