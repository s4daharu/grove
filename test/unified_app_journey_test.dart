import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grove/data/grove_repository.dart';
import 'package:grove/main.dart';
import 'package:grove/screens/home_screen.dart';
import 'package:grove/screens/insights_screen.dart';
import 'package:grove/screens/settings_screen.dart';
import 'package:grove/screens/timeline_screen.dart';
import 'package:grove/widgets/ui/grove_nav_bar.dart';
import 'package:grove/widgets/work_entry_editor.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';
    testWidgets('one app canvas across all tabs and Log ($mode)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(top: 25, bottom: 24);
      tester.view.viewPadding = const FakeViewPadding(top: 25, bottom: 24);
      addTearDown(tester.view.reset);
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      addTearDown(() => SharedPreferencesAsyncPlatform.instance = null);

      await tester.pumpWidget(
        GroveApp(
          repository: InMemoryGroveRepository(
            snapshot: WorkspaceSnapshot(
              projects: const ['Grove'],
              isInitialized: true,
              themeMode: mode,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final expectedCanvas = dark
          ? const Color(0xFF12142A)
          : const Color(0xFFEEF0F8);
      final expectedAction = dark
          ? const Color(0xFF9AA1FF)
          : const Color(0xFF343A94);
      final tabs = [HomeScreen, TimelineScreen, InsightsScreen, SettingsScreen];
      for (var i = 0; i < tabs.length; i++) {
        final dock = tester.widget<GroveNavBar>(find.byType(GroveNavBar));
        dock.onSelect(i);
        await tester.pumpAndSettle();
        final theme = Theme.of(tester.element(find.byType(tabs[i])));
        expect(theme.scaffoldBackgroundColor, expectedCanvas);
        expect(theme.colorScheme.primary, expectedAction);
      }
      await tester.tap(find.byKey(const ValueKey('log-work-button')));
      await tester.pumpAndSettle();
      final editor = find.byType(WorkEntryEditor);
      expect(editor, findsOneWidget);
      final editorTheme = Theme.of(tester.element(editor));
      expect(editorTheme.scaffoldBackgroundColor, expectedCanvas);
      expect(editorTheme.colorScheme.primary, expectedAction);
      expect(tester.takeException(), isNull);
    });
  }
}
