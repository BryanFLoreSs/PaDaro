import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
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
                      title: 'Tools near you',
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

      final heroTitle = tester.widget<Text>(find.text('Tools near you'));
      expect(heroTitle.textAlign, TextAlign.start);
      expect(find.text('Dec 6–8 · 3 days'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
