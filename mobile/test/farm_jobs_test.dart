import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:padaro/farm_jobs_models.dart';
import 'package:padaro/farm_jobs_tab.dart';
import 'package:padaro/resident_theme.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('FarmJob parses structured fields and formats pay and spots', () {
    final job = FarmJob.fromMap({
      'job_id': 7,
      'poster_name': 'Kuya Mario',
      'title': 'Combine harvester operator',
      'description': 'Operate rice combine for 3 days.',
      'task_type': 'equipment_operator',
      'crop_type': 'Rice',
      'location_text': 'Brgy. Mailag, Valencia City',
      'location_lat': 7.9312,
      'location_lng': 125.0985,
      'work_start_date': '2026-12-26',
      'work_end_date': '2026-12-28',
      'workers_needed': 3,
      'pay_rate': 1200,
      'pay_unit': 'day',
      'job_status': 'open',
      'accepted_count': 1,
      'applicant_count': 2,
      'is_mine': false,
    });

    expect(job.taskType, FarmJobTaskType.equipmentOperator);
    expect(job.payUnit, FarmJobPayUnit.day);
    expect(job.paySummary, '₱1200/day');
    expect(job.spotsRemaining, 2);
    expect(job.coordinates?.lat, 7.9312);
    expect(job.dateRangeSummary, 'Dec 26–28, 2026');
  });

  test('FarmJobApplication parses my-application rows cleanly', () {
    final app = FarmJobApplication.fromMyApplicationRow({
      'application_id': 19,
      'job_id': 7,
      'job_title': 'Corn weeding crew',
      'task_type': 'weeding',
      'crop_type': 'Corn',
      'location_text': 'Maramag',
      'work_start_date': '2026-12-27',
      'work_end_date': '2026-12-27',
      'pay_rate': 2500,
      'pay_unit': 'hectare',
      'job_status': 'open',
      'poster_name': 'Lina Farm',
      'note': 'Available with 2 helpers',
      'application_status': 'accepted',
      'submitted_at': '2026-12-23T06:00:00Z',
    });

    expect(app.applicationId, 19);
    expect(app.taskType, FarmJobTaskType.weeding);
    expect(app.paySummary, '₱2500/ha');
    expect(app.applicationStatus, 'accepted');
    expect(app.counterpartName, 'Lina Farm');
  });

  testWidgets(
    'FarmJobsTab renders sample jobs, filters by task type, and validates post form',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: residentTheme(),
          home: const FarmJobsTab(client: null, previewMode: true),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Farm Jobs'), findsOneWidget);
      expect(
        find.text('Rice harvest crew needed (4 hectares)'),
        findsOneWidget,
      );
      expect(find.text('4WD tractor operator for land prep'), findsOneWidget);

      // Filter by Equipment operator via the task dropdown
      await tester.tap(find.text('All tasks'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Equipment operator').last);
      await tester.pumpAndSettle();

      expect(find.text('4WD tractor operator for land prep'), findsOneWidget);
      expect(find.text('Rice harvest crew needed (4 hectares)'), findsNothing);

      // Switch to My posts and open Post a farm job sheet
      await tester.tap(find.text('My posts'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Post a farm job').first);
      await tester.pumpAndSettle();

      expect(find.text('Publish farm job'), findsOneWidget);

      // Submitting empty form triggers validation errors
      await tester.ensureVisible(find.text('Publish farm job'));
      await tester.tap(find.text('Publish farm job'));
      await tester.pumpAndSettle();

      expect(find.text('Enter a job title.'), findsOneWidget);
    },
  );

  testWidgets(
    'FarmJobsTab handles unapplied migration / missing RPC gracefully without unbounded-height crash',
    (tester) async {
      final client = (await tester.runAsync(
        () async => SupabaseClient(
          'https://padaro.example.invalid',
          'sb_publishable_test',
          httpClient: MockClient((request) async {
            return http.Response(
              jsonEncode({
                'code': 'PGRST202',
                'details': 'Searched for the function public.browse_farm_jobs',
                'hint': null,
                'message': 'Could not find the function public.browse_farm_jobs in the schema cache',
              }),
              404,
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
          home: FarmJobsTab(client: client),
        ),
      );
      // Pump once while loading skeleton is shown (verifies no unbounded-height crash).
      await tester.pump();
      expect(tester.takeException(), isNull);

      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Farm Jobs unavailable'), findsOneWidget);
      expect(
        find.text(
          'Farm Jobs is temporarily unavailable. Pull to refresh and try again shortly.',
        ),
        findsOneWidget,
      );
      expect(find.text('Retry'), findsOneWidget);
    },
  );
}
