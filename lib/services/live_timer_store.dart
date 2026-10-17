import 'package:shared_preferences/shared_preferences.dart';

/// Snapshot of the live focus timer.
///
/// Elapsed time is anchored to wall-clock timestamps instead of a `Stopwatch`
/// so a session survives the app process being killed: the running segment is
/// recomputed from [startedAt] whenever the state is read back.
class LiveTimerState {
  const LiveTimerState({
    this.accumulated = Duration.zero,
    this.startedAt,
    this.title = '',
    this.project = '',
    this.category = '',
  });

  /// Time banked by completed segments of the session.
  final Duration accumulated;

  /// When the current running segment started, or null while paused.
  final DateTime? startedAt;

  final String title;
  final String project;
  final String category;

  bool get isRunning => startedAt != null;

  Duration get elapsed {
    final startedAt = this.startedAt;
    if (startedAt == null) return accumulated;
    return accumulated + DateTime.now().difference(startedAt);
  }

  LiveTimerState paused() => LiveTimerState(
    accumulated: Duration(milliseconds: elapsed.inMilliseconds),
    title: title,
    project: project,
    category: category,
  );

  LiveTimerState resumed(DateTime moment) => LiveTimerState(
    accumulated: accumulated,
    startedAt: moment,
    title: title,
    project: project,
    category: category,
  );

  LiveTimerState withDetails({
    String? title,
    String? project,
    String? category,
  }) {
    return LiveTimerState(
      accumulated: accumulated,
      startedAt: startedAt,
      title: title ?? this.title,
      project: project ?? this.project,
      category: category ?? this.category,
    );
  }
}

/// Persists the live focus timer across app restarts.
///
/// This deliberately lives outside the workspace snapshot: a running timer is
/// device state, not something an exported backup should carry.
class LiveTimerStore {
  LiveTimerStore._();

  static const startedAtKey = 'liveTimer.startedAtMillis';
  static const accumulatedKey = 'liveTimer.accumulatedMillis';
  static const titleKey = 'liveTimer.title';
  static const projectKey = 'liveTimer.project';
  static const categoryKey = 'liveTimer.category';

  /// Reads the stored session; returns null when no session exists.
  static Future<LiveTimerState?> read() async {
    final preferences = SharedPreferencesAsync();
    final accumulatedMillis = await preferences.getInt(accumulatedKey) ?? 0;
    final startedAtMillis = await preferences.getInt(startedAtKey);
    if (startedAtMillis == null && accumulatedMillis <= 0) return null;
    return LiveTimerState(
      accumulated: Duration(milliseconds: accumulatedMillis),
      startedAt: startedAtMillis == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(startedAtMillis),
      title: await preferences.getString(titleKey) ?? '',
      project: await preferences.getString(projectKey) ?? '',
      category: await preferences.getString(categoryKey) ?? '',
    );
  }

  static Future<void> write(LiveTimerState state) async {
    final preferences = SharedPreferencesAsync();
    await preferences.setInt(accumulatedKey, state.accumulated.inMilliseconds);
    final startedAt = state.startedAt;
    if (startedAt == null) {
      await preferences.remove(startedAtKey);
    } else {
      await preferences.setInt(startedAtKey, startedAt.millisecondsSinceEpoch);
    }
    await preferences.setString(titleKey, state.title);
    await preferences.setString(projectKey, state.project);
    await preferences.setString(categoryKey, state.category);
  }

  /// Flips the stored session between running and paused and returns the
  /// updated state. Used by the notification action handler, which runs in a
  /// background isolate without access to the controller.
  static Future<LiveTimerState?> togglePause() async {
    final state = await read();
    if (state == null) return null;
    final next = state.isRunning
        ? state.paused()
        : state.resumed(DateTime.now());
    await write(next);
    return next;
  }
}
