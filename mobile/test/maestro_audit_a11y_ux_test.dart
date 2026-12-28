import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:padaro/padaro_theme_reveal.dart';
import 'package:padaro/pickup_map.dart';
import 'package:padaro/resident_auth.dart';
import 'package:padaro/resident_theme.dart';
import 'package:padaro/resident_ui.dart';

double _contrastRatio(Color a, Color b) {
  final l1 = a.computeLuminance();
  final l2 = b.computeLuminance();
  final lighter = l1 > l2 ? l1 : l2;
  final darker = l1 > l2 ? l2 : l1;
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  test('Pickup map center and presets stay within Bukidnon', () {
    expect(kDefaultMapCenter.lat, inInclusiveRange(8.10, 8.22));
    expect(kDefaultMapCenter.lng, inInclusiveRange(125.05, 125.20));
    expect(kMapPresets, isNotEmpty);
    for (final preset in kMapPresets) {
      expect(preset.coords.lat, inInclusiveRange(7.30, 8.70));
      expect(preset.coords.lng, inInclusiveRange(124.50, 125.60));
      expect(preset.label.toLowerCase(), isNot(contains('bacolod')));
    }
  });

  test('Light and dark theme key color pairs meet WCAG AA contrast', () {
    expect(
      _contrastRatio(padaroAccentLight, Colors.white),
      greaterThanOrEqualTo(4.5),
    );
    final lightScheme = residentTheme().colorScheme;
    final darkScheme = residentDarkTheme().colorScheme;
    expect(
      _contrastRatio(lightScheme.error, lightScheme.onError),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      _contrastRatio(darkScheme.error, darkScheme.onError),
      greaterThanOrEqualTo(4.5),
    );
  });

  for (final entry in <String, ThemeData>{
    'light': residentTheme(),
    'dark': residentDarkTheme(),
  }.entries) {
    testWidgets(
      'Shared Explore controls pass tap-target and labeled-target guidelines (${entry.key})',
      (tester) async {
        final handle = tester.ensureSemantics();
        try {
          final controller = TextEditingController();
          addTearDown(controller.dispose);

          await tester.pumpWidget(
            MaterialApp(
              theme: entry.value,
              home: Scaffold(
                body: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      PadaroFloatingSearchBar(
                        controller: controller,
                        hintText: 'Search equipment',
                        filterTooltip: 'Select rental dates',
                        hasActiveFilter: true,
                        onFilterTap: () {},
                      ),
                      const SizedBox(height: 16),
                      PadaroFloatingMapButton(count: 4, onTap: () {}),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          PadaroCategoryCircle(
                            icon: Icons.calendar_today_outlined,
                            label: 'Weekend',
                            selected: true,
                            onTap: () {},
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      const PadaroMetricRow(
                        items: [
                          PadaroMetricItem(value: '5', label: 'Active'),
                          PadaroMetricItem(value: '2', label: 'Listings'),
                        ],
                      ),
                      const SizedBox(height: 16),
                      PadaroFilterBar(
                        children: [
                          PadaroFilterChip(
                            label: 'All (3)',
                            selected: true,
                            onTap: () {},
                          ),
                          PadaroFilterChip(
                            label: 'Action needed (0)',
                            selected: false,
                            isEmpty: true,
                            onTap: () {},
                          ),
                          PadaroFilterChip(
                            label: 'Weekend',
                            icon: Icons.weekend_outlined,
                            selected: false,
                            onTap: () {},
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      PadaroSegmentedNav<String>(
                        selected: 'all',
                        onChanged: (_) {},
                        segments: const [
                          PadaroNavSegment(
                            value: 'all',
                            label: 'All',
                            count: 4,
                            semanticLabel: 'All (4)',
                          ),
                          PadaroNavSegment(
                            value: 'action',
                            label: 'Action',
                            count: 0,
                            semanticLabel: 'Action needed (0)',
                          ),
                          PadaroNavSegment(
                            value: 'waiting',
                            label: 'Waiting',
                            count: 3,
                            semanticLabel: 'Waiting (3)',
                          ),
                          PadaroNavSegment(
                            value: 'history',
                            label: 'History',
                            count: 1,
                            semanticLabel: 'History (1)',
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
        } finally {
          handle.dispose();
        }
      },
    );

    testWidgets(
      'AuthScreen passes tap-target and labeled-target guidelines (${entry.key})',
      (tester) async {
        final handle = tester.ensureSemantics();
        try {
          await tester.pumpWidget(
            MaterialApp(
              theme: entry.value,
              home: const AuthScreen(
                auth: null,
                session: null,
                sessionError: false,
              ),
            ),
          );
          await tester.pumpAndSettle();

          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        } finally {
          handle.dispose();
        }
      },
    );
  }

  testWidgets(
    'Explore hero left-aligns heading copy and availability banner preserves detail at large text scale',
    (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: residentTheme(),
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(360, 800),
              textScaler: TextScaler.linear(1.5),
            ),
            child: Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PadaroExploreHero(
                      title: 'Equipment near you',
                      subtitle: 'Rent equipment, machinery, and vehicles',
                      searchBar: PadaroFloatingSearchBar(
                        controller: controller,
                        hintText: 'Search equipment',
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(PadaroSpace.lg),
                      child: PadaroAvailabilityBanner(
                        headline: 'Daily equipment rentals',
                        detail: 'Dec 6–8 · 3 days',
                        ctaLabel: 'Change dates',
                        onTapCta: () {},
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final heroTitle = tester.widget<Text>(find.text('Equipment near you'));
      expect(heroTitle.textAlign, TextAlign.start);
      expect(find.text('Dec 6–8 · 3 days'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'PadaroThemeToggleButton exposes semantic label and switches immediately when animations are disabled',
    (tester) async {
      final handle = tester.ensureSemantics();
      final originalMode = padaroThemeMode.value;
      padaroThemeMode.value = ThemeMode.light;
      addTearDown(() => padaroThemeMode.value = originalMode);
      try {
        await tester.pumpWidget(
          PadaroThemeRevealHost(
            child: ValueListenableBuilder<ThemeMode>(
              valueListenable: padaroThemeMode,
              builder: (context, mode, _) => MaterialApp(
                theme: residentTheme(),
                darkTheme: residentDarkTheme(),
                themeMode: mode,
                home: const MediaQuery(
                  data: MediaQueryData(disableAnimations: true),
                  child: Scaffold(
                    body: Center(child: PadaroThemeToggleButton()),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await tester.tap(find.byTooltip('Switch to dark mode'));
        await tester.pump();
        expect(padaroThemeMode.value, ThemeMode.dark);
      } finally {
        handle.dispose();
      }
    },
  );

  test('PaDaro identity tokens and button themes stay consistent', () {
    final light = residentTheme();
    final dark = residentDarkTheme();

    // PaDaro Harvest Orange + Warm Charcoal + Warm Stone neutral tones.
    expect(forest, const Color(0xff1c1917));
    expect(light.colorScheme.primary, const Color(0xffb84111));
    expect(dark.colorScheme.primary, const Color(0xfff08a4b));
    expect(
      PadaroStatusColors.light.foreground[PadaroTone.neutral],
      const Color(0xff57534e),
    );
    expect(
      PadaroStatusColors.light.background[PadaroTone.neutral],
      const Color(0xffefede8),
    );
    expect(
      PadaroStatusColors.dark.foreground[PadaroTone.neutral],
      const Color(0xffd6d3d1),
    );
    expect(
      PadaroStatusColors.dark.background[PadaroTone.neutral],
      const Color(0xff2b2825),
    );

    // Uniform rounded-16 (PadaroRadius.lg) shape and >= 48dp height on all buttons.
    for (final theme in [light, dark]) {
      final filled = theme.filledButtonTheme.style!;
      final outlined = theme.outlinedButtonTheme.style!;
      final text = theme.textButtonTheme.style!;
      final elevated = theme.elevatedButtonTheme.style!;

      for (final style in [filled, outlined, text, elevated]) {
        expect(
          style.minimumSize?.resolve({})?.height,
          greaterThanOrEqualTo(48),
        );
        final shape = style.shape?.resolve({});
        expect(shape, isA<RoundedRectangleBorder>());
        expect(
          (shape as RoundedRectangleBorder).borderRadius,
          BorderRadius.circular(PadaroRadius.lg),
        );
      }
    }
  });

  for (final entry in <String, ThemeData>{
    'light': residentTheme(),
    'dark': residentDarkTheme(),
  }.entries) {
    testWidgets(
      'PadaroButtonStyles and PadaroAvailabilityBanner enforce 48dp targets, PadaroRadius.lg, and AA contrast (${entry.key})',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: entry.value,
            home: Builder(
              builder: (context) {
                final dangerFilled = PadaroButtonStyles.dangerFilled(context);
                final bg = dangerFilled.backgroundColor!.resolve({})!;
                final fg = dangerFilled.foregroundColor!.resolve({})!;
                expect(_contrastRatio(fg, bg), greaterThanOrEqualTo(4.5));

                for (final style in [
                  PadaroButtonStyles.compactFilled(context),
                  PadaroButtonStyles.compactOutlined(context),
                  PadaroButtonStyles.compactText(context),
                ]) {
                  expect(
                    style.minimumSize?.resolve({})?.height,
                    greaterThanOrEqualTo(48),
                  );
                }

                return Scaffold(
                  body: Column(
                    children: [
                      PadaroAvailabilityBanner(
                        headline: 'Daily equipment rentals',
                        detail: 'Dec 6–8 · 3 days',
                        ctaLabel: 'Change dates',
                        onTapCta: () {},
                      ),
                      FilledButton(
                        style: PadaroButtonStyles.dangerFilled(context),
                        onPressed: () {},
                        child: const Text('Delete'),
                      ),
                      OutlinedButton(
                        style: PadaroButtonStyles.dangerOutlined(context),
                        onPressed: () {},
                        child: const Text('Decline'),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        );

        final ctaButton = tester.widget<FilledButton>(
          find.widgetWithText(FilledButton, 'Change dates'),
        );
        expect(
          ctaButton.style?.shape?.resolve({}),
          isNot(isA<StadiumBorder>()),
        );
        expect(
          tester
              .getSize(find.widgetWithText(FilledButton, 'Change dates'))
              .height,
          greaterThanOrEqualTo(48),
        );
        expect(
          tester.getSize(find.widgetWithText(FilledButton, 'Delete')).height,
          greaterThanOrEqualTo(48),
        );
        expect(
          tester.getSize(find.widgetWithText(OutlinedButton, 'Decline')).height,
          greaterThanOrEqualTo(48),
        );
      },
    );
  }

  testWidgets(
    'All clickable controls render at uniform PadaroControlHeight.standard (48dp) height',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: residentTheme(),
          home: Scaffold(
            body: SingleChildScrollView(
              child: Builder(
                builder: (context) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FilledButton(onPressed: () {}, child: const Text('Filled')),
                    OutlinedButton(
                      onPressed: () {},
                      child: const Text('Outlined'),
                    ),
                    ElevatedButton(
                      onPressed: () {},
                      child: const Text('Elevated'),
                    ),
                    TextButton(onPressed: () {}, child: const Text('Text')),
                    IconButton(onPressed: () {}, icon: const Icon(Icons.add)),
                    FilledButton(
                      style: PadaroButtonStyles.compactFilled(context),
                      onPressed: () {},
                      child: const Text('CompactFilled'),
                    ),
                    OutlinedButton(
                      style: PadaroButtonStyles.compactOutlined(context),
                      onPressed: () {},
                      child: const Text('CompactOutlined'),
                    ),
                    TextButton(
                      style: PadaroButtonStyles.compactText(context),
                      onPressed: () {},
                      child: const Text('CompactText'),
                    ),
                    FilledButton(
                      style: PadaroButtonStyles.dangerFilled(context),
                      onPressed: () {},
                      child: const Text('DangerFilled'),
                    ),
                    OutlinedButton(
                      style: PadaroButtonStyles.dangerOutlined(context),
                      onPressed: () {},
                      child: const Text('DangerOutlined'),
                    ),
                    TextButton(
                      style: PadaroButtonStyles.dangerText(context),
                      onPressed: () {},
                      child: const Text('DangerText'),
                    ),
                    PadaroFilterBar(
                      children: [
                        PadaroFilterChip(
                          key: const ValueKey('chip-plain'),
                          label: 'Today',
                          selected: false,
                          onTap: () {},
                        ),
                        PadaroFilterChip(
                          key: const ValueKey('chip-icon'),
                          label: 'Weekend',
                          icon: Icons.weekend_outlined,
                          selected: true,
                          onTap: () {},
                        ),
                        const PadaroFilterChip(
                          key: ValueKey('chip-category'),
                          label: 'All categories',
                          icon: Icons.category_outlined,
                          trailingIcon: Icons.keyboard_arrow_down_rounded,
                          selected: false,
                        ),
                        PadaroFilterChip(
                          key: const ValueKey('chip-clear'),
                          label: 'Near Malaybalay',
                          icon: Icons.location_on_outlined,
                          selected: true,
                          onTap: () {},
                          onClear: () {},
                        ),
                      ],
                    ),
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(value: 'a', label: Text('GCash')),
                        ButtonSegment(value: 'b', label: Text('Maya')),
                      ],
                      selected: const {'a'},
                      onSelectionChanged: (_) {},
                    ),
                    ChoiceChip(
                      label: const Text('10 km'),
                      selected: true,
                      onSelected: (_) {},
                    ),
                    FilterChip(
                      label: const Text('Equipment'),
                      selected: false,
                      onSelected: (_) {},
                    ),
                    ActionChip(
                      label: const Text('Quick reply'),
                      onPressed: () {},
                    ),
                    PadaroFloatingMapButton(onTap: () {}, label: 'Map'),
                    PadaroRoleModeSwitch(
                      mode: PadaroRoleMode.borrowing,
                      onChanged: (_) {},
                      compact: true,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      const expected = PadaroControlHeight.standard;

      for (final finder in [
        find.widgetWithText(FilledButton, 'Filled'),
        find.widgetWithText(OutlinedButton, 'Outlined'),
        find.widgetWithText(ElevatedButton, 'Elevated'),
        find.widgetWithText(TextButton, 'Text'),
        find.byType(IconButton),
        find.widgetWithText(FilledButton, 'CompactFilled'),
        find.widgetWithText(OutlinedButton, 'CompactOutlined'),
        find.widgetWithText(TextButton, 'CompactText'),
        find.widgetWithText(FilledButton, 'DangerFilled'),
        find.widgetWithText(OutlinedButton, 'DangerOutlined'),
        find.widgetWithText(TextButton, 'DangerText'),
        find.byType(SegmentedButton<String>),
        find.byType(ChoiceChip),
        find.byType(FilterChip),
        find.byType(ActionChip),
        find.byType(PadaroFloatingMapButton),
        find.byType(PadaroRoleModeSwitch),
      ]) {
        expect(
          tester.getSize(finder).height,
          closeTo(expected, 0.5),
          reason: 'Expected 48dp height for $finder',
        );
      }

      for (final chipKey in const [
        ValueKey('chip-plain'),
        ValueKey('chip-icon'),
        ValueKey('chip-category'),
        ValueKey('chip-clear'),
      ]) {
        final animatedContainer = find.descendant(
          of: find.byKey(chipKey),
          matching: find.byType(AnimatedContainer),
        );
        expect(
          tester.getSize(animatedContainer).height,
          closeTo(expected, 0.5),
          reason: 'Expected 48dp visible pill height for $chipKey',
        );
      }

      // Chips shrink-wrap horizontally and sit side-by-side in PadaroFilterBar.
      expect(
        tester.getSize(find.byKey(const ValueKey('chip-plain'))).width,
        lessThan(200),
      );
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('chip-plain'))).dy,
        tester.getTopLeft(find.byKey(const ValueKey('chip-icon'))).dy,
      );
      expect(
        tester.getSize(find.byType(PadaroRoleModeSwitch)).width,
        lessThan(260),
      );
    },
  );
}
