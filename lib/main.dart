import 'package:flutter/material.dart';

import 'data/work_tracker_repository.dart';
import 'screens/app_shell.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(WorkTrackerApp(repository: SharedPreferencesWorkTrackerRepository()));
}

class WorkTrackerApp extends StatelessWidget {
  const WorkTrackerApp({this.repository, super.key});

  final WorkTrackerRepository? repository;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Work Tracker',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: AppShell(repository: repository),
    );
  }
}
