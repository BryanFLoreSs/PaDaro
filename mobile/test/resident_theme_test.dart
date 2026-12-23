import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:padaro/padaro_floating_nav_bar.dart';
import 'package:padaro/padaro_splash.dart';
import 'package:padaro/padaro_theme_reveal.dart';
import 'package:padaro/main.dart';
import 'package:padaro/resident_theme.dart';
import 'package:padaro/resident_ui.dart';

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  test('status colors cover every tone and meet AA contrast', () {
    for (final status in [PadaroStatusColors.light, PadaroStatusColors.dark]) {
      for (final tone in PadaroTone.values) {
        final ratio = _contrast(
          status.foreground[tone]!,
          status.background[tone]!,
        );
        expect(ratio, greaterThanOrEqualTo(4.5), reason: '$tone is $ratio');
      }
    }
  });

  test('body text meets AA contrast in light and dark themes', () {
    for (final theme in [residentTheme(), residentDarkTheme()]) {
      final colors = theme.colorScheme;
      expect(
        _contrast(colors.onSurface, theme.scaffoldBackgroundColor),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrast(colors.onSurfaceVariant, colors.surface),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrast(colors.onPrimary, colors.primary),
        greaterThanOrEqualTo(4.5),
      );
    }
  });

  testWidgets('the sign-in screen renders in dark mode', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(const PadaroApp());

    final context = tester.element(find.text('Enter sample preview'));
    expect(Theme.of(context).brightness, Brightness.dark);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a status chip shows an icon, not only color', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: residentTheme(),
        home: const Scaffold(
          body: PadaroStatusChip(label: 'Overdue', tone: PadaroTone.danger),
        ),
      ),
    );

    expect(find.text('Overdue'), findsOneWidget);
    expect(find.byIcon(Icons.error_outline), findsOneWidget);
  });

  test('PadaroMotion durations stay at or below 300ms', () {
    expect(PadaroMotion.quick.inMilliseconds, lessThanOrEqualTo(300));
    expect(PadaroMotion.medium.inMilliseconds, lessThanOrEqualTo(300));
    expect(PadaroMotion.slow.inMilliseconds, lessThanOrEqualTo(300));
  });

  testWidgets('PadaroPressScale respects reduced motion', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: residentTheme(),
        home: const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: Scaffold(
            body: Center(
              child: PadaroPressScale(child: SizedBox(width: 80, height: 48)),
            ),
          ),
        ),
      ),
    );

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(PadaroPressScale)),
    );
    await tester.pump();
    final scaled = tester.widget<AnimatedScale>(find.byType(AnimatedScale));
    expect(scaled.scale, 1.0);
    expect(scaled.duration, Duration.zero);
    await gesture.up();
  });

  testWidgets('PadaroFloatingNavBar switches tabs and renders badges', (
    tester,
  ) async {
    var selected = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: residentDarkTheme(),
        home: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            body: Center(child: Text('Tab $selected')),
            bottomNavigationBar: PadaroFloatingNavBar(
              selectedIndex: selected,
              onDestinationSelected: (i) => setState(() => selected = i),
              destinations: const [
                PadaroNavDestination(
                  icon: Icons.explore_outlined,
                  selectedIcon: Icons.explore_rounded,
                  label: 'Explore',
                ),
                PadaroNavDestination(
                  icon: Icons.receipt_long_outlined,
                  selectedIcon: Icons.receipt_long_rounded,
                  label: 'Requests',
                  badgeCount: 3,
                ),
                PadaroNavDestination(
                  icon: Icons.person_outline_rounded,
                  selectedIcon: Icons.person_rounded,
                  label: 'Profile',
                ),
              ],
            ),
          ),
        ),
      ),
    );

    expect(find.text('Tab 0'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);

    await tester.tap(find.text('Requests'));
    await tester.pumpAndSettle();
    expect(find.text('Tab 1'), findsOneWidget);

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Tab 2'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('PadaroThemeToggleButton switches light and dark themes', (
    tester,
  ) async {
    final previous = padaroThemeMode.value;
    addTearDown(() => padaroThemeMode.value = previous);
    padaroThemeMode.value = ThemeMode.light;

    await tester.pumpWidget(
      PadaroThemeRevealHost(
        child: ValueListenableBuilder<ThemeMode>(
          valueListenable: padaroThemeMode,
          builder: (context, mode, _) => MaterialApp(
            themeMode: mode,
            theme: residentTheme(),
            darkTheme: residentDarkTheme(),
            home: const Scaffold(
              body: Center(child: PadaroThemeToggleButton()),
            ),
          ),
        ),
      ),
    );

    expect(padaroThemeMode.value, ThemeMode.light);
    await tester.tap(find.byType(PadaroThemeToggleButton));
    await tester.pumpAndSettle();
    expect(padaroThemeMode.value, ThemeMode.dark);

    await tester.tap(find.byType(PadaroThemeToggleButton));
    await tester.pumpAndSettle();
    expect(padaroThemeMode.value, ThemeMode.light);
    expect(tester.takeException(), isNull);
  });

  testWidgets('PadaroSplashOverlay completes and reveals child', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: residentDarkTheme(),
        home: const PadaroSplashOverlay(
          child: Scaffold(body: Center(child: Text('Ready'))),
        ),
      ),
    );

    expect(find.text('PaDaro'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 2));
    expect(find.text('Ready'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('PadaroPullCordSwitch toggles theme when pulled down or tapped', (
    tester,
  ) async {
    final previous = padaroThemeMode.value;
    addTearDown(() => padaroThemeMode.value = previous);
    padaroThemeMode.value = ThemeMode.light;

    await tester.pumpWidget(
      PadaroThemeRevealHost(
        child: ValueListenableBuilder<ThemeMode>(
          valueListenable: padaroThemeMode,
          builder: (context, mode, _) => MaterialApp(
            themeMode: mode,
            theme: residentTheme(),
            darkTheme: residentDarkTheme(),
            home: const Scaffold(
              body: Stack(
                children: [
                  Positioned(top: 0, right: 16, child: PadaroPullCordSwitch()),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    expect(padaroThemeMode.value, ThemeMode.light);

    // Drag the pull cord downward past the trigger threshold.
    await tester.drag(find.byType(PadaroPullCordSwitch), const Offset(0, 64));
    await tester.pumpAndSettle();
    expect(padaroThemeMode.value, ThemeMode.dark);

    // Tapping also toggles cleanly back to light mode.
    await tester.tap(find.byType(PadaroPullCordSwitch));
    await tester.pumpAndSettle();
    expect(padaroThemeMode.value, ThemeMode.light);
    expect(tester.takeException(), isNull);
  });

  test(
    'typography uses unified Inter/PlusJakartaSans pairing and >=12px floor',
    () {
      for (final theme in [residentTheme(), residentDarkTheme()]) {
        final textTheme = theme.textTheme;
        final displayStyles = [
          textTheme.displaySmall,
          textTheme.headlineMedium,
          textTheme.headlineSmall,
          textTheme.titleLarge,
        ];
        final bodyStyles = [
          textTheme.titleMedium,
          textTheme.titleSmall,
          textTheme.bodyLarge,
          textTheme.bodyMedium,
          textTheme.bodySmall,
          textTheme.labelLarge,
          textTheme.labelMedium,
          textTheme.labelSmall,
        ];
        for (final style in displayStyles) {
          expect(style?.fontFamily, padaroDisplayFontFamily);
          expect(style?.fontFamilyFallback, contains(padaroBodyFontFamily));
          expect(style?.fontSize, greaterThanOrEqualTo(12.0));
        }
        for (final style in bodyStyles) {
          expect(style?.fontFamily, padaroBodyFontFamily);
          expect(style?.fontFamilyFallback, contains(padaroBodyFontFamily));
          expect(style?.fontSize, greaterThanOrEqualTo(12.0));
        }
        final numeric = PadaroTextStyles.numeric(textTheme.bodyMedium);
        expect(
          numeric.fontFeatures,
          contains(const FontFeature.tabularFigures()),
        );
      }
    },
  );

  for (final scale in [1.5, 2.0]) {
    testWidgets(
      'PadaroFloatingNavBar scales cleanly at ${scale}x without TextScaler.noScaling',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(360, 800);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(
          MaterialApp(
            theme: residentTheme(),
            home: MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(scale)),
              child: Scaffold(
                body: const SizedBox.expand(),
                bottomNavigationBar: PadaroFloatingNavBar(
                  selectedIndex: 0,
                  onDestinationSelected: (_) {},
                  destinations: const [
                    PadaroNavDestination(
                      icon: Icons.explore_outlined,
                      selectedIcon: Icons.explore,
                      label: 'Explore',
                    ),
                    PadaroNavDestination(
                      icon: Icons.work_outline,
                      selectedIcon: Icons.work,
                      label: 'Farm Jobs',
                    ),
                    PadaroNavDestination(
                      icon: Icons.receipt_long_outlined,
                      selectedIcon: Icons.receipt_long,
                      label: 'My requests',
                      badgeCount: 2,
                    ),
                    PadaroNavDestination(
                      icon: Icons.handyman_outlined,
                      selectedIcon: Icons.handyman,
                      label: 'Owner',
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        for (final widget in tester.widgetList<Text>(find.byType(Text))) {
          expect(widget.textScaler, isNot(TextScaler.noScaling));
        }
        expect(tester.takeException(), isNull);
      },
    );
  }
}
