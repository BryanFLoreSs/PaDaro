import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:padaro/padaro_floating_nav_bar.dart';
import 'package:padaro/resident_owner_listings.dart';
import 'package:padaro/resident_profile.dart';
import 'package:padaro/resident_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Future<SupabaseClient> _createMockClient(WidgetTester tester) async {
  final client = (await tester.runAsync(
    () async => SupabaseClient(
      'https://padaro.example.invalid',
      'sb_publishable_test',
      httpClient: MockClient((request) async {
        final Object body = switch (request.url.path) {
          '/rest/v1/user_accounts' => {'user_id': 42, 'full_name': 'Juan'},
          '/rest/v1/equipment_categories' => [
            {'category_id': 1, 'category_name': 'Farm machinery'},
          ],
          '/rest/v1/rpc/search_equipment_listings' => [
            {
              'listing_id': 10,
              'item_name': 'Kubota Hand Tractor',
              'description': 'Diesel hand tractor',
              'rental_rate': null,
              'rate_unit': null,
            },
          ],
          '/rest/v1/equipment_requests' => <Map<String, dynamic>>[],
          '/rest/v1/equipment_listings' => <Map<String, dynamic>>[],
          '/rest/v1/rpc/my_listing_review_statuses' => <Map<String, dynamic>>[],
          '/rest/v1/rpc/get_borrower_rating_summary' =>
            <Map<String, dynamic>>[],
          '/rest/v1/rpc/get_my_wallet_summary' => <Map<String, dynamic>>[],
          _ => <Map<String, dynamic>>[],
        };
        return http.Response(
          jsonEncode(body),
          200,
          headers: {'content-type': 'application/json'},
          request: request,
        );
      }),
    ),
  ))!;
  addTearDown(() => tester.runAsync(client.dispose));
  return client;
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
    'auto-shows tour once per user, supports Next/Back/Get started, and shows for a different user',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(490, 915);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      final client = await _createMockClient(tester);
      const userA = 'user-a-1111';
      const userB = 'user-b-2222';

      await tester.pumpWidget(
        MaterialApp(
          theme: residentTheme(),
          home: ResidentOwnerListings(
            client: client,
            userId: userA,
            signingOut: false,
            onSignOut: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Step 1
      expect(find.text('Search & pick your dates'), findsOneWidget);
      expect(find.text('Step 1 of 3'), findsOneWidget);
      expect(find.text('Back'), findsNothing);

      // Advance to Step 2
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('Filter rentals & dates'), findsOneWidget);
      expect(find.text('Step 2 of 3'), findsOneWidget);

      // Go back to Step 1
      await tester.tap(find.text('Back'));
      await tester.pumpAndSettle();
      expect(find.text('Search & pick your dates'), findsOneWidget);
      expect(find.text('Step 1 of 3'), findsOneWidget);

      // Step 2 -> 3 -> Get started
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('Navigate all of PaDaro'), findsOneWidget);
      expect(find.text('Step 3 of 3'), findsOneWidget);

      await tester.tap(find.text('Get started'));
      await tester.pumpAndSettle();
      expect(find.text('Navigate all of PaDaro'), findsNothing);

      // Remount with same userId: tour should NOT auto-show
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await tester.pumpWidget(
        MaterialApp(
          theme: residentTheme(),
          home: ResidentOwnerListings(
            client: client,
            userId: userA,
            signingOut: false,
            onSignOut: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Search & pick your dates'), findsNothing);

      // Remount with different userId: tour SHOULD auto-show
      await tester.pumpWidget(
        MaterialApp(
          theme: residentTheme(),
          home: ResidentOwnerListings(
            client: client,
            userId: userB,
            signingOut: false,
            onSignOut: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Search & pick your dates'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('tapping Skip dismisses the tour and persists completion', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(412, 915);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    final client = await _createMockClient(tester);
    const userId = 'user-skip-3333';

    await tester.pumpWidget(
      MaterialApp(
        theme: residentTheme(),
        home: ResidentOwnerListings(
          client: client,
          userId: userId,
          signingOut: false,
          onSignOut: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Search & pick your dates'), findsOneWidget);
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect(find.text('Search & pick your dates'), findsNothing);

    // Remount same user: tour remains dismissed
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await tester.pumpWidget(
      MaterialApp(
        theme: residentTheme(),
        home: ResidentOwnerListings(
          client: client,
          userId: userId,
          signingOut: false,
          onSignOut: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Search & pick your dates'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Explore header ? button replays the tour after completion', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(412, 915);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    final client = await _createMockClient(tester);
    const userId = 'user-replay-explore-4444';

    await tester.pumpWidget(
      MaterialApp(
        theme: residentTheme(),
        home: ResidentOwnerListings(
          client: client,
          userId: userId,
          signingOut: false,
          onSignOut: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Dismiss initial tour
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect(find.text('Search & pick your dates'), findsNothing);

    // Replay from Explore ? button
    await tester.tap(find.byTooltip('App guide'));
    await tester.pumpAndSettle();
    expect(find.text('Search & pick your dates'), findsOneWidget);
    expect(find.text('Step 1 of 3'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Profile "App guide & quick tour" switches back to Explore and replays the tour',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(490, 915);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      final client = await _createMockClient(tester);
      const userId = 'user-replay-profile-5555';

      await tester.pumpWidget(
        MaterialApp(
          theme: residentTheme(),
          home: ResidentOwnerListings(
            client: client,
            userId: userId,
            signingOut: false,
            onSignOut: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Dismiss initial tour
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();

      // Navigate to Profile tab
      await tester.tap(
        find.descendant(
          of: find.byType(PadaroFloatingNavBar),
          matching: find.text('Profile'),
        ),
      );
      await tester.pumpAndSettle();

      // Dismiss Profile's first-visit tour before scrolling to the tile
      expect(find.text('Your profile & trust status'), findsOneWidget);
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();
      expect(find.text('Your profile & trust status'), findsNothing);

      // Scroll to and tap "App guide & quick tour" (clear floating nav bar)
      final profileScrollable = find
          .descendant(
            of: find.byType(ResidentProfileTab),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.text('App guide & quick tour'),
        250,
        scrollable: profileScrollable,
      );
      await tester.drag(profileScrollable, const Offset(0, -160));
      await tester.pumpAndSettle();
      await tester.tap(find.text('App guide & quick tour'));
      await tester.pumpAndSettle();

      expect(find.text('Search & pick your dates'), findsOneWidget);
      expect(find.text('Step 1 of 3'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'tour renders cleanly on 360x800, dark mode, 1.35x text scale, reduced motion, and passes a11y guidelines',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 800);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      final handle = tester.ensureSemantics();
      try {
        final client = await _createMockClient(tester);
        const userId = 'user-a11y-6666';

        await tester.pumpWidget(
          MaterialApp(
            theme: residentDarkTheme(),
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(360, 800),
                textScaler: TextScaler.linear(1.35),
                disableAnimations: true,
              ),
              child: ResidentOwnerListings(
                client: client,
                userId: userId,
                signingOut: false,
                onSignOut: () {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Search & pick your dates'), findsOneWidget);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));

        // Step through all 3 steps on narrow dark mode + 1.35x text scale
        await tester.tap(find.text('Next'));
        await tester.pumpAndSettle();
        expect(find.text('Filter rentals & dates'), findsOneWidget);

        await tester.tap(find.text('Next'));
        await tester.pumpAndSettle();
        expect(find.text('Navigate all of PaDaro'), findsOneWidget);

        await tester.tap(find.text('Get started'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      } finally {
        handle.dispose();
      }
    },
  );

  testWidgets(
    'every page auto-shows its own tour once, persists completion, and replays via App guide button',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(412, 915);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      final client = await _createMockClient(tester);
      const userId = 'user-all-pages-7777';

      await tester.pumpWidget(
        MaterialApp(
          theme: residentTheme(),
          home: ResidentOwnerListings(
            client: client,
            userId: userId,
            signingOut: false,
            onSignOut: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Dismiss Explore tour
      expect(find.text('Search & pick your dates'), findsOneWidget);
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();

      // 1. Jobs tab: auto-shows 3-step tour, step through with Next / Got it
      await tester.tap(
        find.descendant(
          of: find.byType(PadaroFloatingNavBar),
          matching: find.text('Jobs'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Switch between work & hiring'), findsOneWidget);
      expect(find.text('Step 1 of 3'), findsOneWidget);

      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('Search by crop or barangay'), findsOneWidget);
      expect(find.text('Step 2 of 3'), findsOneWidget);

      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('Filter by task & pay'), findsOneWidget);
      expect(find.text('Step 3 of 3'), findsOneWidget);

      await tester.tap(find.text('Got it'));
      await tester.pumpAndSettle();
      expect(find.text('Filter by task & pay'), findsNothing);

      // Replay Jobs tour via App guide (?) button
      await tester.tap(find.byTooltip('App guide'));
      await tester.pumpAndSettle();
      expect(find.text('Switch between work & hiring'), findsOneWidget);
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();

      // 2. Listings tab: auto-shows 2-step tour, finish with Got it, replay via ?
      await tester.tap(
        find.descendant(
          of: find.byType(PadaroFloatingNavBar),
          matching: find.text('Listings'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('List your equipment'), findsOneWidget);
      expect(find.text('Step 1 of 2'), findsOneWidget);

      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('Track review & availability'), findsOneWidget);
      expect(find.text('Step 2 of 2'), findsOneWidget);

      await tester.tap(find.text('Got it'));
      await tester.pumpAndSettle();
      expect(find.text('Track review & availability'), findsNothing);

      await tester.tap(find.byTooltip('App guide'));
      await tester.pumpAndSettle();
      expect(find.text('List your equipment'), findsOneWidget);
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();

      // 3. Activity tab: auto-shows 2-step tour, toggles My requests / Owner inbox cleanly
      await tester.tap(
        find.descendant(
          of: find.byType(PadaroFloatingNavBar),
          matching: find.text('Activity'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Switch between renter & owner'), findsOneWidget);
      expect(find.text('Step 1 of 2'), findsOneWidget);

      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('Track handovers & deadlines'), findsOneWidget);
      expect(find.text('Step 2 of 2'), findsOneWidget);

      await tester.tap(find.text('Got it'));
      await tester.pumpAndSettle();
      expect(find.text('Track handovers & deadlines'), findsNothing);

      // Switching between My requests and Owner inbox should not re-show or throw
      await tester.tap(find.textContaining('Owner inbox'));
      await tester.pumpAndSettle();
      expect(find.text('Switch between renter & owner'), findsNothing);

      // Replay Activity tour from Owner inbox via App guide (?) button
      await tester.tap(find.byTooltip('App guide'));
      await tester.pumpAndSettle();
      expect(find.text('Switch between renter & owner'), findsOneWidget);
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();

      // 4. Profile tab: auto-shows 3-step tour, step through, replay via ?
      await tester.tap(
        find.descendant(
          of: find.byType(PadaroFloatingNavBar),
          matching: find.text('Profile'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Your profile & trust status'), findsOneWidget);
      expect(find.text('Step 1 of 3'), findsOneWidget);

      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('Quick activity counts'), findsOneWidget);
      expect(find.text('Step 2 of 3'), findsOneWidget);

      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('Wallet & PaDaro rewards'), findsOneWidget);
      expect(find.text('Step 3 of 3'), findsOneWidget);

      await tester.tap(find.text('Got it'));
      await tester.pumpAndSettle();
      expect(find.text('Wallet & PaDaro rewards'), findsNothing);

      // Returning to previously completed tabs should not re-show tours
      await tester.tap(
        find.descendant(
          of: find.byType(PadaroFloatingNavBar),
          matching: find.text('Jobs'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Switch between work & hiring'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'all pages render App guide button and tour cleanly on 360x800 narrow viewport',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 800);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      final client = await _createMockClient(tester);
      const userId = 'user-narrow-8888';

      await tester.pumpWidget(
        MaterialApp(
          theme: residentTheme(),
          home: ResidentOwnerListings(
            client: client,
            userId: userId,
            signingOut: false,
            onSignOut: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();

      for (final tab in ['Jobs', 'Listings', 'Activity', 'Profile']) {
        await tester.tap(
          find.descendant(
            of: find.byType(PadaroFloatingNavBar),
            matching: find.text(tab),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Skip'), findsOneWidget, reason: 'on tab $tab');
        await tester.tap(find.text('Skip'));
        await tester.pumpAndSettle();
        expect(
          find.byTooltip('App guide'),
          findsOneWidget,
          reason: 'on tab $tab',
        );
        expect(tester.takeException(), isNull, reason: 'on tab $tab');
      }
    },
  );
}
