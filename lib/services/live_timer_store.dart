import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Snapshot of the live focus timer.
///
/// Elapsed time is anchored to wall-clock timestamps instead of a stopwatch
/// so the running segment can be recomputed if the process is killed.
class LiveTimerState {
  const LiveTimerState({
    this.sessionId,
    this.revision = 0,
    this.accumulated = Duration.zero,
    this.startedAt,
    this.title = '',
    this.project = '',
    this.category = '',
  });

  /// Stable across pause/resume. Legacy timers acquire an ID on restore.
  final String? sessionId;

  /// Advances on timer state transitions, not on a details edit.
  final int revision;

  /// Time banked by completed segments of the session.
  final Duration accumulated;

  /// When the current running segment started, or null while paused.
  final DateTime? startedAt;

  final String title;
  final String project;
  final String category;

  bool get isRunning => startedAt != null;
  bool get isActive =>
      sessionId != null || isRunning || accumulated > Duration.zero;

  Duration get elapsed => elapsedAt(DateTime.now());

  Duration elapsedAt(DateTime moment) {
    final startedAt = this.startedAt;
    if (startedAt == null) return accumulated;
    final segment = moment.difference(startedAt);
    return accumulated + (segment.isNegative ? Duration.zero : segment);
  }

  LiveTimerState paused([DateTime? moment]) => !isRunning
      ? this
      : LiveTimerState(
          sessionId: sessionId,
          revision: revision + 1,
          accumulated: Duration(
            milliseconds: elapsedAt(moment ?? DateTime.now()).inMilliseconds,
          ),
          title: title,
          project: project,
          category: category,
        );

  LiveTimerState resumed(DateTime moment) => isRunning
      ? this
      : LiveTimerState(
          sessionId: sessionId,
          revision: revision + 1,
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
      sessionId: sessionId,
      revision: revision,
      accumulated: accumulated,
      startedAt: startedAt,
      title: title ?? this.title,
      project: project ?? this.project,
      category: category ?? this.category,
    );
  }
}

/// Device-local storage, outside workspace snapshots and backups.
class LiveTimerStore {
  LiveTimerStore._();

  static const startedAtKey = 'liveTimer.startedAtMillis';
  static const accumulatedKey = 'liveTimer.accumulatedMillis';
  static const titleKey = 'liveTimer.title';
  static const projectKey = 'liveTimer.project';
  static const categoryKey = 'liveTimer.category';

  static final _backend = LiveTimerSnapshotStore();

  static Future<LiveTimerState?> read() => _backend.read();

  static Future<bool> write(
    LiveTimerState state, {
    String? expectedSessionId,
  }) => _backend.write(state, expectedSessionId: expectedSessionId);

  static Future<LiveTimerState?> setRunning(
    bool running, {
    required String sessionId,
    required int revision,
    DateTime? at,
  }) => _backend.setRunning(
    running,
    sessionId: sessionId,
    revision: revision,
    at: at,
  );
}

/// One isolate's client of the shared preferences store. Use separate clients
/// against a shared backend to test interleavings across isolates.
final class LiveTimerSnapshotStore {
  static const _snapshotKey = 'liveTimer.state.v2';
  static const _activePointerKey = 'liveTimer.active.v3';
  static const _finished = '';
  static const _unscoped = 'legacy';
  static const _sessionPrefix = 'session:';

  static String _sessionPointer(String id) => '$_sessionPrefix$id';
  static String _snapshotKeyFor(String id) => 'liveTimer.session.v3.$id';

  Future<void>? _queue;

  // Serializes read/modify/write in this isolate. Shared preferences itself
  // does not expose a transaction across the app and notification isolates.
  Future<T> _serialize<T>(Future<T> Function() work) {
    final pending = _queue;
    final result = pending == null
        ? Future<T>.sync(work)
        : pending.then((_) => work());
    late final Future<void> tail;
    void retire() {
      if (identical(_queue, tail)) _queue = null;
    }

    tail = result.then<void>(
      (_) => retire(),
      onError: (Object _, StackTrace _) => retire(),
    );
    _queue = tail;
    return result;
  }

  /// Resolve only the foreground's active pointer. A dangling or finished
  /// pointer never falls back to an older snapshot.
  Future<LiveTimerState?> read() => _read(SharedPreferencesAsync());

  Future<LiveTimerState?> _read(SharedPreferencesAsync prefs) async {
    final pointer = await prefs.getString(_activePointerKey);
    return _readAt(prefs, pointer);
  }

  Future<LiveTimerState?> _readAt(
    SharedPreferencesAsync prefs,
    String? pointer,
  ) async {
    if (pointer != null) {
      if (pointer == _finished) return null;
      if (pointer == _unscoped) {
        return _decode(await prefs.getString(_snapshotKey));
      }
      if (!pointer.startsWith(_sessionPrefix)) return null;
      final id = pointer.substring(_sessionPrefix.length);
      final snapshot = _decode(await prefs.getString(_snapshotKeyFor(id)));
      return snapshot?.sessionId == id ? snapshot : null;
    }

    // Upgrade without changing the identity of a v2 timer already displayed.
    // A background action may write its session record before the foreground
    // publishes the first v3 pointer; prefer that record for the same v2 ID.
    final legacy = await prefs.getString(_snapshotKey);
    if (legacy != null) {
      final snapshot = _decode(legacy);
      final id = snapshot?.sessionId;
      if (id == null) return snapshot;
      final updated = _decode(await prefs.getString(_snapshotKeyFor(id)));
      return updated?.sessionId == id ? updated : snapshot;
    }

    final accumulatedMillis =
        await prefs.getInt(LiveTimerStore.accumulatedKey) ?? 0;
    final startedAtMillis = await prefs.getInt(LiveTimerStore.startedAtKey);
    if (startedAtMillis == null && accumulatedMillis <= 0) return null;
    return LiveTimerState(
      accumulated: Duration(milliseconds: accumulatedMillis),
      startedAt: startedAtMillis == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(startedAtMillis),
      title: await prefs.getString(LiveTimerStore.titleKey) ?? '',
      project: await prefs.getString(LiveTimerStore.projectKey) ?? '',
      category: await prefs.getString(LiveTimerStore.categoryKey) ?? '',
    );
  }

  static LiveTimerState? _decode(String? snapshot) {
    if (snapshot == null) return null;
    final data = jsonDecode(snapshot) as Map<String, dynamic>;
    final startedAt = data['startedAt'] as int?;
    final state = LiveTimerState(
      sessionId: data['id'] as String?,
      revision: data['revision'] as int? ?? 0,
      accumulated: Duration(milliseconds: data['accumulated'] as int? ?? 0),
      startedAt: startedAt == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(startedAt),
      title: data['title'] as String? ?? '',
      project: data['project'] as String? ?? '',
      category: data['category'] as String? ?? '',
    );
    return state.isActive ? state : null;
  }

  static Future<void> _writeSnapshot(
    SharedPreferencesAsync prefs,
    String key,
    LiveTimerState state,
  ) => prefs.setString(
    key,
    jsonEncode({
      'id': state.sessionId,
      'revision': state.revision,
      'accumulated': state.accumulated.inMilliseconds,
      'startedAt': state.startedAt?.millisecondsSinceEpoch,
      'title': state.title,
      'project': state.project,
      'category': state.category,
    }),
  );

  static Future<void> _removeOldSnapshot(
    SharedPreferencesAsync prefs,
    String id,
  ) async {
    // A failed cleanup cannot undo publication of the active pointer.
    try {
      await prefs.remove(_snapshotKeyFor(id));
    } catch (_) {
      // An unreferenced record is never visible to readers after publication.
    }
  }

  /// Writes a current snapshot or acknowledges only the specified session.
  /// Returns false when the identity or version has already changed.
  Future<bool> write(
    LiveTimerState state, {
    String? expectedSessionId,
  }) => _serialize(() async {
    final prefs = SharedPreferencesAsync();
    final pointer = await prefs.getString(_activePointerKey);
    final current = await _readAt(prefs, pointer);
    if (expectedSessionId != null && current?.sessionId != expectedSessionId) {
      return false;
    }
    if (current != null &&
        current.sessionId == state.sessionId &&
        current.revision > state.revision) {
      return false;
    }
    // Only foreground writes may publish or clear this pointer. First persist
    // the referenced snapshot so interrupted publication leaves the old
    // pointer valid, never points readers at a partially written session.
    final id = state.sessionId;
    final nextPointer = !state.isActive
        ? _finished
        : id == null
        ? _unscoped
        : _sessionPointer(id);
    if (state.isActive) {
      await _writeSnapshot(
        prefs,
        id == null ? _snapshotKey : _snapshotKeyFor(id),
        state,
      );
    }
    if (pointer != nextPointer) {
      await prefs.setString(_activePointerKey, nextPointer);
    }
    final previousId = current?.sessionId;
    if (previousId != null && previousId != id) {
      await _removeOldSnapshot(prefs, previousId);
    }
    return true;
  });

  /// Applies a notification's desired state only to the snapshot displayed.
  /// A stale, duplicate, or unscoped action never toggles or starts a session.
  Future<LiveTimerState?> setRunning(
    bool running, {
    required String sessionId,
    required int revision,
    DateTime? at,
  }) => _serialize(() async {
    if (sessionId.isEmpty || revision < 0) return null;
    final prefs = SharedPreferencesAsync();
    final state = await _read(prefs);
    if (state == null ||
        state.sessionId != sessionId ||
        state.revision != revision ||
        state.isRunning == running) {
      return null;
    }
    final moment = at ?? DateTime.now();
    final next = running ? state.resumed(moment) : state.paused(moment);
    // A delayed background write can only affect its own record. It cannot
    // restore a cleared timer or replace a later foreground session. The
    // revision check is not a cross-isolate CAS within the same session.
    await _writeSnapshot(prefs, _snapshotKeyFor(sessionId), next);
    if ((await _read(prefs))?.sessionId != sessionId) {
      await _removeOldSnapshot(prefs, sessionId);
      return null;
    }
    return next;
  });
}
