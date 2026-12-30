import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'data/grove_repository.dart';
import 'screens/app_shell.dart';
import 'screens/workspace_controller.dart';
import 'services/notification_service.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(const [
      'Inter',
    ], await rootBundle.loadString('assets/fonts/OFL.txt'));
    yield LicenseEntryWithLineBreaks(const [
      'Red Hat Display',
    ], await rootBundle.loadString('assets/fonts/RedHatDisplay-OFL.txt'));
  });
  runApp(GroveApp(repository: DriftGroveRepository()));
}

class GroveApp extends StatefulWidget {
  const GroveApp({this.repository, super.key});

  final GroveRepository? repository;

  @override
  State<GroveApp> createState() => _GroveAppState();
}

class _GroveAppState extends State<GroveApp> {
  late final WorkspaceController _workspace;

  @override
  void initState() {
    super.initState();
    unawaited(NotificationService.bootstrap());
    _workspace = WorkspaceController(
      repository: widget.repository ?? InMemoryGroveRepository(),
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
        title: 'Grove',
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        darkTheme: buildAppTheme(brightness: Brightness.dark),
        // Grove's tokens cannot fade between palettes, so Material's fade
        // would show both themes at once. Switch in a single frame instead.
        themeAnimationStyle: AnimationStyle.noAnimation,
        themeMode: themeModeFromName(_workspace.themeMode),
        home: AppShell(workspace: _workspace),
      ),
    );
  }
}
