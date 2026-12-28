import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:padaro/farm_jobs_tab.dart';
import 'package:padaro/padaro_floating_nav_bar.dart';
import 'package:padaro/resident_owner_listings.dart';
import 'package:padaro/resident_profile.dart';
import 'package:padaro/resident_request_history.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _ProbeTab extends StatefulWidget {
  const _ProbeTab({required this.tabIndex, required this.onInit});

  final int tabIndex;
  final VoidCallback onInit;

  @override
  State<_ProbeTab> createState() => _ProbeTabState();
}

class _ProbeTabState extends State<_ProbeTab> {
  int _counter = 0;

  @override
  void initState() {
    super.initState();
    widget.onInit();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('tab-${widget.tabIndex}-count-$_counter'),
        TextButton(
          onPressed: () => setState(() => _counter++),
          child: Text('inc-${widget.tabIndex}'),
        ),
      ],
    );
  }
}

http.Response _jsonResponse(http.Request request, Object body) => http.Response(
  jsonEncode(body),
  200,
  request: request,
  headers: const {'content-type': 'application/json'},
);

void main() {
  testWidgets(
    'PadaroAnimatedTabStack.builder only builds and mounts the initial tab',
    (tester) async {
      final built = <int>[];
      final initialized = <int>[];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PadaroAnimatedTabStack.builder(
              index: 0,
              itemCount: 5,
              itemBuilder: (context, index) {
                built.add(index);
                return _ProbeTab(
                  tabIndex: index,
                  onInit: () => initialized.add(index),
                );
              },
            ),
          ),
        ),
      );

      expect(built, [0]);
      expect(initialized, [0]);
      expect(find.text('tab-0-count-0'), findsOneWidget);
    },
  );

  testWidgets(
    'PadaroAnimatedTabStack.builder mounts tabs on demand and preserves state when lower indices mount later',
    (tester) async {
      final initialized = <int>[];
      var activeIndex = 0;
      late StateSetter setHostState;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                setHostState = setState;
                return PadaroAnimatedTabStack.builder(
                  index: activeIndex,
                  itemCount: 5,
                  itemBuilder: (context, index) => _ProbeTab(
                    tabIndex: index,
                    onInit: () => initialized.add(index),
                  ),
                );
              },
            ),
          ),
        ),
      );

      expect(initialized, [0]);

      // Visit tab 4 before tab 1 and mutate its local state.
      setHostState(() => activeIndex = 4);
      await tester.pumpAndSettle();
      expect(initialized, [0, 4]);
      await tester.tap(find.text('inc-4'));
      await tester.pump();
      expect(find.text('tab-4-count-1'), findsOneWidget);

      // Now visit lower-indexed tab 1; tab 4's state must not be reset.
      setHostState(() => activeIndex = 1);
      await tester.pumpAndSettle();
      expect(initialized, [0, 4, 1]);

      // Switch back to tab 4 and verify state is preserved without re-init.
      setHostState(() => activeIndex = 4);
      await tester.pumpAndSettle();
      expect(initialized, [0, 4, 1]);
      expect(find.text('tab-4-count-1'), findsOneWidget);
    },
  );

  testWidgets(
    'PadaroAnimatedTabStack eagerIndices mounts specified tabs immediately while keeping others lazy',
    (tester) async {
      final initialized = <int>[];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PadaroAnimatedTabStack.builder(
              index: 0,
              itemCount: 4,
              eagerIndices: const {2},
              itemBuilder: (context, index) => _ProbeTab(
                tabIndex: index,
                onInit: () => initialized.add(index),
              ),
            ),
          ),
        ),
      );

      expect(initialized, [0, 2]);
    },
  );

  testWidgets(
    'ResidentOwnerListings does not mount Activity, Profile, or Jobs until visited',
    (tester) async {
      const authUserId = '453831b0-1580-4efe-bd04-c8c43171c930';
      final requestedPaths = <String>[];
      final client = (await tester.runAsync(
        () async => SupabaseClient(
          'https://padaro.example.invalid',
          'sb_publishable_test',
          httpClient: MockClient((request) async {
            requestedPaths.add(request.url.path);
            switch (request.url.path) {
              case '/rest/v1/user_accounts':
                return _jsonResponse(request, {
                  'user_id': 42,
                  'full_name': 'Tester',
                });
              case '/rest/v1/equipment_categories':
                return _jsonResponse(request, []);
              case '/rest/v1/equipment_listings':
                return _jsonResponse(request, []);
              case '/rest/v1/equipment_availability':
                return _jsonResponse(request, []);
              case '/rest/v1/equipment_requests':
                return _jsonResponse(request, []);
              case '/rest/v1/notifications':
                return _jsonResponse(request, []);
              case '/rest/v1/rpc/get_my_pickup_due_bookings':
                return _jsonResponse(request, []);
              case '/rest/v1/rpc/get_unread_notification_count':
                return _jsonResponse(request, 0);
              default:
                return _jsonResponse(request, []);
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

      // Unvisited tabs must not be mounted on initial Explore render.
      expect(
        find.byType(ResidentRequestHistory, skipOffstage: false),
        findsNothing,
      );
      expect(
        find.byType(ResidentProfileTab, skipOffstage: false),
        findsNothing,
      );
      expect(find.byType(FarmJobsTab, skipOffstage: false), findsNothing);
      expect(requestedPaths, isNot(contains('/rest/v1/equipment_requests')));

      // Tapping Activity lazily mounts ResidentRequestHistory.
      await tester.tap(
        find.descendant(
          of: find.byType(PadaroFloatingNavBar),
          matching: find.text('Activity'),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byType(ResidentRequestHistory, skipOffstage: false),
        findsOneWidget,
      );
      expect(
        find.byType(ResidentProfileTab, skipOffstage: false),
        findsNothing,
      );
      expect(find.byType(FarmJobsTab, skipOffstage: false), findsNothing);
    },
  );
}
