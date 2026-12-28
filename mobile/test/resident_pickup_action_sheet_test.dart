import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:padaro/resident_notifications.dart';
import 'package:padaro/resident_pickup_action_sheet.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

http.Response _json(http.Request request, Object? body, {int status = 200}) =>
    http.Response(
      jsonEncode(body),
      status,
      headers: {'content-type': 'application/json'},
      request: request,
    );

Map<String, dynamic> _bookingRow({
  String transactionStatus = 'awaiting_release',
  String? depositConfirmedAt = '2026-12-27T01:00:00Z',
  String paymentStatus = 'paid',
}) => {
  'request_id': 42,
  'listing_id': 11,
  'requester_id': 200,
  'request_type': 'rent',
  'request_status': 'approved',
  'requested_start_date': '2026-12-27',
  'requested_end_date': '2026-12-29',
  'equipment_transactions': {
    'transaction_status': transactionStatus,
    'released_at': transactionStatus == 'released'
        ? '2026-12-27T02:00:00Z'
        : null,
    'return_due_at': '2026-12-29T15:59:00Z',
    'returned_at': null,
    'deposit_confirmed_at': depositConfirmedAt,
    'agreed_rental_fee': 500,
    'deposit_amount': 200,
    'service_fee': 25,
    'payment_status': paymentStatus,
    'payment_method': 'paymongo',
    'paymongo_checkout_url': null,
    'early_return_requested_at': null,
    'early_return_note': null,
    'borrower_return_photo_path': null,
    'lender_return_photo_path': null,
    'discount_percent': 0,
    'original_deposit_amount': 200,
    'original_rental_fee': 500,
    'trust_points_used': 0,
    'deposit_is_refundable': true,
  },
  'equipment_listings': {
    'item_name': 'Kubota Hand Tractor',
    'pickup_location': 'Barangay Hall Shed',
    'pickup_lat': null,
    'pickup_lng': null,
  },
};

Future<SupabaseClient> _client(
  WidgetTester tester,
  Future<http.Response> Function(http.Request request) handler,
) async {
  final client = (await tester.runAsync(
    () async => SupabaseClient(
      'https://padaro.example.invalid',
      'sb_publishable_test',
      httpClient: MockClient(handler),
    ),
  ))!;
  addTearDown(() => tester.runAsync(client.dispose));
  return client;
}

Future<List<bool?>> _openPopupHost(
  WidgetTester tester,
  SupabaseClient client, {
  required bool isOwnerHint,
}) async {
  final results = <bool?>[];
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              results.add(
                await showPickupActionPopup(
                  context,
                  client: client,
                  requestId: 42,
                  isOwnerHint: isOwnerHint,
                  fallbackItemName: 'Kubota Hand Tractor',
                  fallbackCounterpartName: isOwnerHint
                      ? 'Juan Renter'
                      : 'Maria Owner',
                ),
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return results;
}

void main() {
  test('pickup_action notification exposes role-specific label and chat', () {
    ResidentNotificationItem build(String role) =>
        ResidentNotificationItem.fromRow({
          'notification_id': 9,
          'category': 'booking_request',
          'title': 'Ready for pickup',
          'body': 'Pickup starts today.',
          'action_type': 'pickup_action',
          'action_payload': {'request_id': 42, 'listing_id': 11, 'role': role},
        })!;

    final ownerItem = build('owner');
    expect(ownerItem.isOwnerRole, isTrue);
    expect(ownerItem.primaryActionLabel, 'Release item');
    expect(ownerItem.primaryActionIcon, Icons.handshake_outlined);
    expect(ownerItem.secondaryAction, (
      actionType: 'open_chat',
      label: 'Message',
    ));

    final renterItem = build('renter');
    expect(renterItem.isOwnerRole, isFalse);
    expect(renterItem.primaryActionLabel, 'Pickup action');
    expect(renterItem.primaryActionIcon, Icons.handshake_outlined);
  });

  testWidgets('owner + paid deposit can release item from popup', (
    tester,
  ) async {
    final rpcCalls = <Map<String, dynamic>>[];
    final client = await _client(tester, (request) async {
      if (request.url.path == '/rest/v1/equipment_requests') {
        return _json(request, _bookingRow());
      }
      if (request.url.path == '/rest/v1/rpc/booking_counterpart_names') {
        return _json(request, [
          {'request_id': 42, 'counterpart_name': 'Juan Renter'},
        ]);
      }
      if (request.url.path == '/rest/v1/rpc/advance_equipment_request') {
        rpcCalls.add(jsonDecode(request.body) as Map<String, dynamic>);
        return _json(request, null);
      }
      return _json(request, null);
    });

    final results = await _openPopupHost(tester, client, isOwnerHint: true);

    expect(find.text('Ready to release for pickup'), findsOneWidget);
    expect(find.text('Kubota Hand Tractor'), findsOneWidget);
    expect(find.text('Renter: Juan Renter'), findsOneWidget);
    expect(find.text('Barangay Hall Shed'), findsOneWidget);
    expect(find.text('Release item now'), findsOneWidget);

    await tester.tap(find.text('Release item now'));
    await tester.pumpAndSettle();

    expect(rpcCalls, [
      {'target_request_id': 42, 'action': 'release'},
    ]);
    expect(results, [true]);
  });

  testWidgets('owner + unpaid deposit shows message & pass without Release', (
    tester,
  ) async {
    final client = await _client(tester, (request) async {
      if (request.url.path == '/rest/v1/equipment_requests') {
        return _json(
          request,
          _bookingRow(depositConfirmedAt: null, paymentStatus: 'unpaid'),
        );
      }
      if (request.url.path == '/rest/v1/rpc/booking_counterpart_names') {
        return _json(request, [
          {'request_id': 42, 'counterpart_name': 'Juan Renter'},
        ]);
      }
      return _json(request, null);
    });

    await _openPopupHost(tester, client, isOwnerHint: true);

    expect(find.text('Pickup due · Waiting for deposit'), findsOneWidget);
    expect(find.text('Release item now'), findsNothing);
    expect(find.text('Message renter'), findsOneWidget);
    expect(find.text('View handover pass'), findsOneWidget);
  });

  testWidgets('renter + paid deposit shows pickup pass and location', (
    tester,
  ) async {
    final client = await _client(tester, (request) async {
      if (request.url.path == '/rest/v1/equipment_requests') {
        return _json(request, _bookingRow());
      }
      if (request.url.path == '/rest/v1/rpc/booking_counterpart_names') {
        return _json(request, [
          {'request_id': 42, 'counterpart_name': 'Maria Owner'},
        ]);
      }
      return _json(request, null);
    });

    await _openPopupHost(tester, client, isOwnerHint: false);

    expect(find.text('Ready for pickup today'), findsOneWidget);
    expect(find.text('Owner: Maria Owner'), findsOneWidget);
    expect(find.text('Barangay Hall Shed'), findsOneWidget);
    expect(find.text('Open pickup pass'), findsOneWidget);
    expect(find.text('Message owner'), findsOneWidget);
  });

  testWidgets('renter + unpaid deposit shows Pay deposit now', (tester) async {
    final client = await _client(tester, (request) async {
      if (request.url.path == '/rest/v1/equipment_requests') {
        return _json(
          request,
          _bookingRow(depositConfirmedAt: null, paymentStatus: 'unpaid'),
        );
      }
      if (request.url.path == '/rest/v1/rpc/booking_counterpart_names') {
        return _json(request, []);
      }
      return _json(request, null);
    });

    await _openPopupHost(tester, client, isOwnerHint: false);

    expect(find.text('Deposit needed for pickup'), findsOneWidget);
    expect(find.text('Pay deposit now'), findsOneWidget);
    expect(find.text('Message owner'), findsOneWidget);
  });

  testWidgets('already released booking shows View booking without Release', (
    tester,
  ) async {
    final client = await _client(tester, (request) async {
      if (request.url.path == '/rest/v1/equipment_requests') {
        return _json(request, _bookingRow(transactionStatus: 'released'));
      }
      if (request.url.path == '/rest/v1/rpc/booking_counterpart_names') {
        return _json(request, []);
      }
      return _json(request, null);
    });

    await _openPopupHost(tester, client, isOwnerHint: true);

    expect(find.text('Release item now'), findsNothing);
    expect(find.text('View booking'), findsOneWidget);
  });

  testWidgets('initial load failure shows error and Retry button', (
    tester,
  ) async {
    var shouldFail = true;
    final client = await _client(tester, (request) async {
      if (request.url.path == '/rest/v1/equipment_requests') {
        if (shouldFail) {
          return http.Response('{"message":"boom"}', 500, request: request);
        }
        return _json(request, _bookingRow());
      }
      if (request.url.path == '/rest/v1/rpc/booking_counterpart_names') {
        return _json(request, []);
      }
      return _json(request, null);
    });

    await _openPopupHost(tester, client, isOwnerHint: true);

    expect(find.text('Retry'), findsOneWidget);
    shouldFail = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('Ready to release for pickup'), findsOneWidget);
  });

  testWidgets('release RPC failure shows error banner without closing', (
    tester,
  ) async {
    final client = await _client(tester, (request) async {
      if (request.url.path == '/rest/v1/equipment_requests') {
        return _json(request, _bookingRow());
      }
      if (request.url.path == '/rest/v1/rpc/booking_counterpart_names') {
        return _json(request, []);
      }
      if (request.url.path == '/rest/v1/rpc/advance_equipment_request') {
        return http.Response(
          '{"message":"Release blocked"}',
          400,
          headers: {'content-type': 'application/json'},
          request: request,
        );
      }
      return _json(request, null);
    });

    final results = await _openPopupHost(tester, client, isOwnerHint: true);
    await tester.tap(find.text('Release item now'));
    await tester.pumpAndSettle();

    expect(find.text('Release blocked'), findsOneWidget);
    expect(results, isEmpty);
  });
}
