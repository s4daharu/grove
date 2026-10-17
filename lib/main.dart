import 'dart:async';

import 'package:flutter/material.dart';

import 'data/work_tracker_repository.dart';
import 'screens/app_shell.dart';
import 'screens/workspace_controller.dart';
import 'services/notification_service.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(WorkTrackerApp(repository: DriftWorkTrackerRepository()));
}

class WorkTrackerApp extends StatefulWidget {
  const WorkTrackerApp({this.repository, super.key});

  final WorkTrackerRepository? repository;

  @override
  State<WorkTrackerApp> createState() => _WorkTrackerAppState();
}

class _WorkTrackerAppState extends State<WorkTrackerApp> {
  late final WorkspaceController _workspace;

  @override
  void initState() {
    super.initState();
    unawaited(NotificationService.bootstrap());
    _workspace = WorkspaceController(
      repository: widget.repository ?? InMemoryWorkTrackerRepository(),
    )..load();
  }

  @override
  void dispose() {
    _workspace.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _workspace,
      builder: (context, _) => MaterialApp(
        title: 'Work Tracker',
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        darkTheme: buildAppTheme(brightness: Brightness.dark),
        themeMode: themeModeFromName(_workspace.themeMode),
        home: AppShell(workspace: _workspace),
      ),
    );
  }
}
