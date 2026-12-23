import 'package:flutter/material.dart';

import 'padaro_formatters.dart';
import 'pickup_map.dart';

/// Task categories supported by PaDaro farm job postings.
enum FarmJobTaskType {
  equipmentOperator(
    dbValue: 'equipment_operator',
    label: 'Equipment operator',
    icon: Icons.precision_manufacturing_outlined,
  ),
  cultivating(
    dbValue: 'cultivating',
    label: 'Cultivating',
    icon: Icons.grass_outlined,
  ),
  harvesting(
    dbValue: 'harvesting',
    label: 'Harvesting',
    icon: Icons.agriculture_outlined,
  ),
  planting(dbValue: 'planting', label: 'Planting', icon: Icons.spa_outlined),
  weeding(dbValue: 'weeding', label: 'Weeding', icon: Icons.cut_outlined),
  hauling(
    dbValue: 'hauling',
    label: 'Hauling',
    icon: Icons.local_shipping_outlined,
  );

  const FarmJobTaskType({
    required this.dbValue,
    required this.label,
    required this.icon,
  });

  final String dbValue;
  final String label;
  final IconData icon;

  static FarmJobTaskType fromDb(String? value) {
    for (final item in FarmJobTaskType.values) {
      if (item.dbValue == value) return item;
    }
    return FarmJobTaskType.cultivating;
  }
}

/// Compensation units for farm job postings.
enum FarmJobPayUnit {
  day(dbValue: 'day', label: 'Per day', suffix: '/day'),
  hectare(dbValue: 'hectare', label: 'Per hectare', suffix: '/ha'),
  sack(dbValue: 'sack', label: 'Per sack', suffix: '/sack'),
  fixed(dbValue: 'fixed', label: 'Fixed total', suffix: ' fixed');

  const FarmJobPayUnit({
    required this.dbValue,
    required this.label,
    required this.suffix,
  });

  final String dbValue;
  final String label;
  final String suffix;

  static FarmJobPayUnit fromDb(String? value) {
    for (final item in FarmJobPayUnit.values) {
      if (item.dbValue == value) return item;
    }
    return FarmJobPayUnit.day;
  }
}

String formatFarmJobDateRange(DateTime start, DateTime end) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final sMonth = months[start.month - 1];
  final eMonth = months[end.month - 1];
  if (start.year == end.year &&
      start.month == end.month &&
      start.day == end.day) {
    return '$sMonth ${start.day}, ${start.year}';
  }
  if (start.year == end.year && start.month == end.month) {
    return '$sMonth ${start.day}–${end.day}, ${start.year}';
  }
  if (start.year == end.year) {
    return '$sMonth ${start.day} – $eMonth ${end.day}, ${start.year}';
  }
  return '$sMonth ${start.day}, ${start.year} – $eMonth ${end.day}, ${end.year}';
}

DateTime _parseDateOnly(Object? raw) {
  if (raw is DateTime) return DateTime(raw.year, raw.month, raw.day);
  if (raw is String) {
    final parsed = DateTime.tryParse(raw);
    if (parsed != null) return DateTime(parsed.year, parsed.month, parsed.day);
  }
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
}

DateTime _parseDateTime(Object? raw) {
  if (raw is DateTime) return raw;
  if (raw is String) {
    final parsed = DateTime.tryParse(raw);
    if (parsed != null) return parsed;
  }
  return DateTime.now();
}

/// A farm job posting returned by `browse_farm_jobs` or `list_my_posted_farm_jobs`.
@immutable
class FarmJob {
  const FarmJob({
    required this.jobId,
    required this.posterName,
    required this.title,
    required this.description,
    required this.taskType,
    this.cropType,
    required this.locationText,
    this.coordinates,
    required this.workStartDate,
    required this.workEndDate,
    required this.workersNeeded,
    required this.payRate,
    required this.payUnit,
    required this.jobStatus,
    this.moderationStatus = 'approved',
    this.moderationNotes,
    this.acceptedCount = 0,
    this.applicantCount = 0,
    this.pendingCount = 0,
    this.isMine = false,
    this.myApplicationId,
    this.myApplicationStatus,
  });

  final int jobId;
  final String posterName;
  final String title;
  final String description;
  final FarmJobTaskType taskType;
  final String? cropType;
  final String locationText;
  final PickupCoordinates? coordinates;
  final DateTime workStartDate;
  final DateTime workEndDate;
  final int workersNeeded;
  final double payRate;
  final FarmJobPayUnit payUnit;
  final String jobStatus;
  final String moderationStatus;
  final String? moderationNotes;
  final int acceptedCount;
  final int applicantCount;
  final int pendingCount;
  final bool isMine;
  final int? myApplicationId;
  final String? myApplicationStatus;

  int get spotsRemaining =>
      (workersNeeded - acceptedCount).clamp(0, workersNeeded);

  String get paySummary => '${formatPeso(payRate)}${payUnit.suffix}';

  String get dateRangeSummary =>
      formatFarmJobDateRange(workStartDate, workEndDate);

  factory FarmJob.fromMap(Map<String, dynamic> row, {bool forceMine = false}) {
    final lat = (row['location_lat'] as num?)?.toDouble();
    final lng = (row['location_lng'] as num?)?.toDouble();
    final coords = (lat != null && lng != null && lat.isFinite && lng.isFinite)
        ? PickupCoordinates(lat: lat, lng: lng)
        : null;
    final rawCrop = (row['crop_type'] as String?)?.trim();
    return FarmJob(
      jobId: (row['job_id'] as num).toInt(),
      posterName: ((row['poster_name'] as String?)?.trim().isNotEmpty == true)
          ? (row['poster_name'] as String).trim()
          : 'You',
      title: (row['title'] as String? ?? '').trim(),
      description: (row['description'] as String? ?? '').trim(),
      taskType: FarmJobTaskType.fromDb(row['task_type'] as String?),
      cropType: (rawCrop == null || rawCrop.isEmpty) ? null : rawCrop,
      locationText: (row['location_text'] as String? ?? '').trim(),
      coordinates: coords,
      workStartDate: _parseDateOnly(row['work_start_date']),
      workEndDate: _parseDateOnly(row['work_end_date']),
      workersNeeded: (row['workers_needed'] as num?)?.toInt() ?? 1,
      payRate: (row['pay_rate'] as num?)?.toDouble() ?? 0,
      payUnit: FarmJobPayUnit.fromDb(row['pay_unit'] as String?),
      jobStatus: (row['job_status'] as String? ?? 'open').trim(),
      moderationStatus: (row['moderation_status'] as String? ?? 'approved')
          .trim(),
      moderationNotes: (row['moderation_notes'] as String?)?.trim(),
      acceptedCount: (row['accepted_count'] as num?)?.toInt() ?? 0,
      applicantCount: (row['applicant_count'] as num?)?.toInt() ?? 0,
      pendingCount: (row['pending_count'] as num?)?.toInt() ?? 0,
      isMine: forceMine || (row['is_mine'] as bool? ?? false),
      myApplicationId: (row['my_application_id'] as num?)?.toInt(),
      myApplicationStatus: (row['my_application_status'] as String?)?.trim(),
    );
  }

  FarmJob copyWith({
    String? jobStatus,
    int? acceptedCount,
    int? applicantCount,
    int? pendingCount,
    int? myApplicationId,
    String? myApplicationStatus,
  }) {
    return FarmJob(
      jobId: jobId,
      posterName: posterName,
      title: title,
      description: description,
      taskType: taskType,
      cropType: cropType,
      locationText: locationText,
      coordinates: coordinates,
      workStartDate: workStartDate,
      workEndDate: workEndDate,
      workersNeeded: workersNeeded,
      payRate: payRate,
      payUnit: payUnit,
      jobStatus: jobStatus ?? this.jobStatus,
      moderationStatus: moderationStatus,
      moderationNotes: moderationNotes,
      acceptedCount: acceptedCount ?? this.acceptedCount,
      applicantCount: applicantCount ?? this.applicantCount,
      pendingCount: pendingCount ?? this.pendingCount,
      isMine: isMine,
      myApplicationId: myApplicationId ?? this.myApplicationId,
      myApplicationStatus: myApplicationStatus ?? this.myApplicationStatus,
    );
  }
}

/// A farmer's application to a farm job, used in both Applications and Applicants views.
@immutable
class FarmJobApplication {
  const FarmJobApplication({
    required this.applicationId,
    required this.jobId,
    required this.counterpartName,
    required this.applicationStatus,
    required this.submittedAt,
    this.note,
    this.jobTitle,
    this.taskType,
    this.cropType,
    this.locationText,
    this.coordinates,
    this.workStartDate,
    this.workEndDate,
    this.payRate,
    this.payUnit,
    this.jobStatus,
  });

  final int applicationId;
  final int jobId;
  final String counterpartName;
  final String applicationStatus;
  final DateTime submittedAt;
  final String? note;
  final String? jobTitle;
  final FarmJobTaskType? taskType;
  final String? cropType;
  final String? locationText;
  final PickupCoordinates? coordinates;
  final DateTime? workStartDate;
  final DateTime? workEndDate;
  final double? payRate;
  final FarmJobPayUnit? payUnit;
  final String? jobStatus;

  String? get paySummary => (payRate != null && payUnit != null)
      ? '${formatPeso(payRate!)}${payUnit!.suffix}'
      : null;

  String? get dateRangeSummary => (workStartDate != null && workEndDate != null)
      ? formatFarmJobDateRange(workStartDate!, workEndDate!)
      : null;

  factory FarmJobApplication.fromApplicantRow(Map<String, dynamic> row) {
    final rawNote = (row['note'] as String?)?.trim();
    return FarmJobApplication(
      applicationId: (row['application_id'] as num).toInt(),
      jobId: (row['job_id'] as num).toInt(),
      counterpartName: (row['applicant_name'] as String? ?? 'Farmer').trim(),
      applicationStatus: (row['application_status'] as String? ?? 'pending')
          .trim(),
      submittedAt: _parseDateTime(row['submitted_at']),
      note: (rawNote == null || rawNote.isEmpty) ? null : rawNote,
    );
  }

  factory FarmJobApplication.fromMyApplicationRow(Map<String, dynamic> row) {
    final lat = (row['location_lat'] as num?)?.toDouble();
    final lng = (row['location_lng'] as num?)?.toDouble();
    final coords = (lat != null && lng != null && lat.isFinite && lng.isFinite)
        ? PickupCoordinates(lat: lat, lng: lng)
        : null;
    final rawNote = (row['note'] as String?)?.trim();
    final rawCrop = (row['crop_type'] as String?)?.trim();
    return FarmJobApplication(
      applicationId: (row['application_id'] as num).toInt(),
      jobId: (row['job_id'] as num).toInt(),
      counterpartName: (row['poster_name'] as String? ?? 'Farm owner').trim(),
      applicationStatus: (row['application_status'] as String? ?? 'pending')
          .trim(),
      submittedAt: _parseDateTime(row['submitted_at']),
      note: (rawNote == null || rawNote.isEmpty) ? null : rawNote,
      jobTitle: (row['job_title'] as String? ?? '').trim(),
      taskType: FarmJobTaskType.fromDb(row['task_type'] as String?),
      cropType: (rawCrop == null || rawCrop.isEmpty) ? null : rawCrop,
      locationText: (row['location_text'] as String? ?? '').trim(),
      coordinates: coords,
      workStartDate: _parseDateOnly(row['work_start_date']),
      workEndDate: _parseDateOnly(row['work_end_date']),
      payRate: (row['pay_rate'] as num?)?.toDouble(),
      payUnit: FarmJobPayUnit.fromDb(row['pay_unit'] as String?),
      jobStatus: (row['job_status'] as String?)?.trim(),
    );
  }
}

/// A single chat message on a farm job application thread.
@immutable
class FarmJobMessage {
  const FarmJobMessage({
    required this.messageId,
    required this.senderName,
    required this.isMine,
    required this.body,
    required this.createdAt,
  });

  final int messageId;
  final String senderName;
  final bool isMine;
  final String body;
  final DateTime createdAt;

  factory FarmJobMessage.fromMap(Map<String, dynamic> row) {
    return FarmJobMessage(
      messageId: (row['message_id'] as num).toInt(),
      senderName: (row['sender_name'] as String? ?? 'PaDaro user').trim(),
      isMine: row['is_mine'] as bool? ?? false,
      body: (row['body'] as String? ?? '').trim(),
      createdAt: _parseDateTime(row['created_at']),
    );
  }
}

/// Sample farm jobs shown in preview mode and widget tests.
List<FarmJob> sampleFarmJobs() {
  final today = DateTime.now();
  final base = DateTime(today.year, today.month, today.day);
  return [
    FarmJob(
      jobId: 101,
      posterName: 'Mang Tomas Farm',
      title: 'Rice harvest crew needed (4 hectares)',
      description: 'Looking for experienced harvesters for irrigated lowland rice. Morning snacks and drinking water provided on site.',
      taskType: FarmJobTaskType.harvesting,
      cropType: 'Rice',
      locationText: 'Brgy. Casisang, Malaybalay City',
      coordinates: const PickupCoordinates(lat: 8.1492, lng: 125.1341),
      workStartDate: base.add(const Duration(days: 2)),
      workEndDate: base.add(const Duration(days: 4)),
      workersNeeded: 6,
      acceptedCount: 2,
      applicantCount: 3,
      payRate: 550,
      payUnit: FarmJobPayUnit.day,
      jobStatus: 'open',
    ),
    FarmJob(
      jobId: 102,
      posterName: 'Dizon Agro Services',
      title: '4WD tractor operator for land prep',
      description: 'Need a licensed operator for disc plowing and harrowing 5 hectares of corn land. Tractor and fuel are ready.',
      taskType: FarmJobTaskType.equipmentOperator,
      cropType: 'Corn',
      locationText: 'Brgy. Mailag, Valencia City',
      coordinates: const PickupCoordinates(lat: 7.9312, lng: 125.0985),
      workStartDate: base.add(const Duration(days: 1)),
      workEndDate: base.add(const Duration(days: 3)),
      workersNeeded: 1,
      acceptedCount: 0,
      applicantCount: 1,
      payRate: 900,
      payUnit: FarmJobPayUnit.day,
      jobStatus: 'open',
    ),
    FarmJob(
      jobId: 103,
      posterName: 'Lina & Sons Plantation',
      title: 'Corn weeding and fertilizer side-dressing',
      description: 'Manual weeding between rows and basal fertilizer application. Tools provided at the farm gate.',
      taskType: FarmJobTaskType.weeding,
      cropType: 'Corn',
      locationText: 'Brgy. Damilag, Manolo Fortich',
      coordinates: const PickupCoordinates(lat: 8.3521, lng: 124.8576),
      workStartDate: base.add(const Duration(days: 5)),
      workEndDate: base.add(const Duration(days: 7)),
      workersNeeded: 4,
      acceptedCount: 1,
      applicantCount: 1,
      payRate: 2500,
      payUnit: FarmJobPayUnit.hectare,
      jobStatus: 'open',
    ),
    FarmJob(
      jobId: 104,
      posterName: 'Kuya Ben Hauling',
      title: 'Sack hauling from field to highway',
      description: 'Load and stack harvested corn sacks onto forward truck. Paid per sack hauled.',
      taskType: FarmJobTaskType.hauling,
      cropType: 'Corn',
      locationText: 'Brgy. North Poblacion, Maramag',
      workStartDate: base.add(const Duration(days: 3)),
      workEndDate: base.add(const Duration(days: 3)),
      workersNeeded: 3,
      acceptedCount: 0,
      applicantCount: 0,
      payRate: 25,
      payUnit: FarmJobPayUnit.sack,
      jobStatus: 'open',
    ),
  ];
}
