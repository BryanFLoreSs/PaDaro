import 'dart:async';

import 'package:flutter/material.dart';

import 'farm_jobs_models.dart';
import 'farm_jobs_tab.dart';
import 'nearby_equipment_map.dart';
import 'padaro_floating_nav_bar.dart';
import 'padaro_theme_reveal.dart';
import 'pickup_map.dart';
import 'resident_app_bar.dart';
import 'resident_theme.dart';
import 'resident_ui.dart';
import 'sample_catalog.dart';
import 'resident_listings.dart';

enum _Stage {
  pending('Pending'),
  declined('Declined'),
  approved('Awaiting pickup'),
  released('Released'),
  returned('Returned');

  const _Stage(this.label);
  final String label;
}

enum _Page { explore, jobs, details, request, requests, owner }

class _Booking {
  _Booking(this.tool, this.dates, {this.requester = 'Ana Santos'});
  final String requester;
  final SampleTool tool;
  final DateTimeRange dates;
  _Stage stage = _Stage.pending;
  DateTime? depositAt;
  DateTime? releasedAt;
  DateTime? returnedAt;
}

class ResidentPreview extends StatefulWidget {
  const ResidentPreview({super.key});

  @override
  State<ResidentPreview> createState() => _ResidentPreviewState();
}

class _ResidentPreviewState extends State<ResidentPreview> {
  _Page _page = _Page.explore;
  SampleTool _tool = catalog.first;
  DateTimeRange? _dates;
  DateTimeRange? _availabilityFilter;
  _Booking? _booking;
  final _incoming = <int, List<_Booking>>{};
  (int, int)? _reviewingRequest;
  String _query = '';
  String? _categoryFilter;
  NearbyLocationSelection? _nearbyLocation;
  final _listings = <ResidentListing>[];
  final _search = TextEditingController();
  final _scroll = ScrollController();
  late final _today = DateUtils.dateOnly(DateTime.now());
  late final _blocked = _day(4);

  DateTime _day(int offset) =>
      DateTime(_today.year, _today.month, _today.day + offset);

  @override
  void initState() {
    super.initState();
    _nearbyLocation = padaroNearbyLocation.value;
    padaroNearbyLocation.addListener(_onSharedNearbyLocationChanged);
  }

  void _onSharedNearbyLocationChanged() {
    if (!mounted) return;
    final next = padaroNearbyLocation.value;
    if (_nearbyLocation == next) return;
    setState(() => _nearbyLocation = next);
  }

  @override
  void dispose() {
    padaroNearbyLocation.removeListener(_onSharedNearbyLocationChanged);
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _open(_Page page) {
    setState(() => _page = page);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  String _date(DateTime date) =>
      MaterialLocalizations.of(context).formatMediumDate(date);

  String _range(DateTimeRange range) =>
      DateUtils.isSameDay(range.start, range.end)
      ? _date(range.start)
      : '${_date(range.start)} – ${_date(range.end)}';

  String _dayCount(int days) => days == 1 ? '1 day' : '$days days';

  /// Whether a day can start or end a request for [_tool] in the picker.
  /// Blocked and reserved days are disabled, and once a start day is picked,
  /// end days past the next unavailable day are disabled too.
  bool _selectableForRequest(DateTime day, DateTime? start, DateTime? end) {
    final unavailable = [..._blockedFor(_tool), ..._reservedFor(_tool)];
    bool covers(DateTimeRange range, DateTime d) =>
        !d.isBefore(range.start) && !d.isAfter(range.end);
    if (unavailable.any((range) => covers(range, day))) return false;
    if (start != null && end == null && day.isAfter(start)) {
      final span = DateTimeRange(start: start, end: day);
      return !unavailable.any((range) => _overlaps(range, span));
    }
    return true;
  }

  int _days(DateTimeRange range) {
    final start = range.start;
    final end = range.end;
    return DateTime.utc(
          end.year,
          end.month,
          end.day,
        ).difference(DateTime.utc(start.year, start.month, start.day)).inDays +
        1;
  }

  bool _overlaps(DateTimeRange first, DateTimeRange second) =>
      !first.end.isBefore(second.start) && !first.start.isAfter(second.end);

  bool _reservesDates(_Booking booking) =>
      booking.stage == _Stage.approved || booking.stage == _Stage.released;

  List<DateTimeRange> _reservedFor(SampleTool tool) {
    if (tool.owned && tool.listingIndex != null) {
      return [
        for (final booking
            in _incoming[tool.listingIndex] ?? const <_Booking>[])
          if (_reservesDates(booking)) booking.dates,
      ];
    }
    final booking = _booking;
    return [
      if (booking != null &&
          identical(booking.tool, tool) &&
          _reservesDates(booking))
        booking.dates,
    ];
  }

  List<DateTimeRange> _blockedFor(SampleTool tool) => [
    if (tool == catalog.first) DateTimeRange(start: _blocked, end: _blocked),
    ...tool.blockedDates,
  ];

  String? _conflict(SampleTool tool, DateTimeRange dates) {
    for (final range in _blockedFor(tool)) {
      if (_overlaps(range, dates)) {
        return 'Not available on ${_range(range)}. Choose other dates.';
      }
    }
    return null;
  }

  Future<void> _chooseDates({bool forExplore = false}) async {
    final result = await showDateRangePicker(
      context: context,
      firstDate: _today,
      lastDate: _day(90),
      selectableDayPredicate: forExplore ? null : _selectableForRequest,
      builder: (context, child) {
        final theme = Theme.of(context);
        return Theme(
          data: theme.copyWith(
            datePickerTheme: theme.datePickerTheme.copyWith(
              rangePickerHeaderHeadlineStyle: theme.textTheme.titleMedium,
            ),
          ),
          child: child!,
        );
      },
      initialDateRange: forExplore ? _availabilityFilter : _dates,
    );
    if (!mounted || result == null) return;
    setState(() {
      if (forExplore) {
        _availabilityFilter = result;
      } else {
        _dates = result;
      }
    });
  }

  bool get _active =>
      _booking != null &&
      _booking!.stage != _Stage.declined &&
      _booking!.stage != _Stage.returned;

  List<SampleTool> _filteredPreviewTools() {
    final tools = [
      ...catalog,
      for (final (index, listing) in _listings.indexed)
        _listedTool(listing, listingIndex: index),
    ];
    final query = _query.trim().toLowerCase();
    final dates = _availabilityFilter;
    final results = tools.where((tool) {
      final matchesText =
          (tool.name.toLowerCase().contains(query) ||
              tool.description.toLowerCase().contains(query)) &&
          (_categoryFilter == null || tool.category == _categoryFilter) &&
          (dates == null ||
              (_conflict(tool, dates) == null &&
                  !_reservedFor(tool).any((range) => _overlaps(range, dates))));
      if (!matchesText) return false;
      final nearby = _nearbyLocation;
      if (nearby != null &&
          nearby.radiusKm != null &&
          tool.coordinates != null) {
        final meters = distanceMetersBetween(
          nearby.coordinates,
          tool.coordinates!,
        );
        if (meters > nearby.radiusKm! * 1000.0) return false;
      }
      return true;
    }).toList();
    if (_nearbyLocation case final nearby?) {
      results.sort((a, b) {
        final da = a.coordinates == null
            ? double.infinity
            : distanceMetersBetween(nearby.coordinates, a.coordinates!);
        final db = b.coordinates == null
            ? double.infinity
            : distanceMetersBetween(nearby.coordinates, b.coordinates!);
        return da.compareTo(db);
      });
    }
    return results;
  }

  @override
  Widget build(BuildContext context) {
    final title = switch (_page) {
      _Page.explore => 'PaDaro',
      _Page.jobs => 'Farm Jobs',
      _Page.details => 'Equipment details',
      _Page.request => 'Request dates',
      _Page.requests => 'My requests',
      _Page.owner => 'Owner workspace',
    };
    final isDetail = _page == _Page.details || _page == _Page.request;
    final previewResults = _page == _Page.explore
        ? _filteredPreviewTools()
        : const <SampleTool>[];
    final pinnedPreviewCount = previewResults
        .where((t) => t.coordinates != null)
        .length;
    final listBody = LayoutBuilder(
      builder: (context, constraints) {
        final horizontalPad = constraints.maxWidth > 720
            ? (constraints.maxWidth - 680) / 2
            : 16.0;
        final bottomPad = isDetail
            ? 24.0
            : (_page == _Page.explore ? 168.0 : 104.0);
        return ListView(
          controller: _scroll,
          padding: _page == _Page.explore
              ? EdgeInsets.only(bottom: bottomPad)
              : EdgeInsets.fromLTRB(
                  horizontalPad,
                  PadaroSpace.md,
                  horizontalPad,
                  bottomPad,
                ),
          children: switch (_page) {
            _Page.explore => _explore(
              constraints.maxWidth >= 620,
              horizontalPad: horizontalPad,
              results: previewResults,
            ),
            _Page.jobs => const [],
            _Page.details => _details(),
            _Page.request => _request(),
            _Page.requests => _tracking(owner: false),
            _Page.owner => [
              _Panel(
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.inventory_2_outlined),
                  title: const Text('My listings'),
                  subtitle: const Text('Add or edit equipment you own'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => ResidentListings(listings: _listings),
                      ),
                    );
                    if (mounted) setState(() {});
                  },
                ),
              ),
              ..._incomingControls(),
              ..._tracking(owner: true),
            ],
          },
        );
      },
    );
    return Stack(
      children: [
        Scaffold(
          extendBody: !isDetail,
          appBar: (_page == _Page.explore || _page == _Page.jobs)
              ? null
              : ResidentAppBar(
                  leading: isDetail
                      ? BackButton(
                          onPressed: () => _open(
                            _page == _Page.request
                                ? _Page.details
                                : _Page.explore,
                          ),
                        )
                      : const Center(child: ResidentBrandMark()),
                  title: title,
                  actions: isDetail ? const [] : const [SizedBox(width: 48)],
                ),
          body: _page == _Page.jobs
              ? const FarmJobsTab(client: null, previewMode: true)
              : (_page == _Page.explore
                    ? Stack(
                        children: [
                          listBody,
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom:
                                MediaQuery.paddingOf(context).bottom +
                                PadaroSpace.md,
                            child: Center(
                              child: PadaroFloatingMapButton(
                                count: pinnedPreviewCount > 0
                                    ? pinnedPreviewCount
                                    : null,
                                onTap: () => _openPreviewMap(previewResults),
                              ),
                            ),
                          ),
                        ],
                      )
                    : listBody),
          bottomNavigationBar: isDetail
              ? ResidentBarSurface(
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                        PadaroSpace.lg,
                        PadaroSpace.md,
                        PadaroSpace.lg,
                        PadaroSpace.md,
                      ),
                      child: _page == _Page.details
                          ? FilledButton(
                              onPressed: _active || _tool.owned
                                  ? null
                                  : () => _open(_Page.request),
                              child: Text(
                                _tool.owned
                                    ? 'This is your listing'
                                    : _active
                                    ? 'Request in progress'
                                    : 'Request dates',
                              ),
                            )
                          : FilledButton(
                              onPressed:
                                  _dates == null ||
                                      _active ||
                                      _conflict(_tool, _dates!) != null
                                  ? null
                                  : () {
                                      _booking = _Booking(_tool, _dates!);
                                      _open(_Page.requests);
                                    },
                              child: const Text('Submit request'),
                            ),
                    ),
                  ),
                )
              : PadaroFloatingNavBar(
                  selectedIndex: switch (_page) {
                    _Page.jobs => 1,
                    _Page.requests => 2,
                    _Page.owner => 3,
                    _ => 0,
                  },
                  onDestinationSelected: (index) => _open(
                    [
                      _Page.explore,
                      _Page.jobs,
                      _Page.requests,
                      _Page.owner,
                    ][index],
                  ),
                  destinations: const [
                    PadaroNavDestination(
                      icon: Icons.explore_outlined,
                      selectedIcon: Icons.explore_rounded,
                      label: 'Explore',
                    ),
                    PadaroNavDestination(
                      icon: Icons.agriculture_outlined,
                      selectedIcon: Icons.agriculture_rounded,
                      label: 'Jobs',
                    ),
                    PadaroNavDestination(
                      icon: Icons.event_note_outlined,
                      selectedIcon: Icons.event_note_rounded,
                      label: 'Activity',
                    ),
                    PadaroNavDestination(
                      icon: Icons.inventory_2_outlined,
                      selectedIcon: Icons.inventory_2_rounded,
                      label: 'Owner',
                    ),
                  ],
                ),
        ),
        if (!isDetail)
          Positioned(
            top: MediaQuery.paddingOf(context).top,
            right: PadaroSpace.sm,
            child: const PadaroPullCordSwitch(),
          ),
      ],
    );
  }

  List<Widget> _explore(
    bool twoColumns, {
    double horizontalPad = 16,
    required List<SampleTool> results,
  }) {
    final tools = [
      ...catalog,
      for (final (index, listing) in _listings.indexed)
        _listedTool(listing, listingIndex: index),
    ];
    final categories = tools.map((tool) => tool.category).toSet().toList()
      ..sort();
    final query = _query.trim().toLowerCase();
    final dates = _availabilityFilter;
    final matchingJobs = sampleFarmJobs().where((job) {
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
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final jobCardHeight =
        186.0 + (textScale > 1.0 ? (textScale - 1.0) * 96.0 : 0.0);
    final columns = twoColumns ? 2 : 1;
    return [
      PadaroExploreHero(
        title: 'Equipment near you',
        subtitle: 'Bukidnon · Philippines',
        topInset: MediaQuery.paddingOf(context).top,
        backgroundArtAsset: 'assets/art/home_farming_hero.png',
        darkBackgroundArtAsset: 'assets/art/home_farming_hero_dark.png',
        topBar: Row(
          children: [
            const ResidentBrandMark(size: 30),
            const SizedBox(width: PadaroSpace.md),
            Expanded(
              child: Text(
                'PaDaro',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  shadows: const [
                    Shadow(
                      color: Color(0x4D000000),
                      blurRadius: 6,
                      offset: Offset(0, 1),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        locationChip: PadaroFilterChip(
          label: _nearbyLocation == null
              ? 'Near me'
              : 'Near ${_nearbyLocation!.label}',
          icon: Icons.location_on_outlined,
          selected: _nearbyLocation != null,
          onTap: () async {
            final picked = await Navigator.of(context).push<PickupPinSelection>(
              MaterialPageRoute(
                builder: (_) => PickupPinPickerScreen(
                  initial: _nearbyLocation?.coordinates,
                  title: 'Choose your area',
                  instructionText: 'Drag the map to choose where to search nearby equipment.',
                  confirmLabel: 'Show equipment near here',
                  saveAsUsualPickup: false,
                ),
              ),
            );
            if (!mounted || picked == null) return;
            final label = (picked.city?.trim().isNotEmpty ?? false)
                ? picked.city!.trim()
                : extractCityLabel(picked.suggestedAddress) ??
                      picked.coordinates.formatted;
            final next = NearbyLocationSelection(
              coordinates: picked.coordinates,
              label: label,
              radiusKm: _nearbyLocation?.radiusKm,
            );
            setState(() => _nearbyLocation = next);
            unawaited(saveNearbyLocation(next));
          },
          onClear: _nearbyLocation == null
              ? null
              : () {
                  setState(() => _nearbyLocation = null);
                  unawaited(clearNearbyLocation());
                },
          clearTooltip: 'Clear location',
        ),
        searchBar: PadaroFloatingSearchBar(
          controller: _search,
          hintText: 'Search equipment',
          onChanged: (value) => setState(() => _query = value),
          onClear: () => setState(() {
            _search.clear();
            _query = '';
          }),
        ),
      ),
      const SizedBox(height: PadaroSpace.sm),
      Padding(
        padding: EdgeInsets.symmetric(horizontal: horizontalPad),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PadaroAvailabilityBanner(
              headline:
                  '${results.length} ${results.length == 1 ? 'listing' : 'listings'} ready',
              detail: dates == null
                  ? 'Rent equipment nearby'
                  : 'Available ${_range(dates)}',
              ctaLabel: dates == null ? 'Pick dates' : 'Change dates',
              onTapCta: () => _chooseDates(forExplore: true),
            ),
            const SizedBox(height: PadaroSpace.sm),
            PadaroFilterBar(
              children: [
                PopupMenuButton<String>(
                  tooltip: 'Filter by category',
                  initialValue: _categoryFilter ?? '',
                  onSelected: (value) => setState(() {
                    _categoryFilter = value == '' ? null : value;
                  }),
                  itemBuilder: (context) => [
                    const PopupMenuItem(
                      value: '',
                      child: Text('All categories'),
                    ),
                    for (final category in categories)
                      PopupMenuItem(value: category, child: Text(category)),
                  ],
                  child: PadaroFilterChip(
                    label: _categoryFilter ?? 'All categories',
                    icon: Icons.category_outlined,
                    trailingIcon: Icons.keyboard_arrow_down_rounded,
                    selected: _categoryFilter != null,
                  ),
                ),
                PadaroFilterChip(
                  label: dates == null ? 'Filter by dates' : _range(dates),
                  icon: Icons.calendar_month_outlined,
                  selected: dates != null,
                  onTap: () => _chooseDates(forExplore: true),
                  onClear: dates == null
                      ? null
                      : () => setState(() => _availabilityFilter = null),
                  clearTooltip: 'Clear date filter',
                ),
              ],
            ),
            const SizedBox(height: PadaroSpace.lg),
            Padding(
              padding: const EdgeInsets.only(bottom: PadaroSpace.md),
              child: Wrap(
                spacing: PadaroSpace.md,
                runSpacing: PadaroSpace.xs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'Equipment',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  Text(
                    '${results.length} ${results.length == 1 ? 'listing' : 'listings'}',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            if (results.isEmpty)
              _Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('No equipment matches your search.'),
                    TextButton(
                      onPressed: () => setState(() {
                        _search.clear();
                        _query = '';
                        _categoryFilter = null;
                        _availabilityFilter = null;
                      }),
                      child: const Text('Reset search and filters'),
                    ),
                  ],
                ),
              ),
            for (var index = 0; index < results.length; index += columns)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final tool in results.skip(index).take(columns))
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(
                          right: twoColumns && tool == results[index]
                              ? PadaroSpace.md
                              : 0,
                        ),
                        child: _catalogCard(tool, compact: !twoColumns),
                      ),
                    ),
                  if (twoColumns && index + 1 == results.length) const Spacer(),
                ],
              ),
            if (matchingJobs.isNotEmpty) ...[
              const SizedBox(height: PadaroSpace.md),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Farm jobs near you',
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  TextButton(
                    onPressed: () => _open(_Page.jobs),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    child: const Text('See all'),
                  ),
                ],
              ),
              const SizedBox(height: PadaroSpace.xs),
              SizedBox(
                height: jobCardHeight,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(vertical: PadaroSpace.xs),
                  itemCount: matchingJobs.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(width: PadaroSpace.md),
                  itemBuilder: (context, index) => FarmJobExploreCard(
                    job: matchingJobs[index],
                    onTap: () => _open(_Page.jobs),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    ];
  }

  /// A whole-card tap target. [compact] lays the photo beside the text so
  /// several listings fit on a phone screen.
  Widget _catalogCard(SampleTool tool, {required bool compact}) {
    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          tool.name,
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w700),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: PadaroSpace.xs),
        Text(
          'Listed by ${tool.owner}',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: PadaroSpace.sm),
        Text(
          [
            tool.offer,
            if (_nearbyLocation != null && tool.coordinates != null)
              '${formatNearbyDistance(distanceMetersBetween(_nearbyLocation!.coordinates, tool.coordinates!))} away',
          ].join(' · '),
          style: TextStyle(
            color: Theme.of(context).colorScheme.primary,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
    return _Panel(
      padding: EdgeInsets.zero,
      child: Semantics(
        button: true,
        child: InkWell(
          onTap: () {
            _tool = tool;
            _dates = _availabilityFilter;
            _open(_Page.details);
          },
          child: compact
              ? Padding(
                  padding: const EdgeInsets.all(PadaroSpace.md),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(PadaroRadius.lg),
                        child: SizedBox.square(
                          dimension: 96,
                          child: _ToolPhoto(tool, aspectRatio: 1),
                        ),
                      ),
                      const SizedBox(width: PadaroSpace.lg),
                      Expanded(child: details),
                      Icon(
                        Icons.chevron_right,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _ToolPhoto(tool, aspectRatio: 1.8),
                    Padding(
                      padding: const EdgeInsets.all(PadaroSpace.lg),
                      child: details,
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  void _openPreviewMap(List<SampleTool> tools, {SampleTool? focusTool}) {
    final pinnedTools = tools
        .asMap()
        .entries
        .where((e) => e.value.coordinates != null)
        .toList();
    final items = [
      for (final entry in pinnedTools)
        NearbyEquipmentItem(
          id: entry.key + 1,
          title: entry.value.name,
          priceLabel: '₱${entry.value.rate}',
          category: entry.value.category,
          pickupLocation: entry.value.pickupLocation,
          coordinates: entry.value.coordinates!,
          photoAsset: entry.value.image,
        ),
    ];
    final focusIndex = focusTool == null
        ? null
        : pinnedTools.indexWhere((e) => identical(e.value, focusTool));
    final previewJobs = focusTool == null
        ? [
            for (final job in sampleFarmJobs())
              if (job.coordinates != null)
                NearbyEquipmentItem(
                  id: job.jobId,
                  kind: NearbyMapPinKind.job,
                  title: job.title,
                  priceLabel: job.paySummary,
                  priceUnitSuffix: '',
                  category: job.taskType.label,
                  badgeLabel: job.cropType != null
                      ? '${job.taskType.label} · ${job.cropType}'
                      : job.taskType.label,
                  pickupLocation: job.locationText,
                  coordinates: job.coordinates!,
                  icon: job.taskType.icon,
                ),
          ]
        : const <NearbyEquipmentItem>[];
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => NearbyEquipmentMapScreen(
          items: items,
          jobItems: previewJobs,
          initialLocation: _nearbyLocation ?? padaroNearbyLocation.value,
          initialFocusedItemId: focusIndex != null && focusIndex >= 0
              ? focusIndex + 1
              : null,
          onLocationChanged: (selection) {
            if (mounted) setState(() => _nearbyLocation = selection);
          },
          onSelectItem: (selected) {
            Navigator.of(context).pop();
            final matched = pinnedTools[selected.id - 1].value;
            setState(() {
              _tool = matched;
              _dates = _availabilityFilter;
            });
            _open(_Page.details);
          },
          onSelectJob: (selected) {
            Navigator.of(context).pop();
            setState(() => _page = _Page.jobs);
          },
        ),
      ),
    );
  }

  List<Widget> _details() => [
    _Panel(padding: EdgeInsets.zero, child: _ToolPhoto(_tool)),
    _Heading(_tool.name, 'Listed by ${_tool.owner}'),
    _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Tag(_tool.offer),
          const SizedBox(height: PadaroSpace.md),
          Text(_tool.description),
        ],
      ),
    ),
    if (_tool.coordinates case final coords?)
      _Panel(
        child: Row(
          children: [
            Icon(
              Icons.pin_drop_rounded,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(width: PadaroSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Pickup location',
                    style: Theme.of(context).textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  Text(
                    [
                      if (_tool.pickupLocation case final loc?)
                        loc
                      else
                        'Pinned on map',
                      if (_nearbyLocation case final nearby?)
                        '${formatNearbyDistance(distanceMetersBetween(nearby.coordinates, coords))} away',
                    ].join(' · '),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            OutlinedButton.icon(
              onPressed: () => _openPreviewMap([_tool], focusTool: _tool),
              icon: const Icon(Icons.map_outlined, size: 16),
              label: const Text('View on map'),
            ),
          ],
        ),
      ),
    _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Availability', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: PadaroSpace.sm),
          if (_blockedFor(_tool).isEmpty && _reservedFor(_tool).isEmpty)
            const Text('No unavailable dates in the next 90 days.'),
          for (final range in _blockedFor(_tool))
            Text('Not available: ${_range(range)}'),
          for (final range in _reservedFor(_tool))
            Text('Reserved: ${_range(range)}'),
          const SizedBox(height: PadaroSpace.xs),
          Text(
            'Unavailable days are greyed out when you pick dates.',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    ),
  ];

  List<Widget> _request() {
    final dates = _dates;
    final error = dates == null ? null : _conflict(_tool, dates);
    return [
      _Heading('Review your request', _tool.name),
      _Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              dates == null ? 'Choose pickup and return dates' : _range(dates),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (error != null)
              Text(
                error,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            TextButton.icon(
              onPressed: _chooseDates,
              icon: const Icon(Icons.calendar_month_outlined),
              label: Text(dates == null ? 'Select dates' : 'Change dates'),
            ),
          ],
        ),
      ),
      _Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Tag(_tool.offer),
            if (_tool.rents && dates != null && error == null)
              Padding(
                padding: const EdgeInsets.only(top: PadaroSpace.md),
                child: Text(
                  '₱${_tool.rate * _days(dates)} total · ${_dayCount(_days(dates))}',
                  style: PadaroTextStyles.numeric(
                    Theme.of(context).textTheme.titleLarge,
                  ),
                ),
              ),
            const SizedBox(height: PadaroSpace.md),
            const Text(
              'The owner must approve your request to reserve the dates. '
              'After approval, give the owner the deposit before pickup. '
              'Arrange pickup, return, and payment directly with the owner.',
            ),
          ],
        ),
      ),
    ];
  }

  SampleTool _listedTool(ResidentListing listing, {int? listingIndex}) =>
      SampleTool(
        listingIndex: listingIndex,
        name: listing.name,
        description: listing.description,
        category: listing.category,
        image: listing.photoAsset,
        owner: 'Ana Santos',
        rate: listing.dailyRate ?? 100,
        owned: true,
        blockedDates: listing.blockedDates,
      );

  List<Widget> _incomingControls() => [
    if (_listings.isNotEmpty)
      _Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Incoming requests for your listings'),
            for (final (index, listing) in _listings.indexed)
              ExpansionTile(
                title: Text(listing.name),
                children: [
                  for (final (requestIndex, requester) in [
                    'Marco Cruz',
                    'Ernesto Tan',
                  ].indexed)
                    ListTile(
                      title: Text(requester),
                      subtitle: Text(
                        _incoming[index]?[requestIndex].stage.label ??
                            'Pending',
                      ),
                      selected: _reviewingRequest == (index, requestIndex),
                      onTap: () => setState(() {
                        _incoming.putIfAbsent(
                          index,
                          () => [
                            _Booking(
                              _listedTool(listing),
                              DateTimeRange(start: _day(4), end: _day(5)),
                              requester: 'Marco Cruz',
                            ),
                            _Booking(
                              _listedTool(listing),
                              DateTimeRange(start: _day(5), end: _day(6)),
                              requester: 'Ernesto Tan',
                            ),
                          ],
                        );
                        _reviewingRequest = (index, requestIndex);
                      }),
                    ),
                ],
              ),
            if (_reviewingRequest != null && _booking != null)
              TextButton(
                onPressed: () => setState(() => _reviewingRequest = null),
                child: const Text('Back to the sample rental request'),
              ),
          ],
        ),
      ),
  ];

  String? _reservationConflict(int listingIndex, _Booking booking) {
    for (final other in _incoming[listingIndex]!) {
      if (identical(other, booking) ||
          (other.stage != _Stage.approved && other.stage != _Stage.released)) {
        continue;
      }
      if (!other.dates.end.isBefore(booking.dates.start) &&
          !other.dates.start.isAfter(booking.dates.end)) {
        return 'Already reserved for ${_range(other.dates)}.';
      }
    }
    return null;
  }

  List<Widget> _tracking({required bool owner}) {
    final selection = owner ? _reviewingRequest : null;
    final listingIndex = selection?.$1;
    final booking = selection == null
        ? _booking
        : _incoming[selection.$1]![selection.$2];
    if (booking == null) {
      return [
        _Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                owner ? Icons.inbox_outlined : Icons.event_note_outlined,
                color: Theme.of(context).colorScheme.primary,
                size: 32,
              ),
              const SizedBox(height: PadaroSpace.md),
              Text(
                owner ? 'No incoming requests' : 'No requests yet',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              if (!owner)
                TextButton.icon(
                  onPressed: () => _open(_Page.explore),
                  icon: const Icon(Icons.arrow_forward_rounded),
                  iconAlignment: IconAlignment.end,
                  label: const Text('Browse equipment'),
                ),
            ],
          ),
        ),
      ];
    }
    final stage = booking.stage;
    final currentTool = listingIndex == null
        ? booking.tool
        : _listedTool(_listings[listingIndex]);
    final conflict =
        _conflict(currentTool, booking.dates) ??
        (listingIndex == null
            ? null
            : _reservationConflict(listingIndex, booking));
    final due = booking.dates.end;
    return [
      _Heading(
        owner ? 'Incoming request' : 'Request status',
        owner
            ? 'Requested by ${booking.requester}'
            : 'Owner · ${booking.tool.owner}',
      ),
      _Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Tag(
              stage.label,
              attention: stage == _Stage.pending || stage == _Stage.declined,
            ),
            const SizedBox(height: PadaroSpace.md),
            Text(
              currentTool.name,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: PadaroSpace.xs),
            Text(_range(booking.dates)),
            if (stage.index >= _Stage.approved.index)
              Text('Return due ${_date(due)}'),
          ],
        ),
      ),
      _Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Booking activity',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.send_outlined),
              title: Text('Request submitted'),
            ),
            if (stage == _Stage.pending)
              Text(
                owner
                    ? 'Approve or decline this request.'
                    : 'Waiting for the owner to decide.',
              ),
            if (stage == _Stage.declined)
              const Text('The owner declined this request.'),
            if (stage.index >= _Stage.approved.index)
              const ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.check_circle_outline),
                title: Text('Dates approved'),
              ),
            if (stage == _Stage.approved && booking.depositAt == null)
              Text(
                owner
                    ? 'Confirm the deposit before handing over the equipment.'
                    : 'Give the owner the deposit before pickup.',
              ),
            if (booking.depositAt case final DateTime deposit)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.payments_outlined),
                title: const Text('Deposit confirmed'),
                subtitle: Text(_timestamp(deposit)),
              ),
            if (booking.releasedAt case final DateTime released)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.outbox_outlined),
                title: const Text('Released'),
                subtitle: Text(_timestamp(released)),
              ),
            if (booking.returnedAt case final DateTime returned)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.assignment_return_outlined),
                title: const Text('Return recorded'),
                subtitle: Text(_timestamp(returned)),
              ),
          ],
        ),
      ),
      if (owner && stage == _Stage.pending)
        _Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (conflict != null) Text(conflict),
              FilledButton(
                onPressed: conflict == null
                    ? () => setState(() => booking.stage = _Stage.approved)
                    : null,
                child: const Text('Approve request'),
              ),
              TextButton(
                onPressed: () =>
                    setState(() => booking.stage = _Stage.declined),
                child: const Text('Decline request'),
              ),
            ],
          ),
        ),
      if (owner && (stage == _Stage.approved || stage == _Stage.released))
        _Panel(
          child: FilledButton(
            onPressed: () => setState(() {
              if (stage == _Stage.approved && booking.depositAt == null) {
                booking.depositAt = DateTime.now();
              } else if (stage == _Stage.approved) {
                booking.releasedAt = DateTime.now();
                booking.stage = _Stage.released;
              } else {
                booking.returnedAt = DateTime.now();
                booking.stage = _Stage.returned;
              }
            }),
            child: Text(
              stage == _Stage.approved
                  ? booking.depositAt == null
                        ? 'Confirm deposit received'
                        : 'Mark as released'
                  : 'Mark as returned',
            ),
          ),
        ),
    ];
  }

  String _timestamp(DateTime time) =>
      '${_date(time)} · ${TimeOfDay.fromDateTime(time).format(context)}';
}

class _Panel extends StatelessWidget {
  const _Panel({
    required this.child,
    this.padding = const EdgeInsets.all(PadaroSpace.xl),
  });
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.only(bottom: PadaroSpace.lg),
      child: Padding(padding: padding, child: child),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.title, this.subtitle);
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: PadaroSpace.lg),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.headlineSmall
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: PadaroSpace.xs),
        Text(
          subtitle,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    ),
  );
}

class _Tag extends StatelessWidget {
  const _Tag(this.label, {this.attention = false});
  final String label;
  final bool attention;

  @override
  Widget build(BuildContext context) => PadaroStatusChip(
    label: label,
    tone: attention ? PadaroTone.attention : PadaroTone.success,
  );
}

class _ToolPhoto extends StatelessWidget {
  const _ToolPhoto(this.tool, {this.aspectRatio = 16 / 9});
  final SampleTool tool;
  final double aspectRatio;

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: aspectRatio,
    child: switch (tool.image) {
      final String image => Image.asset(
        image,
        fit: BoxFit.cover,
        semanticLabel: tool.name,
      ),
      null => ColoredBox(
        color: Theme.of(context).colorScheme.primaryContainer,
        child: Icon(
          Icons.agriculture_outlined,
          size: 52,
          color: Theme.of(context).colorScheme.onPrimaryContainer,
        ),
      ),
    },
  );
}
