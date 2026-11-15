import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grove/data/grove_repository.dart';
import 'package:grove/main.dart';
import 'package:grove/models/work_entry.dart';
import 'package:grove/screens/home_screen.dart';
import 'package:grove/widgets/ui/grove_nav_bar.dart';

void main() {
  for (final width in [320.0, 360.0]) {
    for (final bottomInset in [0.0, 24.0]) {
      testWidgets('dock overlays every tab at $width dp / $bottomInset inset', (
        tester,
      ) async {
        const height = 800.0;
        tester.view.physicalSize = Size(width, height);
        tester.view.devicePixelRatio = 1;
        tester.view.padding = FakeViewPadding(bottom: bottomInset);
        tester.view.viewPadding = FakeViewPadding(bottom: bottomInset);
        addTearDown(tester.view.reset);
        final today = DateTime.now();
        await tester.pumpWidget(
          GroveApp(
            repository: InMemoryGroveRepository(
              snapshot: WorkspaceSnapshot(
                entries: List.generate(
                  20,
                  (index) => WorkEntry(
                    id: 'entry-$index',
                    title: 'Work $index',
                    project: 'Grove',
                    category: 'Build',
                    duration: const Duration(minutes: 30),
                    date: today,
                  ),
                ),
                projects: const ['Grove'],
                isInitialized: true,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        Future<void> checkTab(int index) async {
          final dock = tester.widget<GroveNavBar>(find.byType(GroveNavBar));
          dock.onSelect(index);
          await tester.pumpAndSettle();
          final viewport = find.byType(Viewport).first;
          // This catches SafeArea accidentally restoring the old solid strip:
          // the *viewport*, not just the Scaffold, must extend below the dock.
          expect(tester.getBottomRight(viewport).dy, height);
          final context = tester.element(viewport);
          final clearance = MediaQuery.paddingOf(context).bottom;
          expect(
            clearance,
            greaterThanOrEqualTo(
              tester.getSize(find.byType(GroveNavBar)).height,
            ),
          );
          final scrollable = tester.state<ScrollableState>(
            find.byType(Scrollable).first,
          );
          scrollable.position.jumpTo(scrollable.position.maxScrollExtent);
          await tester.pump();
          expect(scrollable.position.extentAfter, 0);
          if (index == 0) {
            expect(
              tester
                  .widget<ListView>(find.byType(ListView).first)
                  .padding!
                  .resolve(TextDirection.ltr)
                  .bottom,
              greaterThanOrEqualTo(clearance + 24),
            );
          } else if (index == 1) {
            final footers = tester.widgetList<SliverToBoxAdapter>(
              find.byType(SliverToBoxAdapter),
            );
            expect(
              (footers.last.child! as SizedBox).height,
              greaterThanOrEqualTo(clearance + 28),
            );
          } else {
            final paddings = tester.widgetList<SliverPadding>(
              find.byType(SliverPadding),
            );
            expect(
              paddings.any(
                (widget) =>
                    widget.padding.resolve(TextDirection.ltr).bottom >=
                    clearance + 28,
              ),
              isTrue,
            );
          }
          expect(tester.takeException(), isNull);
        }

        for (var index = 0; index < 4; index++) {
          await checkTab(index);
        }
        // The inset must grow with the mini player, not just the dock.
        final workspace = tester
            .widget<HomeScreen>(find.byType(HomeScreen, skipOffstage: false))
            .workspace;
        workspace.startTimer();
        workspace.pauseTimer();
        await tester.pumpAndSettle();
        await checkTab(1);
        workspace.resetTimer();
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpWidget(const SizedBox());
      });
    }
  }
}
