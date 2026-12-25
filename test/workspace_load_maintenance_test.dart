import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grove/data/grove_repository.dart';
import 'package:grove/data/workspace_backup.dart';
import 'package:grove/models/work_entry.dart';
import 'package:grove/screens/workspace_controller.dart';
import 'package:grove/services/live_timer_store.dart';
import 'package:grove/services/local_backup_service.dart';
import 'package:grove/services/notification_service.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

class _Repository extends InMemoryGroveRepository {
  _Repository(WorkspaceSnapshot snapshot) : super(snapshot: snapshot);
  bool failLoad = false;

  @override
  Future<WorkspaceSnapshot> load() async {
    if (failLoad) throw const FileSystemException('Cannot read workspace');
    return super.load();
  }
}

/// Records attempts to open backup staging without replacing the real writes.
class _BackupDirectory implements Directory {
  _BackupDirectory(this.directory);

  final Directory directory;
  int creates = 0;

  @override
  String get path => directory.path;

  @override
  Future<Directory> create({bool recursive = false}) {
    creates++;
    return directory.create(recursive: recursive);
  }

  @override
  Future<bool> exists() => directory.exists();

  @override
  List<FileSystemEntity> listSync({
    bool recursive = false,
    bool followLinks = true,
  }) => directory.listSync(recursive: recursive, followLinks: followLinks);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

WorkspaceSnapshot _snapshot(String title, {bool initialized = true}) =>
    WorkspaceSnapshot(
      projects: const ['Grove'],
      entries: [
        WorkEntry(
          id: 'entry',
          title: title,
          project: 'Grove',
          duration: const Duration(minutes: 20),
          date: DateTime(2026, 11, 15),
          category: 'Build',
        ),
      ],
      remindersEnabled: true,
      reminderHour: 9,
      reminderMinute: 15,
      isInitialized: initialized,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  AndroidFlutterLocalNotificationsPlugin.registerWith();
  const clock = MethodChannel('com.grove.app/reminder_clock');
  const notifications = MethodChannel(
    'dexterous.com/flutter/local_notifications',
  );
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late Directory directory;
  late _BackupDirectory backupDirectory;
  late Map<String, String> healthyCopies;
  late List<MethodCall> alarmOperations;
  late Completer<MethodCall> scheduled;
  late String zone;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('grove-load-maintenance');
    backupDirectory = _BackupDirectory(directory);
    LocalBackupService.debugDirectoryOverride = backupDirectory;
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    healthyCopies = {
      for (var i = 1; i <= 5; i++)
        'backup-2000-01-0$i.json': WorkspaceBackup.encode(
          _snapshot('Historical entry $i'),
        ),
    };
    for (final file in healthyCopies.entries) {
      File('${directory.path}/${file.key}').writeAsStringSync(file.value);
    }
    alarmOperations = [];
    scheduled = Completer<MethodCall>();
    zone = 'Asia/Kolkata';
    messenger.setMockMethodCallHandler(clock, (call) async {
      expect(call.method, 'getClock');
      return {'zone': zone, 'exact': false};
    });
    messenger.setMockMethodCallHandler(notifications, (call) async {
      if (call.method == 'initialize' ||
          call.method == 'requestNotificationsPermission') {
        return true;
      }
      if ((call.method == 'cancel' || call.method == 'zonedSchedule') &&
          (call.arguments as Map)['id'] ==
              NotificationService.reminderNotificationId) {
        alarmOperations.add(call);
        if (call.method == 'zonedSchedule' && !scheduled.isCompleted) {
          scheduled.complete(call);
        }
      }
      return null;
    });
  });

  tearDown(() async {
    await LocalBackupService.debugDailyCopies;
    LocalBackupService.debugDirectoryOverride = null;
    SharedPreferencesAsyncPlatform.instance = null;
    messenger.setMockMethodCallHandler(clock, null);
    messenger.setMockMethodCallHandler(notifications, null);
    await directory.delete(recursive: true);
  });

  Map<String, String> savedFiles() => {
    for (final file in directory.listSync().whereType<File>())
      file.uri.pathSegments.last: file.readAsStringSync(),
  };

  Future<void> waitForRotation() async {
    final oldest = File('${directory.path}/backup-2000-01-01.json');
    final deadline = DateTime.now().add(const Duration(seconds: 20));
    while (await oldest.exists() && DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(await oldest.exists(), isFalse, reason: 'daily rotation finished');
  }

  test('failed load leaves the five healthy recovery copies intact', () async {
    final repository = _Repository(_snapshot('Recovered work'))
      ..failLoad = true;
    final workspace = WorkspaceController(repository: repository);
    addTearDown(workspace.dispose);

    await workspace.load();
    // Allow a wrongly enqueued daily backup to reach the directory boundary.
    await Future<void>.delayed(Duration.zero);
    if (backupDirectory.creates > 0) await waitForRotation();
    expect(workspace.loadError, isNotNull);
    expect(
      savedFiles(),
      healthyCopies,
      reason: 'failed load must not rotate recovery copies from defaults',
    );
  });

  test(
    'failed load preserves the alarm and timer; retry uses saved settings',
    () async {
      final repository = _Repository(_snapshot('Recovered work'))
        ..failLoad = true;
      final workspace = WorkspaceController(repository: repository);
      addTearDown(workspace.dispose);
      await LiveTimerStore.write(
        const LiveTimerState(
          accumulated: Duration(minutes: 25),
          title: 'In progress',
        ),
      );

      await workspace.load();
      await Future<void>.delayed(Duration.zero);
      expect(workspace.loadError, isNotNull);
      expect(workspace.timerElapsed, const Duration(minutes: 25));
      expect(workspace.timerTitle, 'In progress');
      expect(
        alarmOperations,
        isEmpty,
        reason: 'failed load must not schedule or cancel an existing reminder',
      );

      repository.failLoad = false;
      final retryDone = Completer<void>();
      void onChange() {
        if (!workspace.isLoading && !retryDone.isCompleted) {
          retryDone.complete();
        }
      }

      workspace.addListener(onChange);
      addTearDown(() => workspace.removeListener(onChange));
      workspace.retryLoad();
      await retryDone.future.timeout(const Duration(seconds: 3));

      expect(workspace.loadError, isNull);
      expect(workspace.entries.single.title, 'Recovered work');
      final reminder = await scheduled.future.timeout(
        const Duration(seconds: 3),
      );
      final settings = reminder.arguments as Map;
      expect(settings['scheduledDateTime'], endsWith('T09:15:00'));
      expect(settings['timeZoneName'], 'Asia/Kolkata');
      expect(alarmOperations.map((call) => call.method), ['zonedSchedule']);
      await waitForRotation();
      final copies = await LocalBackupService.list();
      expect(copies, hasLength(5));
      final newest = await LocalBackupService.read(copies.first);
      expect(newest?.entries?.single.title, 'Recovered work');
    },
  );

  test(
    'returning to the app cannot refresh an alarm after a failed reload',
    () async {
      final repository = _Repository(_snapshot('Previously loaded work'));
      final workspace = WorkspaceController(repository: repository);
      addTearDown(workspace.dispose);
      await workspace.load();
      await scheduled.future.timeout(const Duration(seconds: 3));
      await waitForRotation();

      repository.failLoad = true;
      await workspace.load();
      expect(workspace.loadError, isNotNull);
      expect(workspace.remindersEnabled, isTrue);
      expect(workspace.reminderHour, 9);
      expect(workspace.entries.single.title, 'Previously loaded work');
      // Drain any initial requests before checking the separate resume path.
      await NotificationService.scheduleDailyReminder(
        enabled: true,
        hour: 9,
        minute: 15,
        onlyIfChanged: true,
      );
      alarmOperations.clear();

      zone = 'Asia/Tokyo';
      await workspace.refreshReminderClock();
      expect(alarmOperations, isEmpty);
    },
  );

  test(
    'an uninitialized workspace leaves backup copies and alarms untouched',
    () async {
      final workspace = WorkspaceController(
        repository: _Repository(
          _snapshot('Not initialized', initialized: false),
        ),
      );
      addTearDown(workspace.dispose);

      await workspace.load();
      await Future<void>.delayed(Duration.zero);
      expect(workspace.needsWorkspaceSetup, isTrue);
      expect(backupDirectory.creates, 0);
      expect(savedFiles(), healthyCopies);
      expect(alarmOperations, isEmpty);
    },
  );
}
