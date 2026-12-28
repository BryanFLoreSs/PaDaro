import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:padaro/padaro_floating_nav_bar.dart';
import 'package:padaro/resident_owner_listings.dart';
import 'package:padaro/resident_theme.dart';
import 'package:padaro/resident_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  testWidgets(
    'home opens on branded Explore with above-the-fold equipment, keeps 5-tab bar, preserves search state, and opens Listings in 1 tap',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(412, 915);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      var requestFetches = 0;

      final client = (await tester.runAsync(
        () async => SupabaseClient(
          'https://padaro.example.invalid',
          'sb_publishable_test',
          httpClient: MockClient((request) async {
            final Object body = switch (request.url.path) {
              '/rest/v1/user_accounts' => {'user_id': 42},
              '/rest/v1/rpc/search_equipment_listings' => [
                {
                  'listing_id': 10,
                  'item_name': 'Kubota Hand Tractor',
                  'description': 'Diesel hand tractor',
                  'rental_rate': null,
                  'rate_unit': null,
                },
              ],
              '/rest/v1/equipment_requests' => () {
                requestFetches++;
                return <Map<String, dynamic>>[];
              }(),
              '/rest/v1/equipment_listings' => [
                {
                  'listing_id': 15,
                  'category_id': null,
                  'item_name': 'My own water pump',
                  'description': '3-inch irrigation pump',
                  'offer_type': 'borrow',
                  'listing_status': 'active',
                  'rental_rate': null,
                  'rate_unit': null,
                },
              ],
              '/rest/v1/rpc/my_listing_review_statuses' => [
                {'listing_id': 15, 'review_outcome': 'approved', 'notes': null},
              ],
              _ => [],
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

      await tester.pumpWidget(
        MaterialApp(
          home: ResidentOwnerListings(
            client: client,
            userId: '853831b0-1580-4efe-bd04-c8c43171c930',
            signingOut: false,
            onSignOut: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Lands on Explore with branded header and 5-tab bar, with equipment visible above the fold.
      expect(find.text('PaDaro'), findsOneWidget);
      expect(find.text('Equipment rentals'), findsOneWidget);
      expect(find.text('Search equipment'), findsOneWidget);
      expect(find.text('Kubota Hand Tractor'), findsOneWidget);
      expect(find.text('My own water pump'), findsNothing);
      // Requests and Inbox load lazily on first visit instead of eager-loading on startup.
      expect(requestFetches, 0);

      // Listings scroll view extends underneath the floating menu bar, and the
      // first equipment card starts above the bottom nav bar without scrolling.
      final navRect = tester.getRect(find.byType(PadaroFloatingNavBar));
      final exploreScrollRect = tester.getRect(find.byType(CustomScrollView));
      final firstItemRect = tester.getRect(find.text('Kubota Hand Tractor'));
      expect(firstItemRect.top, lessThan(navRect.top));
      expect(exploreScrollRect.bottom, greaterThan(navRect.top));
      expect(
        find.descendant(
          of: find.byType(PadaroFloatingNavBar),
          matching: find.byType(BackdropFilter),
        ),
        findsNothing,
      );

      // Explore has no navigation/creation ActionChips disguised as filters
      // and no List equipment FAB overlapping the bottom bar.
      expect(find.widgetWithText(ActionChip, 'My listings'), findsNothing);
      expect(find.widgetWithText(ActionChip, 'List equipment'), findsNothing);
      expect(find.widgetWithText(ActionChip, 'Farm jobs'), findsNothing);
      expect(find.widgetWithText(ActionChip, 'Post a job'), findsNothing);
      expect(
        find.widgetWithText(FloatingActionButton, 'List equipment'),
        findsNothing,
      );

      // Type a search query in Explore before switching tabs.
      await tester.enterText(find.byType(TextField), 'tractor');
      await tester.pump();

      // Switch to Activity tab: bottom bar stays visible with 5 permanent tabs.
      await tester.tap(
        find.descendant(
          of: find.byType(PadaroFloatingNavBar),
          matching: find.text('Activity'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(PadaroFloatingNavBar), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(PadaroFloatingNavBar),
          matching: find.text('Explore'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(PadaroFloatingNavBar),
          matching: find.text('Jobs'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(PadaroFloatingNavBar),
          matching: find.text('Listings'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(PadaroFloatingNavBar),
          matching: find.text('Profile'),
        ),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel(RegExp(r'^My requests')), findsOneWidget);
      expect(requestFetches, 1);

      // Switch to Owner inbox inside Activity.
      await tester.tap(find.bySemanticsLabel(RegExp(r'^Owner inbox')));
      await tester.pumpAndSettle();
      expect(find.byType(PadaroFloatingNavBar), findsOneWidget);
      expect(requestFetches, 2);

      // Open Listings directly in 1 tap from the bottom bar (no BackButton).
      await tester.tap(
        find.descendant(
          of: find.byType(PadaroFloatingNavBar),
          matching: find.text('Listings'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(PadaroFloatingNavBar), findsOneWidget);
      expect(find.byType(BackButton), findsNothing);
      expect(find.text('What do you need today?'), findsNothing);
      expect(find.text('Live now'), findsOneWidget);
      expect(find.text('In review'), findsOneWidget);
      expect(find.text('Hidden'), findsOneWidget);
      expect(find.text('My own water pump'), findsOneWidget);

      // Switch back to Explore: typed search text is preserved.
      await tester.tap(
        find.descendant(
          of: find.byType(PadaroFloatingNavBar),
          matching: find.text('Explore'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('tractor'), findsOneWidget);

      // Switching back to Activity auto-refreshes.
      await tester.tap(
        find.descendant(
          of: find.byType(PadaroFloatingNavBar),
          matching: find.text('Activity'),
        ),
      );
      await tester.pumpAndSettle();
      expect(requestFetches, 3);
    },
  );

  testWidgets(
    'home Explore hero stays compact with farming art and handles 1.5x text scale and subtitleAction without overflow',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(412, 915);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      final searchController = TextEditingController();
      addTearDown(searchController.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: residentTheme(),
          home: Scaffold(
            body: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: PadaroExploreHero(
                    title: 'Good morning',
                    subtitle: 'Equipment, machinery & vehicles',
                    backgroundArtAsset: 'assets/art/home_farming_hero.png',
                    searchBar: PadaroFloatingSearchBar(
                      controller: searchController,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final heroRect = tester.getRect(find.byType(PadaroExploreHero));
      expect(heroRect.height, lessThan(320));
      expect(
        find.descendant(
          of: find.byType(PadaroExploreHero),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Image &&
                widget.image is AssetImage &&
                (widget.image as AssetImage).assetName ==
                    'assets/art/home_farming_hero.png',
          ),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      // Verify 360x800 at 1.5x text scale with subtitleAction (LayoutBuilder)
      // does not overflow or throw intrinsic dimension exceptions.
      tester.view.physicalSize = const Size(360, 800);
      await tester.pumpWidget(
        MaterialApp(
          theme: residentTheme(),
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(360, 800),
              textScaler: TextScaler.linear(1.5),
            ),
            child: Scaffold(
              body: CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: PadaroExploreHero(
                      title: 'Good morning',
                      subtitle: 'Equipment, machinery & vehicles',
                      backgroundArtAsset: 'assets/art/home_farming_hero.png',
                      subtitleAction: OutlinedButton(
                        onPressed: () {},
                        child: const Text('Action'),
                      ),
                      searchBar: PadaroFloatingSearchBar(
                        controller: searchController,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'PadaroExploreHero switches to darkBackgroundArtAsset in dark theme',
    (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final searchController = TextEditingController();
      addTearDown(searchController.dispose);

      Widget buildHero(ThemeData theme) => MaterialApp(
        theme: theme,
        home: Scaffold(
          body: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: PadaroExploreHero(
                  title: 'Good evening',
                  subtitle: 'Equipment, machinery & vehicles',
                  backgroundArtAsset: 'assets/art/home_farming_hero.png',
                  darkBackgroundArtAsset:
                      'assets/art/home_farming_hero_dark.png',
                  heightFraction: 0.5,
                  searchBar: PadaroFloatingSearchBar(
                    controller: searchController,
                  ),
                ),
              ),
            ],
          ),
        ),
      );

      await tester.pumpWidget(buildHero(residentTheme()));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(PadaroExploreHero),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Image &&
                widget.image is AssetImage &&
                (widget.image as AssetImage).assetName ==
                    'assets/art/home_farming_hero.png',
          ),
        ),
        findsOneWidget,
      );

      await tester.pumpWidget(buildHero(residentDarkTheme()));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(PadaroExploreHero),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Image &&
                widget.image is AssetImage &&
                (widget.image as AssetImage).assetName ==
                    'assets/art/home_farming_hero_dark.png',
          ),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Explore displays open Farm Jobs for quick access, opens job detail sheet, and navigates to Jobs tab via See all',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 800);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      final client = (await tester.runAsync(
        () async => SupabaseClient(
          'https://padaro.example.invalid',
          'sb_publishable_test',
          httpClient: MockClient((request) async {
            final Object body = switch (request.url.path) {
              '/rest/v1/user_accounts' => {
                'user_id': 42,
                'verification_status': 'verified',
              },
              '/rest/v1/rpc/search_equipment_listings' =>
                <Map<String, dynamic>>[],
              '/rest/v1/rpc/browse_farm_jobs' => [
                {
                  'job_id': 91,
                  'poster_id': 77,
                  'poster_name': 'Mang Kanor',
                  'title': 'Corn harvesting crew',
                  'description': 'Need 3 helpers for morning corn harvest.',
                  'task_type': 'harvesting',
                  'crop_type': 'Corn',
                  'location_text': 'Purok 4, Barangay 10',
                  'work_start_date': '2026-12-28',
                  'work_end_date': '2026-12-29',
                  'workers_needed': 4,
                  'pay_rate': 500,
                  'pay_unit': 'day',
                  'job_status': 'open',
                  'accepted_count': 1,
                  'applicant_count': 1,
                  'is_mine': false,
                },
              ],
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

      await tester.pumpWidget(
        MaterialApp(
          theme: residentTheme(),
          home: ResidentOwnerListings(
            client: client,
            userId: '853831b0-1580-4efe-bd04-c8c43171c930',
            verificationStatus: 'verified',
            signingOut: false,
            onSignOut: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Even when no equipment is available, Farm Jobs are shown below for quick access.
      expect(find.text('Nothing available'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Farm jobs near you'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      expect(find.text('Farm jobs near you'), findsOneWidget);
      expect(find.text('Corn harvesting crew'), findsOneWidget);
      expect(find.text('₱500/day'), findsOneWidget);
      expect(find.text('See all'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Tapping the card opens FarmJobDetailSheet.
      await tester.tap(find.text('Corn harvesting crew'));
      await tester.pumpAndSettle();
      expect(
        find.text('Need 3 helpers for morning corn harvest.'),
        findsOneWidget,
      );
      expect(find.text('Apply for this job'), findsOneWidget);

      // Dismiss sheet, then tap "See all" to switch to the Farm Jobs tab.
      Navigator.of(tester.element(find.text('Apply for this job'))).pop();
      await tester.pumpAndSettle();

      await tester.tap(find.text('See all'));
      await tester.pumpAndSettle();
      expect(find.text('Farm Jobs'), findsOneWidget);
      expect(find.text('Find work'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
