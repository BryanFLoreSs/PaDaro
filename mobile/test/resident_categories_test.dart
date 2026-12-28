import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:padaro/resident_borrowing.dart';
import 'package:padaro/padaro_floating_nav_bar.dart';
import 'package:padaro/resident_owner_listings.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  testWidgets(
    'Explore loads categories, filters search RPC, and shows product category chip',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(412, 915);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);

      final searchCalls = <Map<String, dynamic>>[];
      const categories = [
        {
          'category_id': 1,
          'category_name': 'Generators & pumps',
          'description': 'Power generators and irrigation water pumps',
        },
        {
          'category_id': 2,
          'category_name': 'Farm machinery',
          'description': 'Tractors, hand tractors, and harvesters',
        },
      ];
      const allListings = [
        {
          'listing_id': 10,
          'item_name': 'Honda 3-Inch Water Pump',
          'description': 'High-flow 3-inch gasoline water pump for irrigation.',
          'rental_rate': null,
          'rate_unit': null,
          'category_id': 1,
          'category_name': 'Generators & pumps',
        },
        {
          'listing_id': 11,
          'item_name': 'Kubota Hand Tractor',
          'description': 'Diesel hand tractor with cage wheels.',
          'rental_rate': null,
          'rate_unit': null,
          'category_id': 2,
          'category_name': 'Farm machinery',
        },
      ];

      final client = (await tester.runAsync(
        () async => SupabaseClient(
          'https://padaro.example.invalid',
          'sb_publishable_test',
          httpClient: MockClient((request) async {
            switch (request.url.path) {
              case '/rest/v1/equipment_categories':
                return _jsonResponse(request, categories);
              case '/rest/v1/rpc/search_equipment_listings':
                final params = jsonDecode(request.body) as Map<String, dynamic>;
                searchCalls.add(params);
                final selectedCategory = params['target_category_id'] as int?;
                final filtered = selectedCategory == null
                    ? allListings
                    : allListings
                          .where(
                            (row) => row['category_id'] == selectedCategory,
                          )
                          .toList();
                return _jsonResponse(request, filtered);
              case '/storage/v1/object/list/equipment-photos':
                return _jsonResponse(request, []);
              default:
                throw StateError('Unexpected path: ${request.url.path}');
            }
          }),
        ),
      ))!;
      addTearDown(() => tester.runAsync(client.dispose));

      await tester.pumpWidget(
        MaterialApp(home: BrowseBorrowListings(client: client)),
      );
      await tester.pumpAndSettle();

      expect(find.text('All categories'), findsOneWidget);
      expect(find.text('Honda 3-Inch Water Pump'), findsOneWidget);
      expect(find.text('Kubota Hand Tractor'), findsOneWidget);

      await tester.tap(find.text('All categories'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Generators & pumps').last);
      await tester.pumpAndSettle();

      expect(searchCalls.last['target_category_id'], 1);
      expect(find.text('Honda 3-Inch Water Pump'), findsOneWidget);
      expect(find.text('Kubota Hand Tractor'), findsNothing);
      expect(find.text('Generators & pumps'), findsOneWidget);

      await tester.tap(find.text('View details'));
      await tester.pumpAndSettle();

      expect(find.text('Generators & pumps'), findsOneWidget);
    },
  );

  testWidgets('Add listing sends selected target_category_id', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(412, 915);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    late Map<String, dynamic> createdParams;
    final client = (await tester.runAsync(
      () async => SupabaseClient(
        'https://padaro.example.invalid',
        'sb_publishable_test',
        httpClient: MockClient((request) async {
          switch (request.url.path) {
            case '/rest/v1/equipment_categories':
              return _jsonResponse(request, [
                {
                  'category_id': 2,
                  'category_name': 'Farm machinery',
                  'description': 'Tractors, hand tractors, and harvesters',
                },
              ]);
            case '/rest/v1/rpc/create_equipment_listing':
              createdParams = jsonDecode(request.body) as Map<String, dynamic>;
              return _jsonResponse(request, 99);
            default:
              throw StateError('Unexpected path: ${request.url.path}');
          }
        }),
      ),
    ))!;
    addTearDown(() => tester.runAsync(client.dispose));

    bool? popped;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                popped = await Navigator.of(context).push<bool>(
                  MaterialPageRoute(
                    builder: (_) => CreateBorrowListing(
                      client: client,
                      requirePhoto: false,
                    ),
                  ),
                );
              },
              child: const Text('Open create'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open create'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Equipment name'),
      'Kubota Hand Tractor',
    );
    await tester.tap(find.text('No category'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Farm machinery').last);
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Description'),
      'Diesel hand tractor with trailer',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Daily rental rate (₱)'),
      '150',
    );
    await tester.ensureVisible(find.text('Create listing'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create listing'));
    await tester.pumpAndSettle();

    expect(createdParams['equipment_name'], 'Kubota Hand Tractor');
    expect(createdParams['target_category_id'], 2);
    expect(popped, isTrue);
  });

  testWidgets('Owner listings show category on card and update category_id', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(412, 915);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    const authUserId = '753831b0-1580-4efe-bd04-c8c43171c930';
    var currentCategoryId = 2;
    Map<String, dynamic>? savedPatch;

    final client = (await tester.runAsync(
      () async => SupabaseClient(
        'https://padaro.example.invalid',
        'sb_publishable_test',
        httpClient: MockClient((request) async {
          switch (request.url.path) {
            case '/rest/v1/user_accounts':
              return _jsonResponse(request, {'user_id': 42});
            case '/rest/v1/equipment_categories':
              return _jsonResponse(request, [
                {
                  'category_id': 1,
                  'category_name': 'Generators & pumps',
                  'description': 'Power generators and irrigation water pumps',
                },
                {
                  'category_id': 2,
                  'category_name': 'Farm machinery',
                  'description': 'Tractors, hand tractors, and harvesters',
                },
              ]);
            case '/rest/v1/equipment_listings':
              if (request.method == 'PATCH') {
                savedPatch = jsonDecode(request.body) as Map<String, dynamic>;
                currentCategoryId = savedPatch!['category_id'] as int;
                return _jsonResponse(request, {'listing_id': 15});
              }
              return _jsonResponse(request, [
                {
                  'listing_id': 15,
                  'category_id': currentCategoryId,
                  'item_name': 'Kubota Rotary Tiller',
                  'description': 'Heavy-duty rotary tiller for upland plots.',
                  'offer_type': 'borrow',
                  'listing_status': 'active',
                  'rental_rate': null,
                  'rate_unit': null,
                },
              ]);
            case '/rest/v1/rpc/my_listing_review_statuses':
              return _jsonResponse(request, [
                {'listing_id': 15, 'review_outcome': 'approved', 'notes': null},
              ]);
            case '/rest/v1/equipment_availability':
              return _jsonResponse(request, []);
            case '/storage/v1/object/list/equipment-photos':
              return _jsonResponse(request, []);
            default:
              throw StateError('Unexpected path: ${request.url.path}');
          }
        }),
      ),
    ))!;
    addTearDown(() => tester.runAsync(client.dispose));

    await tester.pumpWidget(
      MaterialApp(
        home: ResidentOwnerListings(
          client: client,
          userId: authUserId,
          signingOut: false,
          onSignOut: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(PadaroFloatingNavBar),
        matching: find.text('Activity'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel(RegExp(r'^Owner inbox')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('My listings').first);
    await tester.pumpAndSettle();

    expect(find.text('Farm machinery · Rent · ₱100 deposit'), findsOneWidget);

    await tester.ensureVisible(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Farm machinery'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Generators & pumps').last);
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Save changes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();

    expect(savedPatch?['category_id'], 1);
    expect(
      find.text('Generators & pumps · Rent · ₱100 deposit'),
      findsOneWidget,
    );
  });
}

http.Response _jsonResponse(
  http.Request request,
  Object body, [
  int statusCode = 200,
]) => http.Response(
  jsonEncode(body),
  statusCode,
  headers: {'content-type': 'application/json'},
  request: request,
);
