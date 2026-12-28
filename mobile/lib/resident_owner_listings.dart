import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'farm_jobs_tab.dart';
import 'resident_app_bar.dart';
import 'padaro_floating_nav_bar.dart';
import 'padaro_onboarding_tour.dart';
import 'padaro_push.dart';
import 'listing_photos.dart';
import 'pickup_map.dart';
import 'resident_booking_chat.dart';
import 'resident_borrower_indicators.dart';
import 'resident_borrowing.dart';
import 'resident_date_offer.dart';
import 'resident_listing_schedule.dart';
import 'resident_notifications.dart';
import 'resident_pickup_action_sheet.dart';
import 'resident_profile.dart';
import 'resident_request_history.dart';
import 'resident_theme.dart';
import 'resident_ui.dart';
import 'padaro_skeleton.dart';

enum _OwnerListingFilter { all, live, pending, hidden, rejected }

class ResidentOwnerListings extends StatefulWidget {
  const ResidentOwnerListings({
    super.key,
    required this.client,
    required this.userId,
    required this.signingOut,
    required this.onSignOut,
    this.error,
    this.verificationStatus = 'verified',
    this.hasIdDocument = true,
    this.verificationNotes,
    this.onOpenVerification,
    this.onRefreshVerification,
  });

  final SupabaseClient client;
  final String userId;
  final bool signingOut;
  final VoidCallback onSignOut;
  final String? error;
  final String verificationStatus;
  final bool hasIdDocument;
  final String? verificationNotes;
  final VoidCallback? onOpenVerification;
  final VoidCallback? onRefreshVerification;

  @visibleForTesting
  static void resetSessionPromptedPickupIds() {
    _ResidentOwnerListingsState._sessionPromptedPickupKeys.clear();
  }

  @override
  State<ResidentOwnerListings> createState() => _ResidentOwnerListingsState();
}

class _ResidentOwnerListingsState extends State<ResidentOwnerListings> {
  static final Set<String> _sessionPromptedPickupKeys = <String>{};
  final _form = GlobalKey<FormState>();
  final _pickupLocationController = TextEditingController();
  Future<PostgrestList>? _listings;
  PostgrestList _categories = const [];
  int? _editingId;
  int? _incomingListingId;
  int? _categoryId;
  int? _originalCategoryId;
  Future<PostgrestList>? _blockedDates;
  String _name = '';
  String _description = '';
  num? _originalRate;
  String? _rateUnit;
  String? _rate;
  num? _originalDeposit;
  String? _deposit;
  String? _pickupLocation;
  String? _originalPickupLocation;
  PickupCoordinates? _pickupCoordinates;
  PickupCoordinates? _originalPickupCoordinates;
  String? _editingReviewOutcome;
  String? _editingReviewNotes;
  String? _saveError;
  bool _saving = false;
  bool _removingBlock = false;
  bool _togglingStatus = false;
  int _tabIndex =
      0; // 0 = Explore, 1 = Requests, 2 = Inbox, 3 = My listings, 4 = Profile
  PadaroRoleMode _roleMode = PadaroRoleMode.borrowing;
  String? _residentName;
  final Set<int> _visitedTabs = {0};
  int _requestsActionCount = 0;
  int _requestsActiveCount = 0;
  int _inboxActionCount = 0;
  int _requestsRefresh = 0;
  int _inboxRefresh = 0;
  int _profileRefresh = 0;
  int _jobsRefresh = 0;
  bool _activityIsOwner = false;
  String _editingStatus = 'active';
  String? _blockError;
  _OwnerListingFilter _listingFilter = _OwnerListingFilter.all;
  final _exploreScrollController = ScrollController();
  final _listingsScrollController = ScrollController();
  final _profileScrollController = ScrollController();
  final _jobsScrollController = ScrollController();
  final _tourSearchKey = GlobalKey();
  final _tourFiltersKey = GlobalKey();
  final _tourNavBarKey = GlobalKey();
  final _tourJobsSectionKey = GlobalKey();
  final _tourJobsSearchKey = GlobalKey();
  final _tourJobsFilterKey = GlobalKey();
  final _tourListingsAddKey = GlobalKey();
  final _tourListingsFilterKey = GlobalKey();
  final _tourActivityBorrowerSwitchKey = GlobalKey();
  final _tourActivityBorrowerFilterKey = GlobalKey();
  final _tourActivityOwnerSwitchKey = GlobalKey();
  final _tourActivityOwnerFilterKey = GlobalKey();
  final _tourProfileIdentityKey = GlobalKey();
  final _tourProfileMetricsKey = GlobalKey();
  final _tourProfileWalletKey = GlobalKey();
  int _jobsShowFindWorkToken = 0;
  PadaroTourPage? _activeTourPage;
  bool get _tourActive => _activeTourPage != null;
  int _tourCheckGeneration = 0;
  int _unreadNotificationsCount = 0;
  Timer? _notificationsPollTimer;
  StreamSubscription<Map<String, dynamic>>? _pushTapSub;
  StreamSubscription<void>? _pushReceivedSub;

  _OwnerListingFilter _listingBucket(Map<String, dynamic> row) {
    final active = row['listing_status'] != 'inactive';
    final outcome = row['review_outcome'] as String?;
    if (!active) return _OwnerListingFilter.hidden;
    if (outcome == 'rejected') return _OwnerListingFilter.rejected;
    if (outcome == 'pending') return _OwnerListingFilter.pending;
    return _OwnerListingFilter.live;
  }

  @override
  void initState() {
    super.initState();
    _loadResidentGreetingName();
    _maybeStartFirstRunTour();
    _refreshUnreadNotifications();
    _notificationsPollTimer = Timer.periodic(
      const Duration(seconds: 45),
      (_) => _refreshUnreadNotifications(),
    );
    _listenForPush();
    unawaited(_maybePromptPickupDueBookings());
  }

  Future<void> _maybePromptPickupDueBookings() async {
    try {
      final raw = await widget.client.rpc<dynamic>(
        'get_my_pickup_due_bookings',
      );
      if (!mounted || raw is! List || raw.isEmpty) return;

      Map<String, dynamic>? candidate;
      for (final entry in raw) {
        if (entry is! Map) continue;
        final row = Map<String, dynamic>.from(entry);
        final requestId = (row['request_id'] as num?)?.toInt();
        if (requestId == null ||
            _sessionPromptedPickupKeys.contains(
              '${widget.userId}:$requestId',
            )) {
          continue;
        }
        candidate = row;
        break;
      }
      if (candidate == null) return;

      final requestId = (candidate['request_id'] as num).toInt();
      final sessionKey = '${widget.userId}:$requestId';
      final isOwner = candidate['is_owner'] == true;
      final itemName = (candidate['item_name'] as String?)?.trim();
      final counterpartName = (candidate['counterpart_name'] as String?)
          ?.trim();

      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted || _activeTourPage != null) return;
        if (!_sessionPromptedPickupKeys.add(sessionKey)) return;
        final changed = await showPickupActionPopup(
          context,
          client: widget.client,
          requestId: requestId,
          isOwnerHint: isOwner,
          fallbackItemName: itemName,
          fallbackCounterpartName: counterpartName,
        );
        if (!mounted || changed != true) return;
        _selectTab(isOwner ? 2 : 1, forceRefresh: true);
        _refreshUnreadNotifications();
      });
    } catch (_) {
      // Safe no-op when offline or when test mocks omit this RPC.
    }
  }

  void _listenForPush() {
    final push = PadaroPush.instance;
    unawaited(push.registerForSignedInUser(widget.client));
    _pushReceivedSub = push.received.listen(
      (_) => _refreshUnreadNotifications(),
    );
    _pushTapSub = push.taps.listen(_handlePushTap);
    final pending = push.takePendingTap();
    if (pending != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _handlePushTap(pending);
      });
    }
  }

  /// Opens the screen a tapped system notification points to, or the
  /// notification center when it carries no quick action.
  Future<void> _handlePushTap(Map<String, dynamic> data) async {
    final item = residentNotificationFromPushData(data);
    final actionType = item?.actionType;
    if (item == null || actionType == null || actionType.isEmpty) {
      await _openNotifications();
      return;
    }
    unawaited(
      markResidentNotificationRead(
        widget.client,
        notificationId: item.notificationId,
      ).catchError((Object _) {}),
    );
    await _handleNotificationAction(item, actionType);
    if (mounted) _refreshUnreadNotifications();
  }

  @override
  void didUpdateWidget(covariant ResidentOwnerListings oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.userId != widget.userId) {
      _maybeStartFirstRunTour();
      _refreshUnreadNotifications();
      unawaited(_maybePromptPickupDueBookings());
    }
  }

  PadaroTourPage _tourPageForTab(int tabIndex) => switch (tabIndex) {
    0 => PadaroTourPage.explore,
    1 || 2 => PadaroTourPage.activity,
    3 => PadaroTourPage.listings,
    4 => PadaroTourPage.profile,
    5 => PadaroTourPage.jobs,
    _ => PadaroTourPage.explore,
  };

  Future<void> _maybeStartFirstRunTour([PadaroTourPage? page]) async {
    final targetPage = page ?? _tourPageForTab(_tabIndex);
    final gen = ++_tourCheckGeneration;
    final uid = widget.userId;
    final seen = await hasCompletedPadaroOnboardingTour(uid, page: targetPage);
    if (seen || !mounted || gen != _tourCheckGeneration) return;
    if (_editingId != null ||
        _incomingListingId != null ||
        _tourPageForTab(_tabIndex) != targetPage) {
      return;
    }
    if (targetPage == PadaroTourPage.explore &&
        _roleMode != PadaroRoleMode.borrowing) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          gen != _tourCheckGeneration ||
          _tourPageForTab(_tabIndex) != targetPage) {
        return;
      }
      setState(() => _activeTourPage = targetPage);
    });
  }

  void _startPageTour(PadaroTourPage page) {
    if (_editingId != null || _incomingListingId != null) {
      setState(() {
        _editingId = null;
        _incomingListingId = null;
      });
    }
    switch (page) {
      case PadaroTourPage.explore:
        if (_exploreScrollController.hasClients &&
            _exploreScrollController.offset > 0) {
          _exploreScrollController.jumpTo(0);
        }
      case PadaroTourPage.jobs:
        if (_jobsScrollController.hasClients &&
            _jobsScrollController.offset > 0) {
          _jobsScrollController.jumpTo(0);
        }
        setState(() => _jobsShowFindWorkToken++);
      case PadaroTourPage.listings:
        if (_listingsScrollController.hasClients &&
            _listingsScrollController.offset > 0) {
          _listingsScrollController.jumpTo(0);
        }
      case PadaroTourPage.activity:
        break;
      case PadaroTourPage.profile:
        if (_profileScrollController.hasClients &&
            _profileScrollController.offset > 0) {
          _profileScrollController.jumpTo(0);
        }
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() => _activeTourPage = page);
    });
  }

  void _startOnboardingTour() {
    setState(() {
      _editingId = null;
      _incomingListingId = null;
      _roleMode = PadaroRoleMode.borrowing;
      _tabIndex = 0;
      _visitedTabs.add(0);
    });
    _startPageTour(PadaroTourPage.explore);
  }

  void _finishOnboardingTour() {
    final page = _activeTourPage;
    if (page == null) return;
    setState(() => _activeTourPage = null);
    markPadaroOnboardingTourCompleted(widget.userId, page: page);
  }

  List<PadaroTourStep> _tourStepsForPage(PadaroTourPage page) => switch (page) {
    PadaroTourPage.explore => [
      PadaroTourStep(
        targetKey: _tourSearchKey,
        spotlightRadius: PadaroRadius.pill,
        icon: Icons.search_rounded,
        title: 'Search & pick your dates',
        description: 'Look up equipment by name, or tap the calendar button to check availability for the days you need.',
      ),
      PadaroTourStep(
        targetKey: _tourFiltersKey,
        spotlightRadius: PadaroRadius.lg,
        icon: Icons.tune_rounded,
        title: 'Filter rentals & dates',
        description: 'Use quick date chips or filter by category to find available rentals.',
      ),
      PadaroTourStep(
        targetKey: _tourNavBarKey,
        spotlightRadius: PadaroRadius.pill,
        icon: Icons.explore_outlined,
        title: 'Navigate all of PaDaro',
        description: 'Switch between Explore (equipment), Jobs (farm work & hiring), Listings (your equipment), Activity (requests & owner inbox), and Profile anytime.',
      ),
    ],
    PadaroTourPage.jobs => [
      PadaroTourStep(
        targetKey: _tourJobsSectionKey,
        spotlightRadius: PadaroRadius.pill,
        icon: Icons.agriculture_rounded,
        title: 'Switch between work & hiring',
        description: 'Browse open farm jobs in Find work, track your Applied jobs, or switch to My posts to hire farm workers.',
      ),
      PadaroTourStep(
        targetKey: _tourJobsSearchKey,
        spotlightRadius: PadaroRadius.lg,
        icon: Icons.search_rounded,
        title: 'Search by crop or barangay',
        description: 'Type a crop, farm task, or barangay name to quickly find nearby farm work.',
      ),
      PadaroTourStep(
        targetKey: _tourJobsFilterKey,
        spotlightRadius: PadaroRadius.lg,
        icon: Icons.tune_rounded,
        title: 'Filter by task & pay',
        description: 'Narrow open jobs by task type like plowing or harvesting, or by pay rate.',
      ),
    ],
    PadaroTourPage.listings => [
      PadaroTourStep(
        targetKey: _tourListingsAddKey,
        spotlightRadius: PadaroRadius.pill,
        icon: Icons.add_circle_outline_rounded,
        title: 'List your equipment',
        description: 'Tap here to add farm machinery, heavy equipment, or vehicles with your rate, photos, and pickup map pin.',
      ),
      PadaroTourStep(
        targetKey: _tourListingsFilterKey,
        spotlightRadius: PadaroRadius.pill,
        icon: Icons.inventory_2_outlined,
        title: 'Track review & availability',
        description: 'Filter your listings by Live, In review, or Hidden, and open any item to edit details or block unavailable dates.',
      ),
    ],
    PadaroTourPage.activity => [
      PadaroTourStep(
        targetKey: _tabIndex == 2
            ? _tourActivityOwnerSwitchKey
            : _tourActivityBorrowerSwitchKey,
        spotlightRadius: PadaroRadius.pill,
        icon: Icons.swap_horiz_rounded,
        title: 'Switch between renter & owner',
        description: 'Check equipment you requested in My requests, or switch to Owner inbox to approve incoming bookings.',
      ),
      PadaroTourStep(
        targetKey: _tabIndex == 2
            ? _tourActivityOwnerFilterKey
            : _tourActivityBorrowerFilterKey,
        spotlightRadius: PadaroRadius.lg,
        icon: Icons.fact_check_outlined,
        title: 'Track handovers & deadlines',
        description: 'Filter requests by status and follow every step from approval and GCash deposit to pickup pass and return proof.',
      ),
    ],
    PadaroTourPage.profile => [
      PadaroTourStep(
        targetKey: _tourProfileIdentityKey,
        spotlightRadius: PadaroRadius.lg,
        icon: Icons.verified_user_outlined,
        title: 'Your profile & trust status',
        description: 'Update your photo or display name, check your valid ID verification badge, and view your renter rating.',
      ),
      PadaroTourStep(
        targetKey: _tourProfileMetricsKey,
        spotlightRadius: PadaroRadius.lg,
        icon: Icons.insights_rounded,
        title: 'Quick activity counts',
        description: 'Tap Listings, Requests, or Completed anytime to jump straight to those records.',
      ),
      PadaroTourStep(
        targetKey: _tourProfileWalletKey,
        spotlightRadius: PadaroRadius.lg,
        icon: Icons.account_balance_wallet_outlined,
        title: 'Wallet & PaDaro rewards',
        description: 'Check your rental balance, top up or withdraw funds, and track your XP and achievement badges.',
      ),
    ],
  };

  List<Widget> _actionsWithGuide(
    List<Widget> baseActions,
    PadaroTourPage page,
  ) => [
    IconButton(
      onPressed: () => _startPageTour(page),
      tooltip: 'App guide',
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      icon: const Icon(Icons.help_outline_rounded),
    ),
    ...baseActions,
  ];

  Future<void> _loadResidentGreetingName() async {
    try {
      final metaName =
          widget.client.auth.currentUser?.userMetadata?['full_name'] as String?;
      if (metaName != null && metaName.trim().isNotEmpty && mounted) {
        setState(() => _residentName = metaName.trim());
      }
      final row = await widget.client
          .from('user_accounts')
          .select('full_name')
          .eq('auth_user_id', widget.userId)
          .maybeSingle();
      final dbName = (row?['full_name'] as String?)?.trim();
      if (dbName != null && dbName.isNotEmpty && mounted) {
        setState(() => _residentName = dbName);
      }
    } catch (_) {
      // Greeting falls back cleanly to "there" when profile name is unavailable.
    }
  }

  void _selectTab(int index, {bool forceRefresh = false}) {
    setState(() {
      _activeTourPage = null;
      final alreadyVisited = _visitedTabs.contains(index);
      _visitedTabs.add(index);
      _tabIndex = index;
      if (index == 1) {
        _activityIsOwner = false;
        _roleMode = PadaroRoleMode.borrowing;
      } else if (index == 2) {
        _activityIsOwner = true;
        _roleMode = PadaroRoleMode.lending;
      }
      if (index == 1 && alreadyVisited) {
        _requestsRefresh++;
      } else if (index == 2 && alreadyVisited) {
        _inboxRefresh++;
      } else if (index == 3) {
        if (!alreadyVisited || forceRefresh || _listings == null) {
          _listings = _load();
        }
      } else if (index == 4 && alreadyVisited) {
        _profileRefresh++;
      } else if (index == 5 && alreadyVisited) {
        _jobsRefresh++;
      }
    });
    _maybeStartFirstRunTour(_tourPageForTab(index));
  }

  Future<PostgrestList> _load() async {
    Future<Map<String, dynamic>?> findProfile() => widget.client
        .from('user_accounts')
        .select('user_id')
        .eq('auth_user_id', widget.userId)
        .eq('account_role', 'resident')
        .eq('account_status', 'active')
        .maybeSingle();
    var profile = await findProfile();
    if (profile == null) {
      try {
        await widget.client.rpc('activate_confirmed_resident');
      } on PostgrestException catch (error) {
        if (error.code == '42501') throw const _ProfileUnavailable();
        rethrow;
      }
      profile = await findProfile();
    }
    if (profile == null) throw const _ProfileUnavailable();

    final listings = await widget.client
        .from('equipment_listings')
        .select(
          'listing_id, category_id, item_name, description, pickup_location, '
          'pickup_lat, pickup_lng, '
          'offer_type, listing_status, rental_rate, rate_unit, deposit_amount',
        )
        .eq('owner_id', profile['user_id'] as int)
        .order('item_name')
        .order('listing_id');

    final categories = await loadActiveEquipmentCategories(widget.client);
    if (mounted && categories.isNotEmpty) {
      _categories = categories;
    }
    final categoryNamesById = <int, String>{
      for (final category in categories)
        if (category['category_id'] case final int id)
          if (category['category_name'] case final String name) id: name,
    };

    final reviewsByListing = <int, Map<String, dynamic>>{};
    try {
      final reviews = await widget.client.rpc<PostgrestList>(
        'my_listing_review_statuses',
      );
      for (final review in reviews) {
        final listingId = review['listing_id'];
        if (listingId is int) {
          reviewsByListing[listingId] = review;
        }
      }
    } catch (_) {
      // Graceful fallback when an environment or test mock omits the RPC.
    }

    final applicantsByListing = <int, List<ListingApplicantScheduleItem>>{};
    try {
      final scheduleRows = await widget.client.rpc<PostgrestList>(
        'owner_listing_applicants_and_schedule',
      );
      for (final row in scheduleRows) {
        final item = ListingApplicantScheduleItem.fromRow(row);
        if (item != null) {
          applicantsByListing.putIfAbsent(item.listingId, () => []).add(item);
        }
      }
    } catch (_) {
      // Graceful fallback when an environment or test mock omits the RPC.
    }

    return [
      for (final row in listings)
        {
          ...Map<String, dynamic>.of(row),
          'category_name': ?categoryNamesById[row['category_id']],
          'applicants':
              applicantsByListing[row['listing_id']] ??
              const <ListingApplicantScheduleItem>[],
          if (reviewsByListing[row['listing_id']] case final review?) ...{
            'review_outcome': review['review_outcome'],
            'review_notes': review['notes'],
          },
        },
    ];
  }

  Future<void> _refreshUnreadNotifications() async {
    final count = await fetchUnreadNotificationCount(widget.client);
    if (!mounted || count == _unreadNotificationsCount) return;
    setState(() => _unreadNotificationsCount = count);
  }

  Future<void> _openNotifications() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ResidentNotificationsScreen(
          client: widget.client,
          onAction: _handleNotificationAction,
        ),
      ),
    );
    if (!mounted) return;
    _refreshUnreadNotifications();
  }

  Future<void> _handleNotificationAction(
    ResidentNotificationItem item,
    String actionType,
  ) async {
    switch (actionType) {
      case 'auto_arrange_dates':
      case 'open_schedule':
        final listingId = item.listingId;
        if (listingId != null) {
          await Navigator.of(context).push<void>(
            MaterialPageRoute(
              builder: (_) => ListingScheduleCalendarScreen(
                client: widget.client,
                listingId: listingId,
                listingName: item.listingName ?? 'Equipment schedule',
                openAutoAssignOnLoad: actionType == 'auto_arrange_dates',
              ),
            ),
          );
          if (!mounted) return;
          _reloadListings();
        } else {
          _selectTab(3, forceRefresh: true);
        }
      case 'open_chat':
        final requestId = item.requestId;
        if (requestId != null) {
          await Navigator.of(context).push<void>(
            MaterialPageRoute(
              builder: (_) => BookingChatScreen(
                client: widget.client,
                requestId: requestId,
                itemTitle: item.listingName ?? 'Booking chat',
                listingId: item.listingId,
                counterpartName: item.counterpartName,
              ),
            ),
          );
        } else {
          _selectTab(1, forceRefresh: true);
        }
      case 'open_listing':
        _selectTab(3, forceRefresh: true);
      case 'open_inbox':
        _selectTab(2, forceRefresh: true);
      case 'open_requests':
        _selectTab(1, forceRefresh: true);
      case 'open_profile':
        _selectTab(4, forceRefresh: true);
      case 'open_explore':
      case 'request_new_dates':
        _selectTab(0);
      case 'open_jobs':
        _selectTab(5, forceRefresh: true);
      case 'respond_date_offer':
        final offerId = item.offerId;
        if (offerId == null) {
          _selectTab(1, forceRefresh: true);
          return;
        }
        final accepted = await showDateOfferSheet(
          context,
          client: widget.client,
          offerId: offerId,
        );
        if (!mounted) return;
        if (accepted != null) _selectTab(1, forceRefresh: true);
      case 'pickup_action':
        final requestId = item.requestId;
        if (requestId == null) {
          _selectTab(item.isOwnerRole == true ? 2 : 1, forceRefresh: true);
          return;
        }
        final changed = await showPickupActionPopup(
          context,
          client: widget.client,
          requestId: requestId,
          isOwnerHint: item.isOwnerRole,
          fallbackItemName: item.listingName,
          fallbackCounterpartName: item.counterpartName,
        );
        if (!mounted || changed != true) return;
        _selectTab(item.isOwnerRole == true ? 2 : 1, forceRefresh: true);
        _refreshUnreadNotifications();
      case 'open_verification':
        if (widget.onOpenVerification case final openVerification?) {
          openVerification();
        } else {
          _selectTab(4, forceRefresh: true);
        }
    }
  }

  Future<void> _addListing() async {
    if (widget.verificationStatus != 'verified') {
      if (widget.onOpenVerification case final openVerification?) {
        openVerification();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Verify your ID before adding an equipment listing.'),
          ),
        );
      }
      return;
    }
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => CreateBorrowListing(client: widget.client),
      ),
    );
    if (!mounted || created != true) return;
    setState(() {
      _listings = _load();
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Listing created. Renters can see it once an admin approves it.',
        ),
      ),
    );
  }

  Future<void> _openSchedule(Map<String, dynamic> listing) async {
    final listingId = listing['listing_id'] as int;
    final listingName = listing['item_name'] as String;
    final initial =
        (listing['applicants'] as List<ListingApplicantScheduleItem>?) ??
        const [];
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ListingScheduleCalendarScreen(
          client: widget.client,
          listingId: listingId,
          listingName: listingName,
          initialItems: initial,
        ),
      ),
    );
    if (!mounted) return;
    _reloadListings();
  }

  void _edit(Map<String, dynamic> listing) {
    setState(() {
      _editingId = listing['listing_id'] as int;
      _blockedDates = _loadBlockedDates(_editingId!);
      _name = listing['item_name'] as String;
      _description = listing['description'] as String;
      _originalPickupLocation =
          (listing['pickup_location'] as String?)?.trim() ?? '';
      _pickupLocation = _originalPickupLocation;
      _pickupLocationController.text = _originalPickupLocation!;
      _originalPickupCoordinates = PickupCoordinates.fromRow(listing);
      _pickupCoordinates = _originalPickupCoordinates;
      _editingStatus = (listing['listing_status'] as String?) ?? 'active';
      _originalCategoryId = listing['category_id'] as int?;
      _categoryId = _originalCategoryId;
      _originalRate = listing['rental_rate'] as num?;
      _rateUnit = listing['rate_unit'] as String?;
      _rate = _originalRate?.toString();
      _originalDeposit = (listing['deposit_amount'] as num?) ?? 100;
      _deposit = _originalDeposit?.toString();
      _editingReviewOutcome = listing['review_outcome'] as String?;
      _editingReviewNotes = listing['review_notes'] as String?;
      _saveError = null;
      _blockError = null;
    });
  }

  Future<void> _toggleListingVisibility() async {
    final id = _editingId;
    if (id == null || _togglingStatus || _saving || _removingBlock) return;
    final hiding = _editingStatus != 'inactive';
    if (hiding) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Hide this listing?'),
          content: const Text(
            'Renters will not see it in Explore or send new requests until you make it active again. Existing bookings stay intact.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Hide listing'),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true || _editingId != id) return;
    }

    final nextStatus = hiding ? 'inactive' : 'active';
    setState(() {
      _togglingStatus = true;
      _saveError = null;
    });
    try {
      await widget.client.rpc(
        'set_my_listing_status',
        params: {'target_listing': id, 'new_status': nextStatus},
      );
      if (!mounted || _editingId != id) return;
      setState(() {
        _editingStatus = nextStatus;
        _listings = _load();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            hiding
                ? 'Listing hidden from Explore.'
                : 'Listing is active again.',
          ),
        ),
      );
    } catch (_) {
      if (!mounted || _editingId != id) return;
      setState(() {
        _saveError = 'Could not update listing visibility. Try again.';
      });
    } finally {
      if (mounted) setState(() => _togglingStatus = false);
    }
  }

  Future<PostgrestList> _loadBlockedDates(int listingId) async {
    return await widget.client
        .from('equipment_availability')
        .select('availability_id, blocked_start_date, blocked_end_date')
        .eq('listing_id', listingId)
        .order('blocked_start_date')
        .order('blocked_end_date');
  }

  Future<void> _addBlock() async {
    final listingId = _editingId;
    if (listingId == null || _removingBlock || _saving) return;
    final today = DateUtils.dateOnly(DateTime.now());
    final dates = await showDateRangePicker(
      context: context,
      firstDate: today,
      lastDate: DateTime(today.year + 5),
    );
    if (!mounted || dates == null || _editingId != listingId) return;
    setState(() {
      _removingBlock = true;
      _blockError = null;
    });
    try {
      await widget.client.rpc(
        'add_equipment_block',
        params: {
          'target_listing': listingId,
          'start_on': dates.start.toIso8601String().substring(0, 10),
          'end_on': dates.end.toIso8601String().substring(0, 10),
        },
      );
      if (mounted) setState(() => _blockedDates = _loadBlockedDates(listingId));
    } catch (_) {
      if (mounted) {
        setState(
          () => _blockError = 'Could not block these dates. Check for an existing booking and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _removingBlock = false);
    }
  }

  Future<void> _confirmBlockRemoval(int blockId, int listingId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove blocked dates?'),
        content: const Text(
          'This removes the availability block from your listing.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true || _editingId != listingId) return;
    await _removeBlock(blockId, listingId);
  }

  Future<void> _removeBlock(int blockId, int listingId) async {
    if (_removingBlock || _saving || widget.signingOut) return;
    setState(() {
      _removingBlock = true;
      _blockError = null;
    });
    try {
      final removed = await widget.client
          .from('equipment_availability')
          .delete()
          .eq('availability_id', blockId)
          .eq('listing_id', listingId)
          .select('availability_id')
          .maybeSingle();
      if (!mounted) return;
      setState(() {
        _blockedDates = _loadBlockedDates(listingId);
        if (removed == null) _blockError = 'This block is no longer available.';
      });
    } catch (_) {
      if (mounted) {
        setState(() => _blockError = 'Could not remove the block. Try again.');
      }
    } finally {
      if (mounted) setState(() => _removingBlock = false);
    }
  }

  Future<void> _save() async {
    final id = _editingId;
    if (id == null ||
        _saving ||
        _removingBlock ||
        _togglingStatus ||
        !_form.currentState!.validate()) {
      return;
    }
    _form.currentState!.save();
    setState(() {
      _saving = true;
      _saveError = null;
    });

    try {
      final rate = num.tryParse(_rate ?? '');
      final deposit = num.tryParse(_deposit ?? '');
      final saved = await widget.client
          .from('equipment_listings')
          .update({
            'item_name': _name,
            'description': _description,
            if ((_pickupLocation?.trim() ?? '') !=
                (_originalPickupLocation ?? ''))
              'pickup_location': (_pickupLocation?.trim().isEmpty ?? true)
                  ? null
                  : _pickupLocation!.trim(),
            if (_pickupCoordinates != _originalPickupCoordinates) ...{
              'pickup_lat': _pickupCoordinates?.lat,
              'pickup_lng': _pickupCoordinates?.lng,
            },
            if (_categoryId != _originalCategoryId) 'category_id': _categoryId,
            if (rate != null && rate != _originalRate) 'rental_rate': rate,
            if (deposit != null && deposit != _originalDeposit)
              'deposit_amount': deposit,
          })
          .eq('listing_id', id)
          .select('listing_id')
          .maybeSingle();
      if (!mounted) return;
      if (saved == null) {
        setState(() {
          _saveError = 'You no longer have access to edit this listing.';
        });
      } else {
        setState(() {
          _editingId = null;
          _listings = _load();
        });
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Listing changes saved.')));
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _saveError = 'Could not save the listing. Try again.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _notificationsPollTimer?.cancel();
    _pushTapSub?.cancel();
    _pushReceivedSub?.cancel();
    _exploreScrollController.dispose();
    _listingsScrollController.dispose();
    _profileScrollController.dispose();
    _jobsScrollController.dispose();
    _pickupLocationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_incomingListingId != null) {
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          setState(() => _incomingListingId = null);
        },
        child: ResidentRequestHistory(
          client: widget.client,
          authUserId: widget.userId,
          ownerListingId: _incomingListingId,
          onBack: () => setState(() => _incomingListingId = null),
        ),
      );
    }
    if (_editingId != null) {
      final busy = _saving || _removingBlock || _togglingStatus;
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop || busy) return;
          setState(() => _editingId = null);
        },
        child: Scaffold(
          appBar: ResidentAppBar(
            title: 'Edit listing',
            leading: IconButton(
              icon: const BackButtonIcon(),
              tooltip: MaterialLocalizations.of(context).backButtonTooltip,
              onPressed: busy ? null : () => setState(() => _editingId = null),
            ),
          ),
          body: SafeArea(
            child: Column(
              children: [
                if (widget.error case final error?)
                  Padding(
                    padding: const EdgeInsets.all(PadaroSpace.lg),
                    child: _errorText(context, error),
                  ),
                Expanded(child: _editor(context)),
              ],
            ),
          ),
        ),
      );
    }

    final actions = <Widget>[
      ResidentNotificationBellButton(
        unreadCount: _unreadNotificationsCount,
        onPressed: _openNotifications,
      ),
    ];
    final navClearance =
        PadaroFloatingNavBar.barHeight +
        PadaroFloatingNavBar.bottomMargin +
        PadaroSpace.md +
        MediaQuery.paddingOf(context).bottom +
        PadaroSpace.xs;
    final borrowerBadgeCount = _requestsActionCount > 0
        ? _requestsActionCount
        : _requestsActiveCount;
    final activityBadgeCount = borrowerBadgeCount + _inboxActionCount;
    const visibleTabIndices = [0, 5, 3, 1, 4];
    final effectiveNavTab = _tabIndex == 2 ? 1 : _tabIndex;
    final navSelectedIndex = visibleTabIndices
        .indexOf(effectiveNavTab)
        .clamp(0, visibleTabIndices.length - 1);

    final scaffold = Scaffold(
      extendBody: true,
      body: Column(
        children: [
          if (widget.error case final error?)
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  PadaroSpace.lg,
                  PadaroSpace.md,
                  PadaroSpace.lg,
                  0,
                ),
                child: _errorText(context, error),
              ),
            ),
          Expanded(
            child: PadaroAnimatedTabStack.builder(
              index: _tabIndex,
              itemCount: 6,
              itemBuilder: (context, tabIndex) => switch (tabIndex) {
                0 => BrowseBorrowListings(
                  client: widget.client,
                  showBrandHeader: true,
                  appBarActions: actions,
                  isVerified: widget.verificationStatus == 'verified',
                  hasIdDocument: widget.hasIdDocument,
                  onVerifyId: widget.onOpenVerification,
                  greetingName: _residentName,
                  roleMode: _roleMode,
                  onRoleModeChanged: null,
                  lendingBadgeCount: _inboxActionCount,
                  activeRequestsCount: _requestsActiveCount,
                  onOpenRequests: () => _selectTab(1),
                  onOpenJobs: () => _selectTab(5),
                  onJobApplied: () => setState(() => _jobsRefresh++),
                  onRequestSent: () => _selectTab(1, forceRefresh: true),
                  scrollController: _exploreScrollController,
                  onShowGuide: () => _startPageTour(PadaroTourPage.explore),
                  searchBarKey: _tourSearchKey,
                  filterBarKey: _tourFiltersKey,
                ),
                1 => _ActivityWorkspace(
                  isOwner: false,
                  borrowerBadgeCount: borrowerBadgeCount,
                  ownerBadgeCount: _inboxActionCount,
                  actions: _actionsWithGuide(actions, PadaroTourPage.activity),
                  switchKey: _tourActivityBorrowerSwitchKey,
                  onToggleOwner: (owner) => _selectTab(owner ? 2 : 1),
                  onOpenMyListings: () => _selectTab(3),
                  onAddListing: widget.signingOut ? null : _addListing,
                  child: ResidentRequestHistory(
                    client: widget.client,
                    authUserId: widget.userId,
                    showAppBar: false,
                    refreshToken: _requestsRefresh,
                    appBarActions: actions,
                    isVerified: widget.verificationStatus == 'verified',
                    hasIdDocument: widget.hasIdDocument,
                    onVerifyId: widget.onOpenVerification,
                    emptyActionLabel: 'Browse equipment',
                    onEmptyAction: () => _selectTab(0),
                    queueFilterKey: _tourActivityBorrowerFilterKey,
                    onActionCountChanged: (count) =>
                        setState(() => _requestsActionCount = count),
                    onActiveCountChanged: (count) =>
                        setState(() => _requestsActiveCount = count),
                  ),
                ),
                2 => _ActivityWorkspace(
                  isOwner: true,
                  borrowerBadgeCount: borrowerBadgeCount,
                  ownerBadgeCount: _inboxActionCount,
                  actions: _actionsWithGuide(actions, PadaroTourPage.activity),
                  switchKey: _tourActivityOwnerSwitchKey,
                  onToggleOwner: (owner) => _selectTab(owner ? 2 : 1),
                  onOpenMyListings: () => _selectTab(3),
                  onAddListing: widget.signingOut ? null : _addListing,
                  child: ResidentRequestHistory(
                    client: widget.client,
                    authUserId: widget.userId,
                    allIncoming: true,
                    showAppBar: false,
                    refreshToken: _inboxRefresh,
                    appBarActions: actions,
                    isVerified: widget.verificationStatus == 'verified',
                    hasIdDocument: widget.hasIdDocument,
                    onVerifyId: widget.onOpenVerification,
                    emptyActionLabel: 'View my listings',
                    onEmptyAction: () => _selectTab(3),
                    onAddListing: widget.signingOut ? null : _addListing,
                    queueFilterKey: _tourActivityOwnerFilterKey,
                    onActionCountChanged: (count) =>
                        setState(() => _inboxActionCount = count),
                  ),
                ),
                3 => Scaffold(
                  appBar: ResidentAppBar(
                    title: 'My listings',
                    titleWidget: Row(
                      children: [
                        const ResidentBrandMark(size: 28),
                        const SizedBox(width: PadaroSpace.sm),
                        Expanded(
                          child: Text(
                            'My listings',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ),
                      ],
                    ),
                    actions: _actionsWithGuide(
                      actions,
                      PadaroTourPage.listings,
                    ),
                  ),
                  body: SafeArea(bottom: false, child: _listingList()),
                ),
                4 => ResidentProfileTab(
                  client: widget.client,
                  authUserId: widget.userId,
                  verificationStatus: widget.verificationStatus,
                  hasIdDocument: widget.hasIdDocument,
                  verificationNotes: widget.verificationNotes,
                  signingOut: widget.signingOut,
                  onSignOut: widget.onSignOut,
                  onNavigateTab: _selectTab,
                  onOpenVerification: widget.onOpenVerification,
                  onRefreshVerification: widget.onRefreshVerification,
                  onReplayGuide: _startOnboardingTour,
                  onDisplayNameChanged: (name) {
                    if (mounted) setState(() => _residentName = name);
                  },
                  refreshToken: _profileRefresh,
                  appBarActions: _actionsWithGuide(
                    actions,
                    PadaroTourPage.profile,
                  ),
                  scrollController: _profileScrollController,
                  identityCardKey: _tourProfileIdentityKey,
                  metricsRowKey: _tourProfileMetricsKey,
                  walletCardKey: _tourProfileWalletKey,
                ),
                5 => FarmJobsTab(
                  client: widget.client,
                  isVerified: widget.verificationStatus == 'verified',
                  hasIdDocument: widget.hasIdDocument,
                  onVerifyId: widget.onOpenVerification,
                  appBarActions: _actionsWithGuide(
                    actions,
                    PadaroTourPage.jobs,
                  ),
                  refreshToken: _jobsRefresh,
                  scrollController: _jobsScrollController,
                  sectionSwitchKey: _tourJobsSectionKey,
                  searchBarKey: _tourJobsSearchKey,
                  filterBarKey: _tourJobsFilterKey,
                  showFindWorkToken: _jobsShowFindWorkToken,
                ),
                _ => const SizedBox.shrink(),
              },
            ),
          ),
          if (widget.verificationStatus != 'verified')
            Padding(
              padding: EdgeInsets.fromLTRB(
                PadaroSpace.md,
                PadaroSpace.xs,
                PadaroSpace.md,
                navClearance,
              ),
              child: _verificationBanner(context),
            ),
        ],
      ),
      bottomNavigationBar: PadaroFloatingNavBar(
        pillKey: _tourNavBarKey,
        selectedIndex: navSelectedIndex,
        onDestinationSelected: (i) {
          final target = visibleTabIndices[i];
          if (target == 1 && _activityIsOwner) {
            _selectTab(2);
          } else {
            _selectTab(target);
          }
        },
        destinations: [
          const PadaroNavDestination(
            icon: Icons.explore_outlined,
            selectedIcon: Icons.explore_rounded,
            label: 'Explore',
          ),
          const PadaroNavDestination(
            icon: Icons.agriculture_outlined,
            selectedIcon: Icons.agriculture_rounded,
            label: 'Jobs',
          ),
          const PadaroNavDestination(
            icon: Icons.inventory_2_outlined,
            selectedIcon: Icons.inventory_2_rounded,
            label: 'Listings',
          ),
          PadaroNavDestination(
            icon: Icons.receipt_long_outlined,
            selectedIcon: Icons.receipt_long_rounded,
            label: 'Activity',
            badgeCount: activityBadgeCount,
          ),
          const PadaroNavDestination(
            icon: Icons.person_outline_rounded,
            selectedIcon: Icons.person_rounded,
            label: 'Profile',
          ),
        ],
      ),
    );
    return PopScope(
      canPop: !_tourActive,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _tourActive) {
          _finishOnboardingTour();
        }
      },
      child: Stack(
        children: [
          scaffold,
          if (_activeTourPage case final activePage?)
            PadaroSpotlightTourOverlay(
              steps: _tourStepsForPage(activePage),
              finishLabel: activePage == PadaroTourPage.explore
                  ? 'Get started'
                  : 'Got it',
              onComplete: _finishOnboardingTour,
              onSkip: _finishOnboardingTour,
            ),
        ],
      ),
    );
  }

  Widget _verificationBanner(BuildContext context) {
    final theme = Theme.of(context);
    final status = PadaroStatusColors.of(context);
    final rejected = widget.verificationStatus == 'rejected';
    final tone = rejected ? PadaroTone.danger : PadaroTone.attention;
    final bg = status.background[tone]!;
    final fg = status.foreground[tone]!;
    final title = rejected
        ? 'Not verified · ID rejected'
        : (widget.hasIdDocument
              ? 'Not verified · Pending admin review'
              : 'Not verified');
    final subtitle = rejected && widget.verificationNotes != null
        ? 'Reason: ${widget.verificationNotes}'
        : (widget.hasIdDocument
              ? 'Your valid ID is under review.'
              : 'Upload any valid ID photo to rent or list items.');

    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final actionButton = widget.onOpenVerification == null
        ? null
        : TextButton(
            onPressed: widget.onOpenVerification,
            style: TextButton.styleFrom(foregroundColor: fg),
            child: Text(widget.hasIdDocument ? 'Update ID' : 'Upload ID'),
          );

    return Material(
      elevation: 6,
      shadowColor: Colors.black.withValues(alpha: 0.18),
      borderRadius: BorderRadius.circular(PadaroRadius.lg),
      color: bg,
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(PadaroRadius.lg),
          border: Border.all(color: fg.withValues(alpha: 0.28)),
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: PadaroSpace.md,
          vertical: PadaroSpace.md,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(
              rejected ? Icons.error_outline : Icons.verified_user_outlined,
              size: 20,
              color: fg,
            ),
            const SizedBox(width: PadaroSpace.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: fg,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: textScale >= 1.35 ? 3 : 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(color: fg),
                  ),
                  if (textScale >= 1.35 && actionButton != null) actionButton,
                ],
              ),
            ),
            if (textScale < 1.35 && actionButton != null) actionButton,
          ],
        ),
      ),
    );
  }

  Widget _ownerSummaryHeader(BuildContext context, PostgrestList? listings) {
    final busy = widget.signingOut;
    var liveCount = 0;
    var pendingCount = 0;
    var hiddenCount = 0;
    var rejectedCount = 0;
    if (listings != null) {
      for (final row in listings) {
        switch (_listingBucket(row)) {
          case _OwnerListingFilter.live:
            liveCount++;
          case _OwnerListingFilter.pending:
            pendingCount++;
          case _OwnerListingFilter.hidden:
            hiddenCount++;
          case _OwnerListingFilter.rejected:
            rejectedCount++;
          case _OwnerListingFilter.all:
            break;
        }
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (listings != null && listings.isNotEmpty) ...[
          PadaroMetricRow(
            items: [
              PadaroMetricItem(
                label: 'Live now',
                value: '$liveCount',
                valueColor: PadaroStatusColors.of(context)
                    .foreground[PadaroTone.success],
                onTap: () =>
                    setState(() => _listingFilter = _OwnerListingFilter.live),
              ),
              PadaroMetricItem(
                label: 'In review',
                value: '$pendingCount',
                valueColor: pendingCount > 0
                    ? PadaroStatusColors.of(context)
                          .foreground[PadaroTone.attention]
                    : null,
                onTap: () => setState(
                  () => _listingFilter = _OwnerListingFilter.pending,
                ),
              ),
              PadaroMetricItem(
                label: 'Hidden',
                value: '$hiddenCount',
                onTap: () =>
                    setState(() => _listingFilter = _OwnerListingFilter.hidden),
              ),
            ],
          ),
          const SizedBox(height: PadaroSpace.sm),
        ],
        PadaroSectionHeader(
          'Your listings',
          trailing: FilledButton.icon(
            key: _tourListingsAddKey,
            onPressed: busy ? null : _addListing,
            style: PadaroButtonStyles.compactFilled(context),
            icon: Icon(
              widget.verificationStatus == 'verified'
                  ? Icons.add
                  : Icons.verified_user_outlined,
              size: 18,
            ),
            label: Text(
              widget.verificationStatus == 'verified'
                  ? 'Add listing'
                  : (widget.hasIdDocument ? 'Update ID' : 'Verify ID'),
            ),
          ),
        ),
        if (listings != null && listings.isNotEmpty) ...[
          PadaroSegmentedNav<_OwnerListingFilter>(
            key: _tourListingsFilterKey,
            selected: _listingFilter,
            onChanged: (next) => setState(() => _listingFilter = next),
            segments: [
              PadaroNavSegment(
                value: _OwnerListingFilter.all,
                label: 'All',
                count: listings.length,
                semanticLabel: 'All (${listings.length})',
              ),
              PadaroNavSegment(
                value: _OwnerListingFilter.live,
                label: 'Live',
                count: liveCount,
                semanticLabel: 'Live ($liveCount)',
              ),
              PadaroNavSegment(
                value: _OwnerListingFilter.pending,
                label: 'Review',
                count: pendingCount,
                semanticLabel: 'In review ($pendingCount)',
              ),
              PadaroNavSegment(
                value: _OwnerListingFilter.hidden,
                label: 'Hidden',
                count: hiddenCount,
                semanticLabel: 'Hidden ($hiddenCount)',
              ),
            ],
          ),
          if (rejectedCount > 0 ||
              _listingFilter == _OwnerListingFilter.rejected) ...[
            const SizedBox(height: PadaroSpace.xs),
            PadaroFilterBar(
              children: [
                PadaroFilterChip(
                  label: 'Rejected ($rejectedCount)',
                  icon: Icons.error_outline,
                  selected: _listingFilter == _OwnerListingFilter.rejected,
                  isEmpty: rejectedCount == 0,
                  onTap: () => setState(
                    () => _listingFilter =
                        _listingFilter == _OwnerListingFilter.rejected
                        ? _OwnerListingFilter.all
                        : _OwnerListingFilter.rejected,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: PadaroSpace.sm),
        ],
      ],
    );
  }

  void _retryListings() {
    setState(() {
      _listings = _load();
    });
  }

  Future<void> _reloadListings() async {
    try {
      final fresh = await _load();
      if (!mounted) return;
      setState(() {
        _listings = Future.value(fresh);
      });
    } catch (error, stackTrace) {
      if (!mounted) return;
      setState(() {
        _listings = Future.error(error, stackTrace);
      });
    }
  }

  Widget _listingList() {
    return FutureBuilder<PostgrestList>(
      future: _listings,
      builder: (context, snapshot) {
        final listings = snapshot.hasData ? snapshot.requireData : null;
        final header = Padding(
          padding: const EdgeInsets.fromLTRB(
            PadaroSpace.lg,
            PadaroSpace.sm,
            PadaroSpace.lg,
            0,
          ),
          child: _ownerSummaryHeader(context, listings),
        );
        final bottomPad = PadaroFloatingNavBar.scrollClearance(context);
        final isLoading = snapshot.connectionState != ConnectionState.done;
        Widget? stateMessage;
        List<Map<String, dynamic>> filteredItems = const [];
        if (!isLoading) {
          if (snapshot.hasError) {
            final inactive = snapshot.error is _ProfileUnavailable;
            stateMessage = PadaroStateMessage(
              icon: inactive ? Icons.person_off_outlined : Icons.cloud_off,
              tone: PadaroTone.danger,
              title: inactive ? 'Account not active' : null,
              message: inactive
                  ? 'Your PaDaro account is not active. Contact PaDaro support for access.'
                  : 'Could not load your listings.',
              actionLabel: 'Try again',
              onAction: _retryListings,
            );
          } else {
            final items = listings!;
            if (items.isEmpty) {
              final isVerified = widget.verificationStatus == 'verified';
              stateMessage = isVerified
                  ? PadaroStateMessage(
                      icon: Icons.agriculture_outlined,
                      title: 'No listings yet',
                      message: 'You have no equipment listings yet. Add equipment, machinery, or a vehicle others can rent.',
                      actionLabel: 'Add listing',
                      onAction: widget.signingOut ? null : _addListing,
                    )
                  : PadaroStateMessage(
                      icon: Icons.verified_user_outlined,
                      tone: PadaroTone.attention,
                      title: 'Verify your ID first',
                      message: widget.hasIdDocument
                          ? 'Your ID is under admin review. Once approved, you can list equipment.'
                          : 'Upload a clear photo of your ID before listing equipment.',
                      actionLabel: widget.onOpenVerification != null
                          ? (widget.hasIdDocument ? 'Update ID' : 'Upload ID')
                          : null,
                      onAction: widget.signingOut
                          ? null
                          : widget.onOpenVerification,
                    );
            } else {
              filteredItems = _listingFilter == _OwnerListingFilter.all
                  ? items
                  : [
                      for (final row in items)
                        if (_listingBucket(row) == _listingFilter) row,
                    ];
              if (filteredItems.isEmpty) {
                stateMessage = PadaroStateMessage(
                  icon: Icons.filter_list_off,
                  title: 'No matching listings',
                  message: 'No listings in this view.',
                  actionLabel: 'Show all',
                  onAction: () =>
                      setState(() => _listingFilter = _OwnerListingFilter.all),
                );
              }
            }
          }
        }
        final itemCount = (isLoading || stateMessage != null)
            ? 2
            : filteredItems.length + 1;
        return RefreshIndicator(
          onRefresh: _reloadListings,
          child: ListView.builder(
            controller: _listingsScrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.only(bottom: bottomPad),
            itemCount: itemCount,
            itemBuilder: (context, index) {
              if (index == 0) return header;
              if (isLoading) {
                return const PadaroSkeletonList(
                  label: 'Loading your listings',
                  count: 3,
                  scrollable: false,
                );
              }
              if (stateMessage != null) {
                return PadaroHandoverReveal(
                  key: const ValueKey('owner-listings-state'),
                  child: stateMessage,
                );
              }
              final listing = filteredItems[index - 1];
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: PadaroSpace.lg),
                child: PadaroHandoverReveal(
                  key: ValueKey('owner-listing-${listing['listing_id']}'),
                  child: PadaroFadeSlideIn(
                    index: index,
                    child: _ListingCard(
                      listing: listing,
                      client: widget.client,
                      applicants:
                          (listing['applicants']
                              as List<ListingApplicantScheduleItem>?) ??
                          const [],
                      onEdit: widget.signingOut ? null : () => _edit(listing),
                      onSchedule: widget.signingOut
                          ? null
                          : () => _openSchedule(listing),
                      onRequests: widget.signingOut
                          ? null
                          : () => setState(
                              () => _incomingListingId =
                                  listing['listing_id'] as int,
                            ),
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _editor(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final status = PadaroStatusColors.of(context);
    final reviewNotes = _editingReviewNotes?.trim();
    return Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.all(PadaroSpace.lg),
        children: [
          if (_editingReviewOutcome == 'rejected') ...[
            Semantics(
              liveRegion: true,
              child: Container(
                padding: const EdgeInsets.all(PadaroSpace.lg),
                decoration: BoxDecoration(
                  color: status.background[PadaroTone.danger],
                  borderRadius: BorderRadius.circular(PadaroRadius.lg),
                  border: Border.all(
                    color: status.foreground[PadaroTone.danger]!.withValues(
                      alpha: 0.35,
                    ),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.error_outline,
                      size: 20,
                      color: status.foreground[PadaroTone.danger],
                    ),
                    const SizedBox(width: PadaroSpace.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Listing rejected by admin',
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: status.foreground[PadaroTone.danger],
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: PadaroSpace.xs),
                          Text(
                            reviewNotes != null && reviewNotes.isNotEmpty
                                ? reviewNotes
                                : 'Update your details and photos, then let an administrator know for re-review.',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: status.foreground[PadaroTone.danger],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: PadaroSpace.md),
          ] else if (_editingReviewOutcome == 'pending') ...[
            Container(
              padding: const EdgeInsets.all(PadaroSpace.lg),
              decoration: BoxDecoration(
                color: status.background[PadaroTone.attention],
                borderRadius: BorderRadius.circular(PadaroRadius.lg),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.schedule,
                    size: 20,
                    color: status.foreground[PadaroTone.attention],
                  ),
                  const SizedBox(width: PadaroSpace.md),
                  Expanded(
                    child: Text(
                      'Waiting for admin review — this listing stays hidden from Explore until approved.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: status.foreground[PadaroTone.attention],
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: PadaroSpace.md),
          ],
          Container(
            padding: const EdgeInsets.all(PadaroSpace.lg),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(PadaroRadius.lg),
              border: Border.all(color: colors.outlineVariant),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Listing details',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: PadaroSpace.md),
                TextFormField(
                  initialValue: _name,
                  enabled: !_saving,
                  decoration: const InputDecoration(
                    labelText: 'Equipment name',
                  ),
                  textInputAction: TextInputAction.next,
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Enter an equipment name.'
                      : null,
                  onSaved: (value) => _name = value!.trim(),
                ),
                const SizedBox(height: PadaroSpace.md),
                if (_categories.isNotEmpty) ...[
                  equipmentCategoryDropdownField(
                    key: ValueKey('owner-category-$_editingId'),
                    categories: _categories,
                    categoryId: _categoryId,
                    enabled: !_saving,
                    onChanged: (value) => setState(() => _categoryId = value),
                  ),
                  const SizedBox(height: PadaroSpace.md),
                ],
                TextFormField(
                  initialValue: _description,
                  enabled: !_saving,
                  decoration: const InputDecoration(labelText: 'Description'),
                  minLines: 3,
                  maxLines: 6,
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Enter a description.'
                      : null,
                  onSaved: (value) => _description = value!.trim(),
                ),
                const SizedBox(height: PadaroSpace.md),
                TextFormField(
                  controller: _pickupLocationController,
                  enabled: !_saving,
                  decoration: const InputDecoration(
                    labelText: 'Pickup location (optional)',
                    hintText: 'e.g. Purok 3, Brgy. Casisang, Malaybalay City',
                    prefixIcon: Icon(Icons.location_on_outlined),
                  ),
                  textCapitalization: TextCapitalization.sentences,
                  validator: (value) {
                    if ((value?.trim().length ?? 0) > 200) {
                      return 'Keep pickup location under 200 characters.';
                    }
                    return null;
                  },
                  onSaved: (value) => _pickupLocation = value?.trim() ?? '',
                ),
                const SizedBox(height: PadaroSpace.md),
                PickupPinField(
                  coordinates: _pickupCoordinates,
                  enabled: !_saving,
                  onChanged: (coords) =>
                      setState(() => _pickupCoordinates = coords),
                  onSuggestedLandmark: (label) {
                    if (_pickupLocationController.text.trim().isEmpty) {
                      setState(() {
                        _pickupLocation = label;
                        _pickupLocationController.text = label;
                      });
                    }
                  },
                ),
                if (_rateUnit case final unit?) ...[
                  const SizedBox(height: PadaroSpace.md),
                  TextFormField(
                    initialValue: _rate,
                    enabled: !_saving,
                    decoration: InputDecoration(
                      labelText: 'Rental rate',
                      prefixText: '₱ ',
                      suffixText: '/ $unit',
                      helperText: 'Rate unit: $unit',
                    ),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    validator: (value) {
                      final input = value?.trim() ?? '';
                      if (!RegExp(r'^\d{1,10}(\.\d{1,2})?$').hasMatch(input) ||
                          (num.tryParse(input) ?? 0) <= 0) {
                        return 'Enter a positive rate with up to two decimal places.';
                      }
                      return null;
                    },
                    onSaved: (value) => _rate = value!.trim(),
                  ),
                ],
                const SizedBox(height: PadaroSpace.md),
                TextFormField(
                  initialValue: _deposit ?? '100',
                  enabled: !_saving,
                  decoration: const InputDecoration(
                    labelText: 'Refundable deposit (₱)',
                    prefixText: '₱ ',
                    helperText: 'Paid via PayMongo GCash (min ₱100).',
                    helperMaxLines: 2,
                  ),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  validator: (value) {
                    final input = value?.trim() ?? '';
                    final amount = num.tryParse(input);
                    if (!RegExp(r'^\d{1,10}(\.\d{1,2})?$').hasMatch(input) ||
                        amount == null ||
                        amount < 100) {
                      return 'Enter a deposit of at least ₱100.';
                    }
                    return null;
                  },
                  onSaved: (value) => _deposit = value!.trim(),
                ),
                if (_saveError case final error?) ...[
                  const SizedBox(height: PadaroSpace.md),
                  _errorText(context, error),
                ],
                const SizedBox(height: PadaroSpace.lg),
                ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: PadaroControlHeight.standard,
                  ),
                  child: FilledButton(
                    onPressed:
                        _saving ||
                            _removingBlock ||
                            _togglingStatus ||
                            widget.signingOut
                        ? null
                        : _save,
                    child: Text(_saving ? 'Saving…' : 'Save changes'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: PadaroSpace.md),
          Container(
            padding: const EdgeInsets.all(PadaroSpace.lg),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(PadaroRadius.lg),
              border: Border.all(color: colors.outlineVariant),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PadaroTitleStatusHeader(
                  title: Text(
                    'Listing visibility',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  status: PadaroStatusChip(
                    label: _editingStatus == 'inactive' ? 'Hidden' : 'Active',
                    tone: _editingStatus == 'inactive'
                        ? PadaroTone.neutral
                        : PadaroTone.success,
                    icon: _editingStatus == 'inactive'
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                  ),
                ),
                const SizedBox(height: PadaroSpace.xs),
                Text(
                  _editingStatus == 'inactive'
                      ? 'Hidden listings do not appear in Explore and cannot receive new requests.'
                      : 'Active listings can be browsed in Explore once approved by an admin.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: PadaroSpace.md),
                OutlinedButton.icon(
                  onPressed: _saving || _removingBlock || _togglingStatus
                      ? null
                      : _toggleListingVisibility,
                  icon: Icon(
                    _editingStatus == 'inactive'
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    size: 18,
                  ),
                  label: Text(
                    _togglingStatus
                        ? 'Updating…'
                        : _editingStatus == 'inactive'
                        ? 'Make listing active'
                        : 'Hide listing',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: PadaroSpace.md),
          Container(
            padding: const EdgeInsets.all(PadaroSpace.lg),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(PadaroRadius.lg),
              border: Border.all(color: colors.outlineVariant),
            ),
            child: ListingPhotos(
              key: ValueKey(_editingId),
              client: widget.client,
              listingId: _editingId!,
              editable: true,
            ),
          ),
          const SizedBox(height: PadaroSpace.md),
          Container(
            padding: const EdgeInsets.all(PadaroSpace.lg),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(PadaroRadius.lg),
              border: Border.all(color: colors.outlineVariant),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LayoutBuilder(
                  builder: (context, constraints) {
                    final stackHeader =
                        MediaQuery.textScalerOf(context).scale(1) >= 1.35 ||
                        constraints.maxWidth < 320;
                    final title = Text(
                      'Blocked dates',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    );
                    final action = OutlinedButton.icon(
                      onPressed: _saving || _removingBlock ? null : _addBlock,
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: PadaroSpace.md,
                          vertical: PadaroSpace.sm,
                        ),
                      ),
                      icon: const Icon(Icons.event_busy_outlined, size: 18),
                      label: const Text('Block dates'),
                    );
                    if (stackHeader) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          title,
                          const SizedBox(height: PadaroSpace.sm),
                          action,
                        ],
                      );
                    }
                    return Row(
                      children: [
                        Expanded(child: title),
                        const SizedBox(width: PadaroSpace.sm),
                        action,
                      ],
                    );
                  },
                ),
                const SizedBox(height: PadaroSpace.xs),
                Text(
                  'Approved bookings cannot be blocked over.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: PadaroSpace.md),
                if (_blockError case final error?) ...[
                  _errorText(context, error),
                  const SizedBox(height: PadaroSpace.sm),
                ],
                FutureBuilder<PostgrestList>(
                  future: _blockedDates,
                  builder: (context, snapshot) {
                    final isLoading =
                        snapshot.connectionState != ConnectionState.done;
                    final Widget loadedContent;
                    if (isLoading) {
                      loadedContent = const SizedBox.shrink();
                    } else if (snapshot.hasError) {
                      loadedContent = Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _errorText(context, 'Could not load blocked dates.'),
                          TextButton(
                            onPressed: () => setState(
                              () => _blockedDates = _loadBlockedDates(
                                _editingId!,
                              ),
                            ),
                            child: const Text('Retry blocked dates'),
                          ),
                        ],
                      );
                    } else {
                      final ranges = snapshot.requireData;
                      if (ranges.isEmpty) {
                        loadedContent = Container(
                          padding: const EdgeInsets.all(PadaroSpace.md),
                          decoration: BoxDecoration(
                            color: colors.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(
                              PadaroRadius.md,
                            ),
                          ),
                          child: Text(
                            'No blocked dates.',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        );
                      } else {
                        final localizations = MaterialLocalizations.of(context);
                        loadedContent = Container(
                          decoration: BoxDecoration(
                            color: colors.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(
                              PadaroRadius.md,
                            ),
                            border: Border.all(
                              color: colors.outlineVariant.withValues(
                                alpha: 0.7,
                              ),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (final (index, range) in ranges.indexed) ...[
                                if (index > 0)
                                  Divider(
                                    height: 1,
                                    color: colors.outlineVariant.withValues(
                                      alpha: 0.7,
                                    ),
                                  ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: PadaroSpace.md,
                                    vertical: PadaroSpace.sm,
                                  ),
                                  child: LayoutBuilder(
                                    builder: (context, constraints) {
                                      final stackRow =
                                          MediaQuery.textScalerOf(context)
                                                  .scale(1) >=
                                              1.35 ||
                                          constraints.maxWidth < 310;
                                      final rangeInfo = Row(
                                        children: [
                                          Icon(
                                            Icons.calendar_today_outlined,
                                            size: 16,
                                            color: colors.onSurfaceVariant,
                                          ),
                                          const SizedBox(width: PadaroSpace.sm),
                                          Expanded(
                                            child: Text(
                                              _formatDateRange(
                                                localizations,
                                                range,
                                              ),
                                              style: theme.textTheme.bodyMedium
                                                  ?.copyWith(
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                            ),
                                          ),
                                        ],
                                      );
                                      final removeButton = TextButton(
                                        onPressed:
                                            _removingBlock ||
                                                _saving ||
                                                widget.signingOut
                                            ? null
                                            : () => _confirmBlockRemoval(
                                                range['availability_id'] as int,
                                                _editingId!,
                                              ),
                                        style:
                                            PadaroButtonStyles.dangerText(
                                              context,
                                            ).copyWith(
                                              padding:
                                                  const WidgetStatePropertyAll(
                                                    EdgeInsets.symmetric(
                                                      horizontal:
                                                          PadaroSpace.sm,
                                                    ),
                                                  ),
                                            ),
                                        child: const Text('Remove block'),
                                      );
                                      if (stackRow) {
                                        return Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            rangeInfo,
                                            const SizedBox(
                                              height: PadaroSpace.xs,
                                            ),
                                            removeButton,
                                          ],
                                        );
                                      }
                                      return Row(
                                        children: [
                                          Expanded(child: rangeInfo),
                                          const SizedBox(width: PadaroSpace.sm),
                                          removeButton,
                                        ],
                                      );
                                    },
                                  ),
                                ),
                              ],
                            ],
                          ),
                        );
                      }
                    }
                    return PadaroSkeletonHandover(
                      loading: isLoading,
                      skeleton: const PadaroSkeletonList(
                        style: PadaroSkeletonStyle.row,
                        count: 2,
                        label: 'Loading blocked dates',
                        padding: EdgeInsets.zero,
                        scrollable: false,
                      ),
                      child: loadedContent,
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatDateRange(
    MaterialLocalizations localizations,
    Map<String, dynamic> range,
  ) {
    final rawStart = range['blocked_start_date']?.toString() ?? '';
    final rawEnd = range['blocked_end_date']?.toString() ?? '';
    final start = DateTime.tryParse(rawStart);
    final end = DateTime.tryParse(rawEnd);
    if (start == null || end == null) {
      if (rawStart.isEmpty && rawEnd.isEmpty) return 'Blocked dates';
      return rawStart == rawEnd || rawEnd.isEmpty
          ? rawStart
          : '$rawStart – $rawEnd';
    }
    final firstDay = localizations.formatMediumDate(start);
    return start == end
        ? firstDay
        : '$firstDay – ${localizations.formatMediumDate(end)}';
  }

  Widget _errorText(BuildContext context, String message) =>
      PadaroErrorBanner(message: message);
}

class _ProfileUnavailable implements Exception {
  const _ProfileUnavailable();
}

class _ListingCard extends StatelessWidget {
  const _ListingCard({
    required this.listing,
    required this.client,
    required this.applicants,
    required this.onEdit,
    required this.onSchedule,
    required this.onRequests,
  });

  final Map<String, dynamic> listing;
  final SupabaseClient client;
  final List<ListingApplicantScheduleItem> applicants;
  final VoidCallback? onEdit;
  final VoidCallback? onSchedule;
  final VoidCallback? onRequests;

  String get _offerLabel {
    final rate = listing['rental_rate'];
    final deposit = (listing['deposit_amount'] as num?) ?? 100;
    final depStr =
        '₱${deposit.toStringAsFixed(deposit % 1 == 0 ? 0 : 2)} deposit';
    final rent = rate is num
        ? '₱${rate.toStringAsFixed(rate % 1 == 0 ? 0 : 2)}/${listing['rate_unit'] ?? 'day'}'
        : null;
    return rent != null ? '$rent · Rent · $depStr' : 'Rent · $depStr';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final status = PadaroStatusColors.of(context);
    final name = listing['item_name'] as String;
    final categoryName = (listing['category_name'] as String?)?.trim();
    final metaLabel = categoryName != null && categoryName.isNotEmpty
        ? '$categoryName · $_offerLabel'
        : _offerLabel;
    final active = listing['listing_status'] != 'inactive';
    final reviewOutcome = listing['review_outcome'] as String?;
    final reviewNotes = (listing['review_notes'] as String?)?.trim();
    final (chipLabel, chipTone, chipIcon) = !active
        ? ('Hidden', PadaroTone.neutral, Icons.visibility_off_outlined)
        : switch (reviewOutcome) {
            'rejected' => ('Rejected', PadaroTone.danger, Icons.error_outline),
            'pending' => (
              'Pending review',
              PadaroTone.attention,
              Icons.schedule,
            ),
            _ => ('Live', PadaroTone.success, Icons.check_circle_outline),
          };
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onEdit,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                PadaroSpace.lg,
                PadaroSpace.lg,
                PadaroSpace.lg,
                PadaroSpace.md,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      PadaroListingThumbnail(
                        client: client,
                        listingId: listing['listing_id'] as int?,
                        size: 56,
                      ),
                      const SizedBox(width: PadaroSpace.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            PadaroTitleStatusHeader(
                              title: Text(
                                name,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              status: PadaroStatusChip(
                                label: chipLabel,
                                tone: chipTone,
                                icon: chipIcon,
                              ),
                            ),
                            const SizedBox(height: PadaroSpace.xs),
                            Text(
                              metaLabel,
                              style: PadaroTextStyles.numeric(
                                theme.textTheme.labelLarge?.copyWith(
                                  color: colors.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(height: PadaroSpace.xs),
                            Text(
                              listing['description'] as String,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (active && reviewOutcome == 'rejected') ...[
                    const SizedBox(height: PadaroSpace.sm),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: PadaroSpace.md,
                        vertical: PadaroSpace.sm,
                      ),
                      decoration: BoxDecoration(
                        color: status.background[PadaroTone.danger],
                        borderRadius: BorderRadius.circular(PadaroRadius.sm),
                      ),
                      child: Text(
                        reviewNotes != null && reviewNotes.isNotEmpty
                            ? 'Admin note: $reviewNotes'
                            : 'Rejected — tap Edit to review and update.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: status.foreground[PadaroTone.danger],
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ] else if (active && reviewOutcome == 'pending') ...[
                    const SizedBox(height: PadaroSpace.sm),
                    Text(
                      'Hidden from Explore until admin approves.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                  if (applicants.isNotEmpty) ...[
                    const SizedBox(height: PadaroSpace.md),
                    _RecentApplicantsStrip(
                      client: client,
                      applicants: applicants,
                      onOpenSchedule: onSchedule,
                      onOpenRequests: onRequests,
                    ),
                  ],
                ],
              ),
            ),
            Divider(
              height: 1,
              color: colors.outlineVariant.withValues(alpha: 0.65),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                PadaroSpace.md,
                PadaroSpace.sm,
                PadaroSpace.md,
                PadaroSpace.md,
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final textScale = MediaQuery.textScalerOf(context).scale(1);
                  final stackButtons =
                      textScale >= 1.35 || constraints.maxWidth < 330;
                  final editButton = OutlinedButton.icon(
                    onPressed: onEdit,
                    style: PadaroButtonStyles.compactOutlined(context),
                    icon: const Icon(Icons.edit_outlined, size: 16),
                    label: const Text('Edit'),
                  );
                  final scheduleButton = OutlinedButton.icon(
                    onPressed: onSchedule,
                    style: PadaroButtonStyles.compactOutlined(context),
                    icon: const Icon(Icons.calendar_month_outlined, size: 16),
                    label: const Text('Schedule'),
                  );
                  final requestsButton = FilledButton.tonalIcon(
                    onPressed: onRequests,
                    style: PadaroButtonStyles.compactFilled(context),
                    icon: const Icon(Icons.inbox_outlined, size: 16),
                    label: Text(
                      'Incoming requests',
                      maxLines: stackButtons ? 2 : 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  );
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      requestsButton,
                      const SizedBox(height: PadaroSpace.sm),
                      Row(
                        children: [
                          Expanded(child: editButton),
                          const SizedBox(width: PadaroSpace.sm),
                          Expanded(child: scheduleButton),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecentApplicantsStrip extends StatelessWidget {
  const _RecentApplicantsStrip({
    required this.client,
    required this.applicants,
    this.onOpenSchedule,
    this.onOpenRequests,
  });

  final SupabaseClient client;
  final List<ListingApplicantScheduleItem> applicants;
  final VoidCallback? onOpenSchedule;
  final VoidCallback? onOpenRequests;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final status = PadaroStatusColors.of(context);

    // Prioritize pending applicants ("applying to borrow"), then recent approved.
    final pending = applicants.where((a) => a.isPending).toList();
    final source = pending.isNotEmpty ? pending : applicants;
    final visible = source.take(3).toList();
    final overflowCount = source.length - visible.length;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(PadaroSpace.md),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(PadaroRadius.md),
        border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.people_outline_rounded,
                size: 15,
                color: colors.primary,
              ),
              const SizedBox(width: PadaroSpace.sm),
              Expanded(
                child: Text(
                  pending.isNotEmpty
                      ? 'Recent rental requests (${pending.length})'
                      : 'Scheduled renters (${applicants.length})',
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colors.onSurface,
                  ),
                ),
              ),
              if (overflowCount > 0)
                TextButton(
                  onPressed: onOpenRequests,
                  style: PadaroButtonStyles.compactText(context),
                  child: Text('+$overflowCount more'),
                ),
            ],
          ),
          const SizedBox(height: PadaroSpace.sm),
          for (var i = 0; i < visible.length; i++) ...[
            if (i > 0)
              Divider(
                height: 12,
                color: colors.outlineVariant.withValues(alpha: 0.45),
              ),
            InkWell(
              onTap: onOpenSchedule ?? onOpenRequests,
              borderRadius: BorderRadius.circular(PadaroRadius.sm),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: PadaroSpace.xs),
                child: Row(
                  children: [
                    BorrowerAvatar(
                      name: visible[i].requesterName,
                      client: client,
                      avatarPath: visible[i].requesterAvatarPath,
                      size: 30,
                      borderColor: visible[i].isApproved
                          ? status.foreground[PadaroTone.success]
                          : status.foreground[PadaroTone.attention],
                      borderWidth: 1.5,
                    ),
                    const SizedBox(width: PadaroSpace.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            visible[i].requesterName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            formatShortDateRange(
                              visible[i].startDate,
                              visible[i].endDate,
                            ),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: PadaroSpace.xs),
                    BorrowerTrustBadge(
                      summary: visible[i].trustSummary,
                      compact: true,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ActivityWorkspace extends StatelessWidget {
  const _ActivityWorkspace({
    required this.isOwner,
    required this.borrowerBadgeCount,
    required this.ownerBadgeCount,
    required this.actions,
    this.switchKey,
    required this.onToggleOwner,
    required this.onOpenMyListings,
    this.onAddListing,
    required this.child,
  });

  final bool isOwner;
  final int borrowerBadgeCount;
  final int ownerBadgeCount;
  final List<Widget> actions;
  final Key? switchKey;
  final ValueChanged<bool> onToggleOwner;
  final VoidCallback onOpenMyListings;
  final VoidCallback? onAddListing;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: ResidentAppBar(
        title: 'Activity',
        titleWidget: Row(
          children: [
            const ResidentBrandMark(size: 28),
            const SizedBox(width: PadaroSpace.sm),
            Expanded(
              child: Text(
                'Activity',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleLarge,
              ),
            ),
          ],
        ),
        actions: actions,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              PadaroSpace.lg,
              PadaroSpace.sm,
              PadaroSpace.lg,
              PadaroSpace.xs,
            ),
            child: PadaroSegmentedNav<bool>(
              key: switchKey,
              selected: isOwner,
              onChanged: onToggleOwner,
              segments: [
                PadaroNavSegment(
                  value: false,
                  label: 'My requests',
                  count: borrowerBadgeCount,
                  semanticLabel: borrowerBadgeCount > 0
                      ? 'My requests ($borrowerBadgeCount)'
                      : 'My requests',
                ),
                PadaroNavSegment(
                  value: true,
                  label: 'Owner inbox',
                  count: ownerBadgeCount,
                  semanticLabel: ownerBadgeCount > 0
                      ? 'Owner inbox ($ownerBadgeCount)'
                      : 'Owner inbox',
                ),
              ],
            ),
          ),
          if (isOwner)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                PadaroSpace.lg,
                0,
                PadaroSpace.lg,
                PadaroSpace.xs,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: onOpenMyListings,
                      icon: const Icon(Icons.inventory_2_outlined, size: 18),
                      label: const Text('My listings'),
                    ),
                  ),
                  if (onAddListing != null) ...[
                    const SizedBox(width: PadaroSpace.sm),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: onAddListing,
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('Add listing'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          Expanded(child: child),
        ],
      ),
    );
  }
}
