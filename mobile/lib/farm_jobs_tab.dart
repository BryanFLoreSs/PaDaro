import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'farm_job_chat.dart';
import 'farm_jobs_models.dart';
import 'padaro_floating_nav_bar.dart';
import 'padaro_skeleton.dart';
import 'pickup_map.dart';
import 'resident_app_bar.dart';
import 'resident_theme.dart';
import 'resident_ui.dart';

enum _JobsSection { findWork, applications, myPosts }

String _friendlyJobsError(Object error, {required String fallback}) {
  if (error is PostgrestException) {
    final code = error.code;
    final msg = error.message.toLowerCase();
    if (code == 'PGRST202' ||
        code == '42P01' ||
        code == '42883' ||
        msg.contains('schema cache') ||
        msg.contains('could not find the function') ||
        msg.contains('does not exist')) {
      return 'Farm Jobs is not set up on this server yet. Pull to refresh once the database update is applied.';
    }
    if (code == '42501') {
      return 'Your account must be active to use Farm Jobs.';
    }
  }
  return fallback;
}

/// Dedicated Farm Jobs tab for browsing farm work, applying as a farmer,
/// posting jobs, reviewing applicants, and opening participant chat.
class FarmJobsTab extends StatefulWidget {
  const FarmJobsTab({
    super.key,
    required this.client,
    this.isVerified = true,
    this.hasIdDocument = true,
    this.onVerifyId,
    this.appBarActions = const [],
    this.refreshToken = 0,
    this.postJobTrigger = 0,
    this.previewMode = false,
  });

  final SupabaseClient? client;
  final bool isVerified;
  final bool hasIdDocument;
  final VoidCallback? onVerifyId;
  final List<Widget> appBarActions;
  final int refreshToken;
  final int postJobTrigger;
  final bool previewMode;

  @override
  State<FarmJobsTab> createState() => _FarmJobsTabState();
}

class _FarmJobsTabState extends State<FarmJobsTab> {
  final _searchCtrl = TextEditingController();
  Timer? _searchDebounce;

  _JobsSection _section = _JobsSection.findWork;
  FarmJobTaskType? _taskFilter;
  FarmJobPayUnit? _payUnitFilter;

  bool _loadingJobs = true;
  bool _loadingApps = false;
  bool _loadingPosts = false;
  bool _busyAction = false;
  String? _error;

  List<FarmJob> _jobs = const [];
  List<FarmJobApplication> _myApplications = const [];
  List<FarmJob> _myPosts = const [];

  @override
  void initState() {
    super.initState();
    if (widget.previewMode) {
      _jobs = sampleFarmJobs();
      _loadingJobs = false;
    } else {
      _loadBrowseJobs();
    }
    if (widget.postJobTrigger > 0) {
      _section = _JobsSection.myPosts;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openPostJobSheet();
      });
    }
  }

  @override
  void didUpdateWidget(covariant FarmJobsTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.previewMode && oldWidget.refreshToken != widget.refreshToken) {
      _refreshActiveSection();
    }
    if (oldWidget.postJobTrigger != widget.postJobTrigger) {
      setState(() => _section = _JobsSection.myPosts);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openPostJobSheet();
      });
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _refreshActiveSection() async {
    switch (_section) {
      case _JobsSection.findWork:
        await _loadBrowseJobs();
      case _JobsSection.applications:
        await _loadMyApplications();
      case _JobsSection.myPosts:
        await _loadMyPosts();
    }
  }

  void _switchSection(_JobsSection next) {
    if (_section == next) return;
    setState(() {
      _section = next;
      _error = null;
    });
    if (widget.previewMode) return;
    switch (next) {
      case _JobsSection.findWork:
        _loadBrowseJobs();
      case _JobsSection.applications:
        _loadMyApplications();
      case _JobsSection.myPosts:
        _loadMyPosts();
    }
  }

  Future<void> _loadBrowseJobs() async {
    if (widget.previewMode) {
      setState(() => _loadingJobs = false);
      return;
    }
    setState(() {
      _loadingJobs = true;
      _error = null;
    });
    try {
      final raw = await widget.client!.rpc(
        'browse_farm_jobs',
        params: {
          'search_text': _searchCtrl.text.trim(),
          'target_task_type': _taskFilter?.dbValue,
          'target_pay_unit': _payUnitFilter?.dbValue,
          'from_date': null,
        },
      );
      if (!mounted) return;
      final list = (raw as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(FarmJob.fromMap)
          .toList();
      setState(() {
        _jobs = list;
        _loadingJobs = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadingJobs = false;
        _error = _friendlyJobsError(
          error,
          fallback:
              'Could not load farm jobs. Check your connection and try again.',
        );
      });
    }
  }

  Future<void> _loadMyApplications() async {
    if (widget.previewMode) return;
    setState(() {
      _loadingApps = true;
      _error = null;
    });
    try {
      final raw = await widget.client!.rpc('list_my_farm_job_applications');
      if (!mounted) return;
      final list = (raw as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(FarmJobApplication.fromMyApplicationRow)
          .toList();
      setState(() {
        _myApplications = list;
        _loadingApps = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadingApps = false;
        _error = _friendlyJobsError(
          error,
          fallback: 'Could not load your applications. Check your connection and try again.',
        );
      });
    }
  }

  Future<void> _loadMyPosts() async {
    if (widget.previewMode) return;
    setState(() {
      _loadingPosts = true;
      _error = null;
    });
    try {
      final raw = await widget.client!.rpc('list_my_posted_farm_jobs');
      if (!mounted) return;
      final list = (raw as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map((row) => FarmJob.fromMap(row, forceMine: true))
          .toList();
      setState(() {
        _myPosts = list;
        _loadingPosts = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadingPosts = false;
        _error = _friendlyJobsError(
          error,
          fallback: 'Could not load your posted jobs. Check your connection and try again.',
        );
      });
    }
  }

  void _onSearchChanged(String _) {
    if (widget.previewMode) {
      setState(() {});
      return;
    }
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 280), _loadBrowseJobs);
  }

  bool get _activeSectionHasItems => switch (_section) {
    _JobsSection.findWork => _visibleBrowseJobs.isNotEmpty,
    _JobsSection.applications => _myApplications.isNotEmpty,
    _JobsSection.myPosts => _myPosts.isNotEmpty,
  };

  List<FarmJob> get _visibleBrowseJobs {
    if (!widget.previewMode) return _jobs;
    final query = _searchCtrl.text.trim().toLowerCase();
    return _jobs.where((job) {
      if (_taskFilter != null && job.taskType != _taskFilter) return false;
      if (_payUnitFilter != null && job.payUnit != _payUnitFilter) return false;
      if (query.isEmpty) return true;
      final haystack = [
        job.title,
        job.description,
        job.cropType ?? '',
        job.locationText,
        job.taskType.label,
      ].join(' ').toLowerCase();
      return haystack.contains(query);
    }).toList();
  }

  void _showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _openPostJobSheet() async {
    if (!widget.isVerified) {
      _promptVerification('Verify your ID before posting a farm job.');
      return;
    }
    final created = await showModalBottomSheet<FarmJob>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => PostFarmJobSheet(
        client: widget.client,
        previewMode: widget.previewMode,
      ),
    );
    if (created == null || !mounted) return;
    if (widget.previewMode) {
      setState(() {
        _myPosts = [created, ..._myPosts];
        _jobs = [created, ..._jobs];
        _section = _JobsSection.myPosts;
      });
      _showMessage('Sample job "${created.title}" posted.');
      return;
    }
    setState(() => _section = _JobsSection.myPosts);
    await _loadMyPosts();
    _showMessage('Farm job posted.');
  }

  void _promptVerification(String message) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Verification required'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Later'),
          ),
          if (widget.onVerifyId != null)
            FilledButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                widget.onVerifyId!();
              },
              child: Text(
                widget.hasIdDocument ? 'Check ID status' : 'Verify ID',
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _openJobDetails(FarmJob job) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) {
        return _FarmJobDetailSheet(
          job: job,
          isVerified: widget.isVerified,
          onVerifyId: () {
            Navigator.of(sheetContext).pop();
            widget.onVerifyId?.call();
          },
          onDirections: job.coordinates == null
              ? null
              : () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => PickupDirectionsScreen(
                        pickup: job.coordinates!,
                        itemTitle: job.title,
                        pickupLandmark: job.locationText,
                        isOwnerPreview: job.isMine,
                      ),
                    ),
                  );
                },
          onApply: (note) async {
            final ok = await _applyToJob(job, note);
            if (ok && sheetContext.mounted) {
              Navigator.of(sheetContext).pop();
            }
          },
          onOpenChat: job.myApplicationId == null || widget.client == null
              ? null
              : () {
                  Navigator.of(sheetContext).pop();
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => FarmJobChatScreen(
                        client: widget.client!,
                        applicationId: job.myApplicationId!,
                        jobTitle: job.title,
                        counterpartName: job.posterName,
                        applicationStatus: job.myApplicationStatus,
                        paySummary: job.paySummary,
                        locationText: job.locationText,
                      ),
                    ),
                  );
                },
        );
      },
    );
  }

  Future<bool> _applyToJob(FarmJob job, String note) async {
    if (!widget.isVerified) {
      _promptVerification('Verify your ID before applying to farm jobs.');
      return false;
    }
    if (_busyAction) return false;
    setState(() => _busyAction = true);
    try {
      if (widget.previewMode) {
        final nextAppId = DateTime.now().millisecondsSinceEpoch;
        final app = FarmJobApplication(
          applicationId: nextAppId,
          jobId: job.jobId,
          counterpartName: job.posterName,
          applicationStatus: 'pending',
          submittedAt: DateTime.now(),
          note: note.trim().isEmpty ? null : note.trim(),
          jobTitle: job.title,
          taskType: job.taskType,
          cropType: job.cropType,
          locationText: job.locationText,
          coordinates: job.coordinates,
          workStartDate: job.workStartDate,
          workEndDate: job.workEndDate,
          payRate: job.payRate,
          payUnit: job.payUnit,
          jobStatus: job.jobStatus,
        );
        setState(() {
          _myApplications = [app, ..._myApplications];
          _jobs = [
            for (final item in _jobs)
              if (item.jobId == job.jobId)
                item.copyWith(
                  myApplicationId: nextAppId,
                  myApplicationStatus: 'pending',
                  applicantCount: item.applicantCount + 1,
                )
              else
                item,
          ];
          _busyAction = false;
        });
        _showMessage('Application sent (sample preview).');
        return true;
      }

      await widget.client!.rpc(
        'apply_to_farm_job',
        params: {
          'target_job_id': job.jobId,
          'application_note': note.trim().isEmpty ? null : note.trim(),
        },
      );
      if (!mounted) return false;
      setState(() => _busyAction = false);
      await _loadBrowseJobs();
      _showMessage('Application submitted.');
      return true;
    } catch (error) {
      if (!mounted) return false;
      setState(() => _busyAction = false);
      _showMessage('Could not apply: $error');
      return false;
    }
  }

  Future<void> _withdrawApplication(FarmJobApplication app) async {
    if (_busyAction) return;
    setState(() => _busyAction = true);
    try {
      if (widget.previewMode) {
        setState(() {
          _myApplications = _myApplications
              .where((item) => item.applicationId != app.applicationId)
              .toList();
          _jobs = [
            for (final item in _jobs)
              if (item.jobId == app.jobId)
                item.copyWith(myApplicationStatus: 'withdrawn')
              else
                item,
          ];
          _busyAction = false;
        });
        _showMessage('Application withdrawn.');
        return;
      }

      await widget.client!.rpc(
        'withdraw_farm_job_application',
        params: {'target_application_id': app.applicationId},
      );
      if (!mounted) return;
      setState(() => _busyAction = false);
      await _loadMyApplications();
      _showMessage('Application withdrawn.');
    } catch (error) {
      if (!mounted) return;
      setState(() => _busyAction = false);
      _showMessage('Could not withdraw: $error');
    }
  }

  Future<void> _updateJobStatus(FarmJob job, String nextStatus) async {
    if (_busyAction) return;
    setState(() => _busyAction = true);
    try {
      if (widget.previewMode) {
        setState(() {
          _myPosts = [
            for (final item in _myPosts)
              if (item.jobId == job.jobId)
                item.copyWith(jobStatus: nextStatus)
              else
                item,
          ];
          _busyAction = false;
        });
        _showMessage('Job marked as $nextStatus.');
        return;
      }

      await widget.client!.rpc(
        'update_farm_job_status',
        params: {'target_job_id': job.jobId, 'next_status': nextStatus},
      );
      if (!mounted) return;
      setState(() => _busyAction = false);
      await _loadMyPosts();
      _showMessage('Job marked as $nextStatus.');
    } catch (error) {
      if (!mounted) return;
      setState(() => _busyAction = false);
      _showMessage('Could not update job: $error');
    }
  }

  Future<void> _openApplicantsSheet(FarmJob job) async {
    if (widget.previewMode) {
      _showMessage('Applicants list is available when signed in.');
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => _ApplicantsSheet(
        client: widget.client!,
        job: job,
        onChanged: _loadMyPosts,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final bottomPad = PadaroFloatingNavBar.scrollClearance(context);

    return Scaffold(
      appBar: ResidentAppBar(
        title: 'Farm Jobs',
        titleWidget: Row(
          children: [
            const ResidentBrandMark(size: 28),
            const SizedBox(width: PadaroSpace.sm),
            Expanded(
              child: Text(
                'Farm Jobs',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleLarge,
              ),
            ),
          ],
        ),
        actions: widget.appBarActions,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              PadaroSpace.lg,
              PadaroSpace.sm,
              PadaroSpace.lg,
              PadaroSpace.sm,
            ),
            child: PadaroSegmentedNav<_JobsSection>(
              selected: _section,
              onChanged: _switchSection,
              segments: const [
                PadaroNavSegment(
                  value: _JobsSection.findWork,
                  label: 'Find work',
                ),
                PadaroNavSegment(
                  value: _JobsSection.applications,
                  label: 'Applied',
                  semanticLabel: 'Applications',
                ),
                PadaroNavSegment(
                  value: _JobsSection.myPosts,
                  label: 'My posts',
                ),
              ],
            ),
          ),
          if (_error != null && _activeSectionHasItems)
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: PadaroSpace.lg,
                vertical: PadaroSpace.xs,
              ),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(PadaroSpace.md),
                decoration: BoxDecoration(
                  color: colors.errorContainer.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(PadaroRadius.md),
                ),
                child: Text(
                  _error!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.error,
                  ),
                ),
              ),
            ),
          Expanded(
            child: switch (_section) {
              _JobsSection.findWork => _buildFindWork(context, bottomPad),
              _JobsSection.applications => _buildApplications(
                context,
                bottomPad,
              ),
              _JobsSection.myPosts => _buildMyPosts(context, bottomPad),
            },
          ),
        ],
      ),
    );
  }

  Widget _buildFindWork(BuildContext context, double bottomPad) {
    final jobs = _visibleBrowseJobs;
    return RefreshIndicator(
      onRefresh: _loadBrowseJobs,
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          PadaroSpace.lg,
          PadaroSpace.xs,
          PadaroSpace.lg,
          bottomPad,
        ),
        children: [
          TextField(
            controller: _searchCtrl,
            onChanged: _onSearchChanged,
            decoration: InputDecoration(
              hintText: 'Search crop, task, or barangay…',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _searchCtrl.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      onPressed: () {
                        _searchCtrl.clear();
                        _onSearchChanged('');
                      },
                      icon: const Icon(Icons.close_rounded),
                    ),
            ),
          ),
          const SizedBox(height: PadaroSpace.sm),
          PadaroFilterBar(
            runSpacing: PadaroSpace.xs,
            children: [
              PadaroFilterChip(
                label: 'All tasks',
                selected: _taskFilter == null,
                onTap: () {
                  setState(() => _taskFilter = null);
                  if (!widget.previewMode) _loadBrowseJobs();
                },
              ),
              for (final task in FarmJobTaskType.values)
                PadaroFilterChip(
                  icon: task.icon,
                  label: task.label,
                  selected: _taskFilter == task,
                  onTap: () {
                    setState(
                      () => _taskFilter = _taskFilter == task ? null : task,
                    );
                    if (!widget.previewMode) _loadBrowseJobs();
                  },
                ),
              PopupMenuButton<int>(
                tooltip: 'Filter by pay unit',
                onSelected: (value) {
                  final next = value < 0 ? null : FarmJobPayUnit.values[value];
                  if (_payUnitFilter == next) return;
                  setState(() => _payUnitFilter = next);
                  if (!widget.previewMode) _loadBrowseJobs();
                },
                itemBuilder: (_) => [
                  const PopupMenuItem<int>(value: -1, child: Text('Any pay')),
                  for (var i = 0; i < FarmJobPayUnit.values.length; i++)
                    PopupMenuItem<int>(
                      value: i,
                      child: Text(FarmJobPayUnit.values[i].label),
                    ),
                ],
                child: Semantics(
                  button: true,
                  label: 'Pay filter: ${_payUnitFilter?.label ?? 'Any pay'}',
                  child: ExcludeSemantics(
                    child: PadaroFilterChip(
                      label: _payUnitFilter?.label ?? 'Any pay',
                      icon: Icons.payments_outlined,
                      trailingIcon: Icons.keyboard_arrow_down_rounded,
                      selected: _payUnitFilter != null,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: PadaroSpace.md),
          if (_loadingJobs)
            const PadaroSkeletonList(
              count: 3,
              scrollable: false,
              padding: EdgeInsets.zero,
            )
          else if (_error != null && jobs.isEmpty)
            PadaroStateMessage(
              icon: Icons.cloud_off_rounded,
              tone: PadaroTone.danger,
              title: 'Farm Jobs unavailable',
              message: _error!,
              actionLabel: 'Retry',
              onAction: _loadBrowseJobs,
            )
          else if (jobs.isEmpty)
            PadaroStateMessage(
              icon: Icons.agriculture_outlined,
              title: 'No matching farm jobs',
              message: 'Try clearing your filters or post a farm job if you need help on your farm.',
              actionLabel: 'Post a farm job',
              onAction: _openPostJobSheet,
            )
          else
            for (final job in jobs) ...[
              _FarmJobCard(job: job, onTap: () => _openJobDetails(job)),
              const SizedBox(height: PadaroSpace.md),
            ],
        ],
      ),
    );
  }

  Widget _buildApplications(BuildContext context, double bottomPad) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return RefreshIndicator(
      onRefresh: _loadMyApplications,
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          PadaroSpace.lg,
          PadaroSpace.sm,
          PadaroSpace.lg,
          bottomPad,
        ),
        children: [
          if (_loadingApps)
            const PadaroSkeletonList(
              count: 3,
              scrollable: false,
              padding: EdgeInsets.zero,
            )
          else if (_error != null && _myApplications.isEmpty)
            PadaroStateMessage(
              icon: Icons.cloud_off_rounded,
              tone: PadaroTone.danger,
              title: 'Applications unavailable',
              message: _error!,
              actionLabel: 'Retry',
              onAction: _loadMyApplications,
            )
          else if (_myApplications.isEmpty)
            PadaroStateMessage(
              icon: Icons.work_outline_rounded,
              title: 'No job applications yet',
              message: 'Browse open cultivating, harvesting, or operator jobs and send an application.',
              actionLabel: 'Browse jobs',
              onAction: () => _switchSection(_JobsSection.findWork),
            )
          else
            for (final app in _myApplications) ...[
              Container(
                padding: const EdgeInsets.all(PadaroSpace.md + 2),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(PadaroRadius.lg),
                  border: Border.all(
                    color: colors.outlineVariant.withValues(alpha: 0.85),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            app.jobTitle ?? 'Farm job',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: PadaroSpace.sm),
                        _applicationStatusChip(app.applicationStatus),
                      ],
                    ),
                    const SizedBox(height: PadaroSpace.xs),
                    Text(
                      [
                        app.counterpartName,
                        if (app.paySummary != null) app.paySummary!,
                        if (app.dateRangeSummary != null) app.dateRangeSummary!,
                      ].join(' · '),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    if (app.locationText != null &&
                        app.locationText!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(
                            Icons.location_on_outlined,
                            size: 14,
                            color: colors.onSurfaceVariant,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              app.locationText!,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (app.note != null) ...[
                      const SizedBox(height: PadaroSpace.sm),
                      Text(
                        'Your note: "${app.note!}"',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                    const SizedBox(height: PadaroSpace.md),
                    Row(
                      children: [
                        if (widget.client != null)
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => FarmJobChatScreen(
                                      client: widget.client!,
                                      applicationId: app.applicationId,
                                      jobTitle: app.jobTitle ?? 'Farm job',
                                      counterpartName: app.counterpartName,
                                      applicationStatus: app.applicationStatus,
                                      paySummary: app.paySummary,
                                      locationText: app.locationText,
                                    ),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.chat_bubble_outline),
                              label: const Text('Chat'),
                            ),
                          ),
                        if (app.applicationStatus == 'pending') ...[
                          if (widget.client != null)
                            const SizedBox(width: PadaroSpace.sm),
                          Expanded(
                            child: TextButton(
                              onPressed: _busyAction
                                  ? null
                                  : () => _withdrawApplication(app),
                              child: const Text('Withdraw'),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: PadaroSpace.md),
            ],
        ],
      ),
    );
  }

  Widget _buildMyPosts(BuildContext context, double bottomPad) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return RefreshIndicator(
      onRefresh: _loadMyPosts,
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          PadaroSpace.lg,
          PadaroSpace.sm,
          PadaroSpace.lg,
          bottomPad,
        ),
        children: [
          if (_loadingPosts)
            const PadaroSkeletonList(
              count: 3,
              scrollable: false,
              padding: EdgeInsets.zero,
            )
          else if (_error != null && _myPosts.isEmpty)
            PadaroStateMessage(
              icon: Icons.cloud_off_rounded,
              tone: PadaroTone.danger,
              title: 'Job posts unavailable',
              message: _error!,
              actionLabel: 'Retry',
              onAction: _loadMyPosts,
            )
          else if (_myPosts.isEmpty)
            PadaroStateMessage(
              icon: Icons.post_add_rounded,
              title: 'No posted farm jobs yet',
              message: 'Need harvesters, planters, or an equipment operator? Post a job so nearby farmers can apply.',
              actionLabel: 'Post a farm job',
              onAction: _openPostJobSheet,
            )
          else ...[
            PadaroSectionHeader(
              'Your job posts',
              trailing: FilledButton.icon(
                onPressed: _openPostJobSheet,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: PadaroSpace.md,
                    vertical: PadaroSpace.sm,
                  ),
                ),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Post a farm job'),
              ),
            ),
            const SizedBox(height: PadaroSpace.sm),
            for (final job in _myPosts) ...[
              Container(
                padding: const EdgeInsets.all(PadaroSpace.md + 2),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(PadaroRadius.lg),
                  border: Border.all(
                    color: colors.outlineVariant.withValues(alpha: 0.85),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            job.title,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: PadaroSpace.sm),
                        _jobStatusChip(job),
                      ],
                    ),
                    const SizedBox(height: PadaroSpace.xs),
                    Text(
                      '${job.taskType.label} · ${job.paySummary} · ${job.dateRangeSummary}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: PadaroSpace.xs),
                    Text(
                      'Hired: ${job.acceptedCount}/${job.workersNeeded} · ${job.applicantCount} total applicants',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: colors.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (job.moderationStatus != 'approved' &&
                        job.moderationNotes != null &&
                        job.moderationNotes!.isNotEmpty) ...[
                      const SizedBox(height: PadaroSpace.xs),
                      Text(
                        'Moderator note: ${job.moderationNotes!}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.error,
                        ),
                      ),
                    ],
                    const SizedBox(height: PadaroSpace.md),
                    Wrap(
                      spacing: PadaroSpace.sm,
                      runSpacing: PadaroSpace.xs,
                      children: [
                        FilledButton.tonalIcon(
                          onPressed: () => _openApplicantsSheet(job),
                          icon: const Icon(Icons.people_outline_rounded),
                          label: Text(
                            job.pendingCount > 0
                                ? 'Applicants (${job.pendingCount} new)'
                                : 'Applicants (${job.applicantCount})',
                          ),
                        ),
                        if (job.jobStatus == 'open')
                          OutlinedButton(
                            onPressed: _busyAction
                                ? null
                                : () => _updateJobStatus(job, 'closed'),
                            child: const Text('Close'),
                          )
                        else if (job.jobStatus == 'closed' ||
                            job.jobStatus == 'filled')
                          OutlinedButton(
                            onPressed: _busyAction
                                ? null
                                : () => _updateJobStatus(job, 'open'),
                            child: const Text('Reopen'),
                          ),
                        if (job.jobStatus != 'cancelled')
                          TextButton(
                            onPressed: _busyAction
                                ? null
                                : () => _updateJobStatus(job, 'cancelled'),
                            child: const Text('Cancel'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: PadaroSpace.md),
            ],
          ],
        ],
      ),
    );
  }
}

PadaroStatusChip _applicationStatusChip(String status) {
  return switch (status) {
    'accepted' => const PadaroStatusChip(
      label: 'Accepted',
      tone: PadaroTone.success,
    ),
    'declined' => const PadaroStatusChip(
      label: 'Declined',
      tone: PadaroTone.danger,
    ),
    'withdrawn' => const PadaroStatusChip(
      label: 'Withdrawn',
      tone: PadaroTone.neutral,
    ),
    _ => const PadaroStatusChip(label: 'Pending', tone: PadaroTone.attention),
  };
}

PadaroStatusChip _jobStatusChip(FarmJob job) {
  if (job.moderationStatus == 'removed') {
    return const PadaroStatusChip(label: 'Removed', tone: PadaroTone.danger);
  }
  if (job.moderationStatus == 'flagged') {
    return const PadaroStatusChip(label: 'Flagged', tone: PadaroTone.attention);
  }
  return switch (job.jobStatus) {
    'filled' => const PadaroStatusChip(label: 'Filled', tone: PadaroTone.info),
    'closed' => const PadaroStatusChip(
      label: 'Closed',
      tone: PadaroTone.neutral,
    ),
    'cancelled' => const PadaroStatusChip(
      label: 'Cancelled',
      tone: PadaroTone.danger,
    ),
    _ => const PadaroStatusChip(label: 'Open', tone: PadaroTone.success),
  };
}

class _FarmJobCard extends StatelessWidget {
  const _FarmJobCard({required this.job, required this.onTap});

  final FarmJob job;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final spots = job.spotsRemaining;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(PadaroRadius.lg),
      child: Container(
        padding: const EdgeInsets.all(PadaroSpace.md + 2),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(PadaroRadius.lg),
          border: Border.all(
            color: colors.outlineVariant.withValues(alpha: 0.85),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                PadaroStatusChip(
                  label: job.taskType.label,
                  icon: job.taskType.icon,
                  tone: PadaroTone.info,
                ),
                if (job.cropType != null) ...[
                  const SizedBox(width: PadaroSpace.xs),
                  PadaroStatusChip(
                    label: job.cropType!,
                    icon: Icons.eco_outlined,
                    tone: PadaroTone.neutral,
                  ),
                ],
                const Spacer(),
                Text(
                  job.paySummary,
                  style: PadaroTextStyles.numeric(
                    theme.textTheme.titleSmall?.copyWith(
                      color: colors.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: PadaroSpace.sm),
            Text(
              job.title,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: PadaroSpace.xs),
            Text(
              job.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: PadaroSpace.sm),
            Row(
              children: [
                Icon(
                  Icons.location_on_outlined,
                  size: 15,
                  color: colors.onSurfaceVariant,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    job.locationText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(
                  Icons.calendar_today_outlined,
                  size: 14,
                  color: colors.onSurfaceVariant,
                ),
                const SizedBox(width: 4),
                Text(
                  job.dateRangeSummary,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const Spacer(),
                Text(
                  '$spots ${spots == 1 ? 'spot' : 'spots'} left',
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colors.onSurface,
                  ),
                ),
              ],
            ),
            const SizedBox(height: PadaroSpace.xs),
            Row(
              children: [
                Text(
                  'Posted by ${job.posterName}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const Spacer(),
                if (job.isMine)
                  const PadaroStatusChip(
                    label: 'Your post',
                    tone: PadaroTone.neutral,
                  )
                else if (job.myApplicationStatus != null &&
                    job.myApplicationStatus != 'withdrawn')
                  _applicationStatusChip(job.myApplicationStatus!),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _FarmJobDetailSheet extends StatefulWidget {
  const _FarmJobDetailSheet({
    required this.job,
    required this.isVerified,
    required this.onVerifyId,
    required this.onApply,
    this.onDirections,
    this.onOpenChat,
  });

  final FarmJob job;
  final bool isVerified;
  final VoidCallback onVerifyId;
  final Future<void> Function(String note) onApply;
  final VoidCallback? onDirections;
  final VoidCallback? onOpenChat;

  @override
  State<_FarmJobDetailSheet> createState() => _FarmJobDetailSheetState();
}

class _FarmJobDetailSheetState extends State<_FarmJobDetailSheet> {
  final _noteCtrl = TextEditingController();
  bool _submitting = false;

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final job = widget.job;
    final alreadyApplied =
        job.myApplicationStatus != null &&
        job.myApplicationStatus != 'withdrawn';

    return Padding(
      padding: EdgeInsets.fromLTRB(
        PadaroSpace.lg,
        0,
        PadaroSpace.lg,
        MediaQuery.viewInsetsOf(context).bottom + PadaroSpace.lg,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: PadaroSpace.xs,
              runSpacing: PadaroSpace.xs,
              children: [
                PadaroStatusChip(
                  label: job.taskType.label,
                  icon: job.taskType.icon,
                  tone: PadaroTone.info,
                ),
                if (job.cropType != null)
                  PadaroStatusChip(
                    label: job.cropType!,
                    icon: Icons.eco_outlined,
                    tone: PadaroTone.neutral,
                  ),
                PadaroStatusChip(
                  label: job.paySummary,
                  icon: Icons.payments_outlined,
                  tone: PadaroTone.success,
                ),
              ],
            ),
            const SizedBox(height: PadaroSpace.md),
            Text(
              job.title,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: PadaroSpace.xs),
            Text(
              'Posted by ${job.posterName} · ${job.spotsRemaining} of ${job.workersNeeded} spots open',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: PadaroSpace.md),
            Text(job.description, style: theme.textTheme.bodyMedium),
            const SizedBox(height: PadaroSpace.md),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(PadaroSpace.md),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(PadaroRadius.md),
                border: Border.all(
                  color: colors.outlineVariant.withValues(alpha: 0.85),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.location_on_outlined, size: 18),
                      const SizedBox(width: PadaroSpace.xs),
                      Expanded(
                        child: Text(
                          job.locationText,
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: PadaroSpace.xs),
                  Row(
                    children: [
                      const Icon(Icons.calendar_today_outlined, size: 16),
                      const SizedBox(width: PadaroSpace.xs),
                      Text(
                        job.dateRangeSummary,
                        style: theme.textTheme.bodyMedium,
                      ),
                    ],
                  ),
                  if (widget.onDirections != null) ...[
                    const SizedBox(height: PadaroSpace.sm),
                    OutlinedButton.icon(
                      onPressed: widget.onDirections,
                      icon: const Icon(Icons.map_outlined),
                      label: const Text('View farm pin & directions'),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: PadaroSpace.lg),
            if (job.isMine)
              const PadaroStatusChip(
                label: 'This is your job posting',
                tone: PadaroTone.neutral,
              )
            else if (alreadyApplied) ...[
              Row(
                children: [
                  _applicationStatusChip(job.myApplicationStatus!),
                  const SizedBox(width: PadaroSpace.sm),
                  if (widget.onOpenChat != null)
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: widget.onOpenChat,
                        icon: const Icon(Icons.chat_bubble_outline),
                        label: const Text('Message poster'),
                      ),
                    ),
                ],
              ),
            ] else if (!widget.isVerified) ...[
              FilledButton.icon(
                onPressed: widget.onVerifyId,
                icon: const Icon(Icons.verified_user_outlined),
                label: const Text('Verify ID to apply'),
              ),
            ] else ...[
              TextField(
                controller: _noteCtrl,
                maxLines: 2,
                maxLength: 1000,
                decoration: const InputDecoration(
                  labelText: 'Note to farm owner (optional)',
                  hintText: 'Share your experience, tools, or availability…',
                ),
              ),
              const SizedBox(height: PadaroSpace.sm),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _submitting
                      ? null
                      : () async {
                          setState(() => _submitting = true);
                          await widget.onApply(_noteCtrl.text);
                          if (mounted) setState(() => _submitting = false);
                        },
                  child: Text(
                    _submitting ? 'Submitting…' : 'Apply for this job',
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Bottom sheet form for posting a new farm job.
class PostFarmJobSheet extends StatefulWidget {
  const PostFarmJobSheet({
    super.key,
    required this.client,
    this.previewMode = false,
  });

  final SupabaseClient? client;
  final bool previewMode;

  @override
  State<PostFarmJobSheet> createState() => _PostFarmJobSheetState();
}

class _PostFarmJobSheetState extends State<PostFarmJobSheet> {
  final _formKey = GlobalKey<FormState>();
  final _titleCtrl = TextEditingController();
  final _cropCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _locationCtrl = TextEditingController();
  final _workersCtrl = TextEditingController(text: '1');
  final _payRateCtrl = TextEditingController();

  FarmJobTaskType _taskType = FarmJobTaskType.harvesting;
  FarmJobPayUnit _payUnit = FarmJobPayUnit.day;
  PickupCoordinates? _pin;
  late DateTime _startDate;
  late DateTime _endDate;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _startDate = DateTime(now.year, now.month, now.day);
    _endDate = _startDate;
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _cropCtrl.dispose();
    _descCtrl.dispose();
    _locationCtrl.dispose();
    _workersCtrl.dispose();
    _payRateCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDates() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showDateRangePicker(
      context: context,
      firstDate: today,
      lastDate: today.add(const Duration(days: 365)),
      initialDateRange: DateTimeRange(start: _startDate, end: _endDate),
    );
    if (picked != null && mounted) {
      setState(() {
        _startDate = picked.start;
        _endDate = picked.end;
      });
    }
  }

  String _isoDate(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  Future<void> _submit() async {
    if (_submitting) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final workers = int.tryParse(_workersCtrl.text.trim());
    final payRate = double.tryParse(_payRateCtrl.text.trim());
    if (workers == null || workers < 1 || workers > 200) {
      setState(() => _error = 'Enter between 1 and 200 workers.');
      return;
    }
    if (payRate == null || payRate <= 0) {
      setState(() => _error = 'Enter a pay rate greater than zero.');
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    if (widget.previewMode) {
      final created = FarmJob(
        jobId: DateTime.now().millisecondsSinceEpoch,
        posterName: 'You',
        title: _titleCtrl.text.trim(),
        description: _descCtrl.text.trim(),
        taskType: _taskType,
        cropType: _cropCtrl.text.trim().isEmpty ? null : _cropCtrl.text.trim(),
        locationText: _locationCtrl.text.trim(),
        coordinates: _pin,
        workStartDate: _startDate,
        workEndDate: _endDate,
        workersNeeded: workers,
        payRate: payRate,
        payUnit: _payUnit,
        jobStatus: 'open',
        isMine: true,
      );
      if (mounted) Navigator.of(context).pop(created);
      return;
    }

    try {
      final rawId = await widget.client!.rpc(
        'create_farm_job',
        params: {
          'job_title': _titleCtrl.text.trim(),
          'job_description': _descCtrl.text.trim(),
          'job_task_type': _taskType.dbValue,
          'job_crop_type': _cropCtrl.text.trim().isEmpty
              ? null
              : _cropCtrl.text.trim(),
          'job_location_text': _locationCtrl.text.trim(),
          'job_work_start_date': _isoDate(_startDate),
          'job_work_end_date': _isoDate(_endDate),
          'job_workers_needed': workers,
          'job_pay_rate': payRate,
          'job_pay_unit': _payUnit.dbValue,
          'job_location_lat': _pin?.lat,
          'job_location_lng': _pin?.lng,
        },
      );
      if (!mounted) return;
      final created = FarmJob(
        jobId: (rawId as num).toInt(),
        posterName: 'You',
        title: _titleCtrl.text.trim(),
        description: _descCtrl.text.trim(),
        taskType: _taskType,
        cropType: _cropCtrl.text.trim().isEmpty ? null : _cropCtrl.text.trim(),
        locationText: _locationCtrl.text.trim(),
        coordinates: _pin,
        workStartDate: _startDate,
        workEndDate: _endDate,
        workersNeeded: workers,
        payRate: payRate,
        payUnit: _payUnit,
        jobStatus: 'open',
        isMine: true,
      );
      Navigator.of(context).pop(created);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = 'Could not post farm job: $error';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        PadaroSpace.lg,
        0,
        PadaroSpace.lg,
        MediaQuery.viewInsetsOf(context).bottom + PadaroSpace.lg,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Post a farm job',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: PadaroSpace.xs),
              Text(
                'Find farmers or equipment operators for cultivating, planting, weeding, harvesting, or hauling.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: PadaroSpace.md),
              Text(
                'Task type',
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: PadaroSpace.xs),
              Wrap(
                spacing: PadaroSpace.xs,
                runSpacing: PadaroSpace.xs,
                children: [
                  for (final task in FarmJobTaskType.values)
                    ChoiceChip(
                      avatar: Icon(task.icon, size: 16),
                      label: Text(task.label),
                      selected: _taskType == task,
                      onSelected: (_) => setState(() => _taskType = task),
                    ),
                ],
              ),
              const SizedBox(height: PadaroSpace.md),
              TextFormField(
                controller: _titleCtrl,
                maxLength: 120,
                decoration: const InputDecoration(
                  labelText: 'Job title',
                  hintText: 'e.g., Rice harvest crew needed (3 hectares)',
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Enter a job title.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: PadaroSpace.sm),
              TextFormField(
                controller: _cropCtrl,
                maxLength: 80,
                decoration: const InputDecoration(
                  labelText: 'Crop type (optional)',
                  hintText: 'e.g., Rice, Corn, Sugarcane, Pineapple',
                ),
              ),
              const SizedBox(height: PadaroSpace.sm),
              TextFormField(
                controller: _descCtrl,
                maxLines: 3,
                maxLength: 2000,
                decoration: const InputDecoration(
                  labelText: 'Work details',
                  hintText: 'Describe the field area, schedule, tools provided, and expectations.',
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Describe the farm work needed.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: PadaroSpace.sm),
              TextFormField(
                controller: _locationCtrl,
                maxLength: 200,
                decoration: const InputDecoration(
                  labelText: 'Farm location / barangay',
                  hintText: 'e.g., Brgy. Casisang, Malaybalay City',
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Enter the farm location.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: PadaroSpace.xs),
              PickupPinField(
                coordinates: _pin,
                enabled: !_submitting,
                onChanged: (coords) => setState(() => _pin = coords),
                onSuggestedLandmark: (landmark) {
                  if (_locationCtrl.text.trim().isEmpty) {
                    _locationCtrl.text = landmark;
                  }
                },
              ),
              const SizedBox(height: PadaroSpace.md),
              OutlinedButton.icon(
                onPressed: _submitting ? null : _pickDates,
                icon: const Icon(Icons.date_range_outlined),
                label: Text(
                  'Work dates: ${formatFarmJobDateRange(_startDate, _endDate)}',
                ),
              ),
              const SizedBox(height: PadaroSpace.md),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _workersCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Workers needed',
                      ),
                      validator: (value) {
                        final parsed = int.tryParse((value ?? '').trim());
                        if (parsed == null || parsed < 1 || parsed > 200) {
                          return '1–200';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: PadaroSpace.md),
                  Expanded(
                    child: TextFormField(
                      controller: _payRateCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Pay rate (₱)',
                        hintText: 'e.g., 550',
                      ),
                      validator: (value) {
                        final parsed = double.tryParse((value ?? '').trim());
                        if (parsed == null || parsed <= 0) {
                          return 'Enter > 0';
                        }
                        return null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: PadaroSpace.md),
              Text(
                'Pay unit',
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: PadaroSpace.xs),
              Wrap(
                spacing: PadaroSpace.xs,
                children: [
                  for (final unit in FarmJobPayUnit.values)
                    ChoiceChip(
                      label: Text(unit.label),
                      selected: _payUnit == unit,
                      onSelected: (_) => setState(() => _payUnit = unit),
                    ),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: PadaroSpace.sm),
                Text(
                  _error!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.error,
                  ),
                ),
              ],
              const SizedBox(height: PadaroSpace.lg),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _submitting ? null : _submit,
                  child: Text(_submitting ? 'Posting…' : 'Publish farm job'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ApplicantsSheet extends StatefulWidget {
  const _ApplicantsSheet({
    required this.client,
    required this.job,
    required this.onChanged,
  });

  final SupabaseClient client;
  final FarmJob job;
  final Future<void> Function() onChanged;

  @override
  State<_ApplicantsSheet> createState() => _ApplicantsSheetState();
}

class _ApplicantsSheetState extends State<_ApplicantsSheet> {
  List<FarmJobApplication> _applicants = const [];
  bool _loading = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final raw = await widget.client.rpc(
        'list_farm_job_applicants',
        params: {'target_job_id': widget.job.jobId},
      );
      if (!mounted) return;
      setState(() {
        _applicants = (raw as List? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(FarmJobApplication.fromApplicantRow)
            .toList();
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = _friendlyJobsError(
          error,
          fallback: 'Could not load applicants. Try again.',
        );
      });
    }
  }

  Future<void> _decide(FarmJobApplication app, String decision) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.client.rpc(
        'decide_farm_job_application',
        params: {
          'target_application_id': app.applicationId,
          'decision': decision,
        },
      );
      if (!mounted) return;
      setState(() => _busy = false);
      await _load();
      await widget.onChanged();
    } catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update applicant: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        PadaroSpace.lg,
        0,
        PadaroSpace.lg,
        PadaroSpace.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Applicants · ${widget.job.title}',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: PadaroSpace.md),
          if (_loading)
            const PadaroSkeletonList(
              count: 3,
              scrollable: false,
              padding: EdgeInsets.zero,
            )
          else if (_error != null)
            PadaroStateMessage(
              icon: Icons.error_outline,
              tone: PadaroTone.danger,
              message: _error!,
              actionLabel: 'Retry',
              onAction: _load,
            )
          else if (_applicants.isEmpty)
            const PadaroStateMessage(
              icon: Icons.people_outline_rounded,
              title: 'No applicants yet',
              message: 'Verified farmers who apply will appear here.',
            )
          else
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: _applicants.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: PadaroSpace.sm),
                itemBuilder: (context, index) {
                  final app = _applicants[index];
                  return Container(
                    padding: const EdgeInsets.all(PadaroSpace.md),
                    decoration: BoxDecoration(
                      color: colors.surface,
                      borderRadius: BorderRadius.circular(PadaroRadius.md),
                      border: Border.all(
                        color: colors.outlineVariant.withValues(alpha: 0.85),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                app.counterpartName,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            _applicationStatusChip(app.applicationStatus),
                          ],
                        ),
                        if (app.note != null) ...[
                          const SizedBox(height: PadaroSpace.xs),
                          Text(app.note!, style: theme.textTheme.bodySmall),
                        ],
                        const SizedBox(height: PadaroSpace.sm),
                        Wrap(
                          spacing: PadaroSpace.sm,
                          children: [
                            if (app.applicationStatus == 'pending') ...[
                              FilledButton(
                                onPressed: _busy
                                    ? null
                                    : () => _decide(app, 'accepted'),
                                child: const Text('Accept'),
                              ),
                              OutlinedButton(
                                onPressed: _busy
                                    ? null
                                    : () => _decide(app, 'declined'),
                                child: const Text('Decline'),
                              ),
                            ],
                            OutlinedButton.icon(
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => FarmJobChatScreen(
                                      client: widget.client,
                                      applicationId: app.applicationId,
                                      jobTitle: widget.job.title,
                                      counterpartName: app.counterpartName,
                                      applicationStatus: app.applicationStatus,
                                      paySummary: widget.job.paySummary,
                                      locationText: widget.job.locationText,
                                    ),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.chat_bubble_outline),
                              label: const Text('Chat'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
