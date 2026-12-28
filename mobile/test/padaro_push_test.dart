import 'package:flutter_test/flutter_test.dart';
import 'package:padaro/padaro_push.dart';

void main() {
  group('residentNotificationFromPushData', () {
    test('parses the string map sent by send-push', () {
      final item = residentNotificationFromPushData({
        'notification_id': '42',
        'audience': 'user',
        'category': 'booking_request',
        'title': 'New booking request',
        'body': 'Ana wants to rent your Honda Water Pump.',
        'action_type': 'open_chat',
        'action_payload': '{"request_id": 7, "listing_id": 3, "listing_name": "Honda Water Pump"}',
        'created_at': '2026-12-08T10:00:00Z',
      });

      expect(item, isNotNull);
      expect(item!.notificationId, 42);
      expect(item.category, 'booking_request');
      expect(item.actionType, 'open_chat');
      expect(item.requestId, 7);
      expect(item.listingId, 3);
      expect(item.listingName, 'Honda Water Pump');
      expect(item.isRead, isFalse);
    });

    test('treats an empty action type as no quick action', () {
      final item = residentNotificationFromPushData({
        'notification_id': '5',
        'title': 'Announcement',
        'body': 'Barangay cleanup on Saturday.',
        'action_type': '',
        'action_payload': '{}',
      });

      expect(item, isNotNull);
      expect(item!.actionType, isNull);
      expect(item.actionPayload, isEmpty);
    });

    test('tolerates a malformed payload', () {
      final item = residentNotificationFromPushData({
        'notification_id': '9',
        'title': 'Schedule',
        'body': 'Dates changed.',
        'action_payload': 'not json',
      });

      expect(item, isNotNull);
      expect(item!.actionPayload, isEmpty);
    });

    test('ignores data that is not a PaDaro notification', () {
      expect(residentNotificationFromPushData(const {}), isNull);
      expect(
        residentNotificationFromPushData(const {'notification_id': 'abc'}),
        isNull,
      );
    });
  });
}
