import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grove/theme/app_theme.dart';
import 'package:grove/theme/editorial_palette.dart';
import 'package:grove/widgets/ui/action_tile.dart';
import 'package:grove/widgets/ui/category_pill.dart';
import 'package:grove/widgets/ui/chip_row.dart';
import 'package:grove/widgets/ui/duration_stepper.dart';
import 'package:grove/widgets/ui/empty_state.dart';
import 'package:grove/widgets/ui/grove_card.dart';
import 'package:grove/widgets/ui/grove_nav_bar.dart';
import 'package:grove/widgets/ui/grove_sheet.dart';
import 'package:grove/widgets/ui/hero_card.dart';
import 'package:grove/widgets/ui/inline_banner.dart';
import 'package:grove/widgets/ui/project_picker.dart';
import 'package:grove/widgets/ui/ring_progress.dart';
import 'package:grove/widgets/ui/section_header.dart';
import 'package:grove/widgets/ui/segmented_pill.dart';
import 'package:grove/widgets/ui/skeleton.dart';
import 'package:grove/widgets/ui/stat_tile.dart';

Widget _app(Widget child, {bool dark = false}) => MaterialApp(
  theme: buildAppTheme(brightness: dark ? Brightness.dark : Brightness.light),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(
      disableAnimations: true,
      textScaler: const TextScaler.linear(1.3),
    ),
    child: child!,
  ),
  home: Scaffold(body: child),
);

void main() {
  for (final dark in [false, true]) {
    testWidgets(
      'only the Today-selected dock adopts editorial colors ($dark)',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final semantics = tester.ensureSemantics();
        try {
          const tabNames = ['Today', 'Timeline', 'Insights', 'Settings'];
          const selectedIcons = [
            Icons.grid_view_rounded,
            Icons.view_agenda_rounded,
            Icons.insights_rounded,
            Icons.tune_rounded,
          ];
          const logKey = ValueKey('log-work-button');
          for (var index = 0; index < tabNames.length; index++) {
            await tester.pumpWidget(
              _app(
                GroveNavBar(
                  selectedIndex: index,
                  onSelect: (_) {},
                  onLog: () {},
                  onLogLongPress: () {},
                ),
                dark: dark,
              ),
            );
            await tester.pumpAndSettle();
            final dock = find.byType(GroveNavBar);
            final material = tester
                .widgetList<Material>(
                  find.descendant(of: dock, matching: find.byType(Material)),
                )
                .first;
            final context = tester.element(dock);
            final evergreen = Theme.of(context).grove;
            final editorial = EditorialPalette.of(context);
            final isToday = index == 0;
            expect(
              material.color,
              isToday ? editorial.surface : evergreen.surfaceRaised,
            );
            expect(
              (material.shape! as RoundedRectangleBorder).side.color,
              isToday
                  ? Color.alphaBlend(
                      editorial.line.withValues(alpha: .5),
                      editorial.surface,
                    )
                  : evergreen.hairline,
            );
            expect(material.elevation, dark ? 0 : (isToday ? 3 : 6));
            expect(
              material.shadowColor,
              Colors.black.withValues(alpha: isToday ? .08 : .14),
            );
            final selected = find.byIcon(selectedIcons[index]);
            final selectedColor = isToday ? editorial.accent : evergreen.brand;
            expect(tester.widget<Icon>(selected).color, selectedColor);
            expect(
              tester.widget<Text>(find.text(tabNames[index])).style!.color,
              selectedColor,
            );
            final selectedPill = tester.widget<AnimatedContainer>(
              find.ancestor(
                of: selected,
                matching: find.byType(AnimatedContainer),
              ),
            );
            expect(
              (selectedPill.decoration! as BoxDecoration).color,
              isToday ? editorial.accentSoft : evergreen.brandSoft,
            );
            final unselected = find.byIcon(
              isToday ? Icons.view_agenda_outlined : Icons.grid_view_outlined,
            );
            expect(
              tester.widget<Icon>(unselected).color,
              isToday ? editorial.inkMuted : evergreen.inkMuted,
            );
            final log = tester.widget<IconButton>(find.byKey(logKey));
            expect(
              log.style!.backgroundColor!.resolve({}),
              evergreen.brandFill,
            );
            expect(
              log.style!.foregroundColor!.resolve({}),
              evergreen.onBrandFill,
            );
            expect(tester.getSize(find.byKey(logKey)), const Size(52, 52));
            expect(find.bySemanticsLabel('Log work'), findsOneWidget);
            for (final name in tabNames) {
              expect(find.bySemanticsLabel(name), findsOneWidget);
            }
          }
        } finally {
          semantics.dispose();
        }
      },
    );
  }
  for (final dark in [false, true]) {
    testWidgets('passive category retains semantic ink in $dark theme', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(const CategoryPill(category: 'Build'), dark: dark),
      );
      final chip = tester.widget<Chip>(find.byType(Chip));
      final context = tester.element(find.byType(Chip));
      final category = Theme.of(context).grove.category('Build');
      expect(chip.labelStyle!.color, category.ink);
      expect(chip.backgroundColor, category.tint);
      expect(find.byType(ChoiceChip), findsNothing);
    });
  }
  for (final dark in [false, true]) {
    testWidgets(
      'UI kit renders at 320dp / 1.3x in ${dark ? 'dark' : 'light'}',
      (tester) async {
        tester.view.physicalSize = const Size(320, 720);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final project = TextEditingController(text: 'Grove');
        addTearDown(project.dispose);
        await tester.pumpWidget(
          _app(
            ListView(
              padding: const EdgeInsets.all(16),
              children: [
                GroveCard(child: const Text('A calm card'), onTap: () {}),
                const SizedBox(height: 16),
                const HeroCard(
                  eyebrow: 'THIS WEEK',
                  numeral: Text('12h 30m'),
                  caption: '6 entries',
                  trailing: RingProgress(value: .5),
                ),
                SectionHeader(
                  title: 'A useful section',
                  trailing: TextButton(
                    onPressed: () {},
                    child: const Text('See all'),
                  ),
                ),
                CategoryPill(category: 'Build', selected: true, onTap: () {}),
                const CategoryDot(category: 'Learning'),
                ChipRow(
                  selectedIndex: 1,
                  children: [
                    const Chip(label: Text('First')),
                    const Chip(label: Text('Selected')),
                  ],
                ),
                SegmentedPill<int>(
                  options: const {0: 'System', 1: 'Light', 2: 'Dark'},
                  value: 0,
                  onChanged: (_) {},
                ),
                const StatTile(
                  value: '2h 15m',
                  label: 'Logged today',
                  delta: 12,
                ),
                const DeltaChip(percent: -15),
                DurationStepper(minutes: 90, onChanged: (_) {}),
                ProjectPicker(projects: const ['Grove'], controller: project),
                ActionTile(
                  icon: Icons.history_rounded,
                  title: 'Local backups',
                  subtitle: 'Daily snapshots',
                  onTap: () {},
                ),
                const EmptyState(
                  icon: Icons.work_outline_rounded,
                  title: 'Nothing logged yet',
                  body: 'Start with a small step.',
                ),
                InlineBanner(
                  message: 'Your backup could not refresh.',
                  error: true,
                  action: TextButton(
                    onPressed: () {},
                    child: const Text('Retry'),
                  ),
                ),
                const SkeletonLine(),
                const SkeletonCard(),
                const GroveSheet(
                  title: 'A sheet',
                  subtitle: 'Helpful context',
                  actions: Text('Pinned action'),
                  child: Text('Scrollable content'),
                ),
                GroveNavBar(
                  selectedIndex: 0,
                  onSelect: (_) {},
                  onLog: () {},
                  onLogLongPress: () {},
                ),
              ],
            ),
            dark: dark,
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        for (var step = 0; step < 6; step++) {
          await tester.drag(find.byType(ListView), const Offset(0, -420));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
        await tester.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets('chip row reveals a selected chip without scrolling its parent', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(
        ListView(
          children: [
            ChipRow(
              selectedIndex: 9,
              children: [
                for (var index = 0; index < 10; index++)
                  ChoiceChip(
                    label: Text('Project $index'),
                    selected: index == 9,
                    onSelected: (_) {},
                  ),
              ],
            ),
            const SizedBox(height: 1200),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Project 9').hitTestable(), findsOneWidget);
    final vertical = tester.state<ScrollableState>(
      find.byType(Scrollable).first,
    );
    expect(vertical.position.pixels, 0);
  });
}
