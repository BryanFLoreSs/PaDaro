import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:padaro/nearby_equipment_map.dart';
import 'package:padaro/pickup_map.dart';
import 'package:padaro/resident_app_bar.dart';
import 'package:padaro/resident_borrowing.dart';
import 'package:padaro/resident_theme.dart';
import 'package:padaro/resident_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    padaroNearbyLocation.value = null;
  });

  tearDown(() {
    padaroNearbyLocation.value = null;
  });

  test('distanceMetersBetween and formatNearbyDistance work accurately', () {
    const malaybalay = PickupCoordinates(lat: 8.1575, lng: 125.1278);
    const valencia = PickupCoordinates(lat: 7.9064, lng: 125.0942);

    expect(distanceMetersBetween(malaybalay, malaybalay), closeTo(0, 0.001));
    final meters = distanceMetersBetween(malaybalay, valencia);
    expect(meters, greaterThan(26000));
    expect(meters, lessThan(30000));

    expect(formatNearbyDistance(450), '450 m');
    expect(formatNearbyDistance(1540), '1.5 km');
    expect(formatNearbyDistance(14200), '14 km');
  });

  test('extractCityLabel returns only the city/municipality segment', () {
    expect(
      extractCityLabel('Fortich Street, Barangay 1, Malaybalay'),
      'Malaybalay',
    );
    expect(extractCityLabel('Malaybalay'), 'Malaybalay');
    expect(extractCityLabel('  ,  '), isNull);
    expect(extractCityLabel(''), isNull);
    expect(extractCityLabel(null), isNull);
  });

  test('saveNearbyLocation, loadNearbyLocation, and clearNearbyLocation round-trip', () async {
    SharedPreferences.setMockInitialValues({});
    expect(await loadNearbyLocation(), isNull);

    const selection = NearbyLocationSelection(
      coordinates: PickupCoordinates(lat: 8.1568, lng: 125.1255),
      label: 'Brgy. Sumpong, Malaybalay',
      radiusKm: 5,
    );
    await saveNearbyLocation(selection);

    final loaded = await loadNearbyLocation();
    expect(loaded, isNotNull);
    expect(loaded!.coordinates, selection.coordinates);
    expect(loaded.label, 'Brgy. Sumpong, Malaybalay');
    expect(loaded.radiusKm, 5);

    await clearNearbyLocation();
    expect(await loadNearbyLocation(), isNull);
  });

  test(
    'filterAndSortNearbyItems sorts nearest-first and filters by radius',
    () {
      const ref = PickupCoordinates(lat: 8.1575, lng: 125.1278);
      final items = [
        const NearbyEquipmentItem(
          id: 1,
          title: 'Valencia Harvester',
          priceLabel: '₱6,500',
          coordinates: PickupCoordinates(lat: 7.9112, lng: 125.0914),
        ),
        const NearbyEquipmentItem(
          id: 2,
          title: 'Sumpong Tractor',
          priceLabel: '₱3,500',
          coordinates: PickupCoordinates(lat: 8.1568, lng: 125.1255),
        ),
        const NearbyEquipmentItem(
          id: 3,
          title: 'Casisang Hand Tractor',
          priceLabel: '₱1,200',
          coordinates: PickupCoordinates(lat: 8.1449, lng: 125.1346),
        ),
      ];

      final allSorted = filterAndSortNearbyItems(items, reference: ref);
      expect(allSorted.map((e) => e.id), [2, 3, 1]);
      expect(allSorted.first.distanceMeters, lessThan(500));

      final within5Km = filterAndSortNearbyItems(
        items,
        reference: ref,
        radiusKm: 5,
      );
      expect(within5Km.map((e) => e.id), [2, 3]);
    },
  );

  testWidgets(
    'EquipmentPhotoMapPin renders photo, price pill, and handles tap',
    (tester) async {
      var tapped = false;
      const item = NearbyEquipmentItem(
        id: 1,
        title: 'Kubota Tractor',
        priceLabel: '₱3,500',
        coordinates: PickupCoordinates(lat: 8.1568, lng: 125.1255),
        photoAsset: 'assets/equipment/kubota_tractor.jpg',
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: residentTheme(),
          home: Scaffold(
            body: Center(
              child: EquipmentPhotoMapPin(
                item: item,
                selected: true,
                onTap: () => tapped = true,
              ),
            ),
          ),
        ),
      );

      expect(find.text('₱3,500'), findsOneWidget);
      expect(find.byType(Image), findsOneWidget);
      await tester.tap(find.byType(EquipmentPhotoMapPin));
      expect(tapped, isTrue);
    },
  );

  testWidgets(
    'NearbyEquipmentMapScreen displays photo pins, radius filter, and invokes onSelectItem',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      NearbyEquipmentItem? selected;

      final items = [
        const NearbyEquipmentItem(
          id: 1,
          title: 'Sumpong Tractor',
          priceLabel: '₱3,500',
          pickupLocation: 'Brgy. Sumpong',
          coordinates: PickupCoordinates(lat: 8.1568, lng: 125.1255),
          photoAsset: 'assets/equipment/kubota_tractor.jpg',
        ),
        const NearbyEquipmentItem(
          id: 2,
          title: 'Valencia Harvester',
          priceLabel: '₱6,500',
          pickupLocation: 'Valencia City',
          coordinates: PickupCoordinates(lat: 7.9112, lng: 125.0914),
          photoAsset: 'assets/equipment/combine_harvester.jpg',
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          theme: residentTheme(),
          home: NearbyEquipmentMapScreen(
            items: items,
            initialLocation: const NearbyLocationSelection(
              coordinates: PickupCoordinates(lat: 8.1575, lng: 125.1278),
              label: 'Malaybalay City',
            ),
            onSelectItem: (item) => selected = item,
            mapBuilder:
                (
                  context, {
                  required center,
                  required visibleItems,
                  required selectedId,
                  required onPinTap,
                  required onCameraIdle,
                  required onControllerCreated,
                }) {
                  return ColoredBox(
                    color: Colors.grey.shade200,
                    child: Center(
                      child: Wrap(
                        spacing: 12,
                        children: [
                          for (final item in visibleItems)
                            EquipmentPhotoMapPin(
                              item: item,
                              selected: item.id == selectedId,
                              onTap: () => onPinTap(item),
                            ),
                        ],
                      ),
                    ),
                  );
                },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Near Malaybalay City'), findsOneWidget);
      expect(find.text('2 nearby'), findsOneWidget);
      expect(find.byType(EquipmentPhotoMapPin), findsNWidgets(2));
      expect(find.byType(NearbyEquipmentCard), findsWidgets);

      // Filter to 5 km: Valencia Harvester (~28 km away) is excluded.
      await tester.tap(find.widgetWithText(ChoiceChip, '5 km'));
      await tester.pumpAndSettle();

      expect(find.text('1 nearby'), findsOneWidget);
      expect(find.byType(EquipmentPhotoMapPin), findsOneWidget);

      // Tap the bottom card to select the item.
      await tester.tap(find.byType(NearbyEquipmentCard));
      await tester.pumpAndSettle();

      expect(selected?.id, 1);
    },
  );

  testWidgets(
    'BrowseBorrowListings shows Near me & Map chips, distance badge, and View on map in details',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await saveNearbyLocation(
        const NearbyLocationSelection(
          coordinates: PickupCoordinates(lat: 8.1575, lng: 125.1278),
          label: 'Malaybalay',
        ),
      );

      final client = (await tester.runAsync(
        () async => SupabaseClient(
          'https://padaro.example.invalid',
          'sb_publishable_test',
          httpClient: MockClient((request) async {
            final Object body = switch (request.url.path) {
              '/rest/v1/rpc/search_equipment_listings' => [
                {
                  'listing_id': 10,
                  'item_name': 'Kubota Tractor',
                  'description': '40 HP 4WD diesel tractor',
                  'rental_rate': 3500,
                  'rate_unit': 'day',
                  'category_id': 1,
                  'category_name': 'Farm machinery',
                  'pickup_location': 'Brgy. Sumpong',
                  'deposit_amount': 500,
                  'pickup_lat': 8.1568,
                  'pickup_lng': 125.1255,
                },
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
          theme: residentTheme(),
          home: BrowseBorrowListings(client: client),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Near Malaybalay'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(PadaroExploreHero),
          matching: find.text('Near Malaybalay'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(PadaroFilterBar),
          matching: find.text('Near Malaybalay'),
        ),
        findsNothing,
      );
      expect(find.byType(PadaroFloatingMapButton), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(PadaroFloatingMapButton),
          matching: find.text('Map'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(PadaroFloatingMapButton),
          matching: find.text('1'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(PadaroFilterBar),
          matching: find.text('Map'),
        ),
        findsNothing,
      );
      expect(
        tester
            .widget<PadaroFloatingMapButton>(
              find.byType(PadaroFloatingMapButton),
            )
            .count,
        1,
      );
      expect(find.textContaining('away'), findsWidgets);

      await tester.ensureVisible(find.text('Kubota Tractor'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kubota Tractor'));
      await tester.pumpAndSettle();

      expect(find.text('Pickup location'), findsOneWidget);
      expect(find.text('View on map'), findsOneWidget);
    },
  );

  testWidgets(
    'BrowseBorrowListings places Near me chip below PadaroHeroTopBar and above subtitle without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues({});
      await saveNearbyLocation(
        const NearbyLocationSelection(
          coordinates: PickupCoordinates(lat: 8.1575, lng: 125.1278),
          label: 'Barangay Sumpong, Malaybalay City, Bukidnon',
        ),
      );

      final client = (await tester.runAsync(
        () async => SupabaseClient(
          'https://padaro.example.invalid',
          'sb_publishable_test',
          httpClient: MockClient(
            (request) async => http.Response(
              jsonEncode([]),
              200,
              headers: {'content-type': 'application/json'},
              request: request,
            ),
          ),
        ),
      ))!;
      addTearDown(() => tester.runAsync(client.dispose));

      await tester.pumpWidget(
        MaterialApp(
          theme: residentTheme(),
          home: BrowseBorrowListings(
            client: client,
            showBrandHeader: true,
            greetingName: 'Bryan',
          ),
        ),
      );
      await tester.pumpAndSettle();

      const expectedLabel = 'Near Barangay Sumpong, Malaybalay City, Bukidnon';
      final chipFinder = find.descendant(
        of: find.byType(PadaroExploreHero),
        matching: find.text(expectedLabel),
      );
      expect(chipFinder, findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(PadaroFilterBar),
          matching: find.text(expectedLabel),
        ),
        findsNothing,
      );

      final topBarRect = tester.getRect(find.byType(PadaroHeroTopBar));
      final chipCenter = tester.getCenter(chipFinder);
      final subtitleRect = tester.getRect(
        find.text('Equipment, machinery & vehicles'),
      );

      expect(chipCenter.dy, greaterThan(topBarRect.bottom));
      expect(chipCenter.dy, lessThan(subtitleRect.top));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'BrowseBorrowListings updates PadaroFloatingMapButton count on load and respects radius',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await saveNearbyLocation(
        const NearbyLocationSelection(
          coordinates: PickupCoordinates(lat: 8.1575, lng: 125.1278),
          label: 'Malaybalay',
          radiusKm: 5,
        ),
      );

      final client = (await tester.runAsync(
        () async => SupabaseClient(
          'https://padaro.example.invalid',
          'sb_publishable_test',
          httpClient: MockClient((request) async {
            final Object body = switch (request.url.path) {
              '/rest/v1/rpc/search_equipment_listings' => [
                {
                  'listing_id': 10,
                  'item_name': 'Sumpong Tractor',
                  'description': '40 HP 4WD diesel tractor',
                  'rental_rate': 3500,
                  'rate_unit': 'day',
                  'category_id': 1,
                  'category_name': 'Farm machinery',
                  'pickup_location': 'Brgy. Sumpong',
                  'pickup_lat': 8.1568,
                  'pickup_lng': 125.1255,
                  'sample_photo': 'assets/equipment/kubota_tractor.jpg',
                },
                {
                  'listing_id': 11,
                  'item_name': 'Valencia Harvester',
                  'description': 'Combine harvester',
                  'rental_rate': 6500,
                  'rate_unit': 'day',
                  'category_id': 1,
                  'category_name': 'Farm machinery',
                  'pickup_location': 'Valencia City',
                  'pickup_lat': 7.9112,
                  'pickup_lng': 125.0914,
                  'sample_photo': 'assets/equipment/combine_harvester.jpg',
                },
              ],
              '/rest/v1/equipment_categories' => [
                {'category_id': 1, 'category_name': 'Farm machinery'},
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
          theme: residentTheme(),
          home: BrowseBorrowListings(
            client: client,
            showBrandHeader: true,
            greetingName: 'Bryan',
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Only the 1 item within 5 km should be counted on the floating Map button.
      expect(
        find.descendant(
          of: find.byType(PadaroFloatingMapButton),
          matching: find.text('1'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'NearbyEquipmentMapScreen toggles equipment and farm job pins independently',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      NearbyEquipmentItem? selectedJob;

      final equipment = [
        const NearbyEquipmentItem(
          id: 1,
          title: 'Sumpong Tractor',
          priceLabel: '₱3,500',
          pickupLocation: 'Brgy. Sumpong',
          coordinates: PickupCoordinates(lat: 8.1568, lng: 125.1255),
          photoAsset: 'assets/equipment/kubota_tractor.jpg',
        ),
      ];
      final jobs = [
        const NearbyEquipmentItem(
          id: 1,
          kind: NearbyMapPinKind.job,
          title: 'Corn Harvesting Crew',
          priceLabel: '₱450',
          priceUnitSuffix: '/day',
          badgeLabel: 'Harvesting · Corn',
          pickupLocation: 'Brgy. Casisang',
          coordinates: PickupCoordinates(lat: 8.1449, lng: 125.1346),
          icon: Icons.agriculture_rounded,
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          theme: residentTheme(),
          home: NearbyEquipmentMapScreen(
            items: equipment,
            jobItems: jobs,
            initialLocation: const NearbyLocationSelection(
              coordinates: PickupCoordinates(lat: 8.1575, lng: 125.1278),
              label: 'Malaybalay City',
            ),
            onSelectJob: (item) => selectedJob = item,
            mapBuilder:
                (
                  context, {
                  required center,
                  required visibleItems,
                  required selectedId,
                  required onPinTap,
                  required onCameraIdle,
                  required onControllerCreated,
                }) {
                  return ColoredBox(
                    color: Colors.grey.shade200,
                    child: Center(
                      child: Wrap(
                        spacing: 12,
                        children: [
                          for (final item in visibleItems)
                            EquipmentPhotoMapPin(
                              item: item,
                              selected: false,
                              onTap: () => onPinTap(item),
                            ),
                        ],
                      ),
                    ),
                  );
                },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Nearby on map'), findsOneWidget);
      expect(find.widgetWithText(FilterChip, 'Equipment (1)'), findsOneWidget);
      expect(find.widgetWithText(FilterChip, 'Jobs (1)'), findsOneWidget);
      expect(find.text('2 nearby'), findsOneWidget);
      expect(find.byType(EquipmentPhotoMapPin), findsNWidgets(2));

      // Toggle Equipment off: only the job pin remains.
      await tester.tap(find.widgetWithText(FilterChip, 'Equipment (1)'));
      await tester.pumpAndSettle();

      expect(find.text('1 nearby'), findsOneWidget);
      expect(find.byType(EquipmentPhotoMapPin), findsOneWidget);

      // Tap the job card in the bottom carousel.
      await tester.tap(find.byType(NearbyEquipmentCard));
      await tester.pumpAndSettle();
      expect(selectedJob?.kind, NearbyMapPinKind.job);
      expect(selectedJob?.id, 1);

      // Toggle Jobs off: empty-state message appears with Show all button.
      await tester.tap(find.widgetWithText(FilterChip, 'Jobs (1)'));
      await tester.pumpAndSettle();

      expect(find.text('0 nearby'), findsOneWidget);
      expect(find.text('Both Equipment and Jobs are hidden'), findsOneWidget);

      await tester.tap(find.widgetWithText(TextButton, 'Show all'));
      await tester.pumpAndSettle();
      expect(find.text('2 nearby'), findsOneWidget);
      expect(find.byType(EquipmentPhotoMapPin), findsNWidgets(2));
    },
  );

  test('buildNearbyPinWidgetLayer enables WidgetLayer interaction and wires pin taps', () {
    NearbyEquipmentItem? tapped;
    final items = [
      const NearbyEquipmentItem(
        id: 1,
        title: 'Sumpong Tractor',
        priceLabel: '₱3,500',
        coordinates: PickupCoordinates(lat: 8.1568, lng: 125.1255),
      ),
      const NearbyEquipmentItem(
        id: 2,
        title: 'Valencia Harvester',
        priceLabel: '₱6,500',
        coordinates: PickupCoordinates(lat: 7.9112, lng: 125.0914),
      ),
    ];

    final layer = buildNearbyPinWidgetLayer(
      orderedPins: items,
      selectedKey: items.last.mapKey,
      onPinTap: (item) => tapped = item,
    );

    expect(layer.allowInteraction, isTrue);
    expect(layer.markers, hasLength(2));

    final firstPin = layer.markers.first.child as EquipmentPhotoMapPin;
    final secondPin = layer.markers.last.child as EquipmentPhotoMapPin;
    expect(firstPin.selected, isFalse);
    expect(secondPin.selected, isTrue);

    firstPin.onTap();
    expect(tapped?.id, 1);
  });

  testWidgets(
    'NearbyEquipmentMapScreen selects on first pin tap and opens on second tap',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      NearbyEquipmentItem? selected;

      final items = [
        const NearbyEquipmentItem(
          id: 1,
          title: 'Sumpong Tractor',
          priceLabel: '₱3,500',
          pickupLocation: 'Brgy. Sumpong',
          coordinates: PickupCoordinates(lat: 8.1568, lng: 125.1255),
          photoAsset: 'assets/equipment/kubota_tractor.jpg',
        ),
        const NearbyEquipmentItem(
          id: 2,
          title: 'Casisang Hand Tractor',
          priceLabel: '₱1,200',
          pickupLocation: 'Brgy. Casisang',
          coordinates: PickupCoordinates(lat: 8.1449, lng: 125.1346),
          photoAsset: 'assets/equipment/hand_tractor.jpg',
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          theme: residentTheme(),
          home: NearbyEquipmentMapScreen(
            items: items,
            initialLocation: const NearbyLocationSelection(
              coordinates: PickupCoordinates(lat: 8.1575, lng: 125.1278),
              label: 'Malaybalay City',
            ),
            onSelectItem: (item) => selected = item,
            mapBuilder:
                (
                  context, {
                  required center,
                  required visibleItems,
                  required selectedId,
                  required onPinTap,
                  required onCameraIdle,
                  required onControllerCreated,
                }) {
                  return ColoredBox(
                    color: Colors.grey.shade200,
                    child: Center(
                      child: Wrap(
                        spacing: 12,
                        children: [
                          for (final item in visibleItems)
                            EquipmentPhotoMapPin(
                              item: item,
                              selected: item.id == selectedId,
                              onTap: () => onPinTap(item),
                            ),
                        ],
                      ),
                    ),
                  );
                },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Item 1 is nearest and auto-selected; item 2 is unselected.
      final secondPin = find.widgetWithText(EquipmentPhotoMapPin, '₱1,200');
      await tester.tap(secondPin);
      await tester.pumpAndSettle();

      // First tap selects item 2 without invoking onSelectItem yet.
      expect(selected, isNull);
      expect(tester.widget<EquipmentPhotoMapPin>(secondPin).selected, isTrue);

      // Second tap on the now-selected pin invokes onSelectItem.
      await tester.tap(secondPin);
      await tester.pumpAndSettle();

      expect(selected?.id, 2);
    },
  );

  test('saveNearbyLocation and clearNearbyLocation sync padaroNearbyLocation and value equality', () async {
    SharedPreferences.setMockInitialValues({});
    const valencia = NearbyLocationSelection(
      coordinates: PickupCoordinates(lat: 7.9064, lng: 125.0942),
      label: 'Valencia',
      radiusKm: 10,
    );
    const valenciaCopy = NearbyLocationSelection(
      coordinates: PickupCoordinates(lat: 7.9064, lng: 125.0942),
      label: 'Valencia',
      radiusKm: 10,
    );

    expect(valencia, equals(valenciaCopy));
    expect(valencia.hashCode, equals(valenciaCopy.hashCode));
    expect(padaroNearbyLocation.value, isNull);

    await saveNearbyLocation(valencia);
    expect(padaroNearbyLocation.value, equals(valencia));

    await clearNearbyLocation();
    expect(padaroNearbyLocation.value, isNull);
  });

  testWidgets(
    'NearbyEquipmentMapScreen uses padaroNearbyLocation when initialLocation is omitted',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await saveNearbyLocation(
        const NearbyLocationSelection(
          coordinates: PickupCoordinates(lat: 7.9064, lng: 125.0942),
          label: 'Valencia',
          radiusKm: 5,
        ),
      );

      PickupCoordinates? receivedCenter;
      await tester.pumpWidget(
        MaterialApp(
          theme: residentTheme(),
          home: NearbyEquipmentMapScreen(
            items: const [
              NearbyEquipmentItem(
                id: 1,
                title: 'Rice Thresher',
                priceLabel: '₱900',
                coordinates: PickupCoordinates(lat: 7.91, lng: 125.095),
              ),
            ],
            mapBuilder:
                (
                  context, {
                  required center,
                  required visibleItems,
                  required selectedId,
                  required onPinTap,
                  required onCameraIdle,
                  required onControllerCreated,
                }) {
                  receivedCenter = center;
                  return const SizedBox.expand();
                },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Near Valencia'), findsOneWidget);
      expect(
        receivedCenter,
        const PickupCoordinates(lat: 7.9064, lng: 125.0942),
      );
    },
  );

  testWidgets(
    'BrowseBorrowListings reacts live when padaroNearbyLocation changes',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final client = (await tester.runAsync(
        () async => SupabaseClient(
          'https://padaro.example.invalid',
          'sb_publishable_test',
          httpClient: MockClient((request) async {
            final Object body = switch (request.url.path) {
              '/rest/v1/rpc/search_equipment_listings' => [
                {
                  'listing_id': 10,
                  'item_name': 'Kubota Tractor',
                  'description': '40 HP 4WD diesel tractor',
                  'rental_rate': 3500,
                  'rate_unit': 'day',
                  'category_id': 1,
                  'category_name': 'Farm machinery',
                  'pickup_location': 'Brgy. Sumpong',
                  'deposit_amount': 500,
                  'pickup_lat': 8.1568,
                  'pickup_lng': 125.1255,
                },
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
          theme: residentTheme(),
          home: BrowseBorrowListings(client: client),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Near me'), findsOneWidget);

      await saveNearbyLocation(
        const NearbyLocationSelection(
          coordinates: PickupCoordinates(lat: 7.9064, lng: 125.0942),
          label: 'Valencia',
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Near Valencia'), findsOneWidget);

      await clearNearbyLocation();
      await tester.pumpAndSettle();

      expect(find.text('Near me'), findsOneWidget);
    },
  );
}
