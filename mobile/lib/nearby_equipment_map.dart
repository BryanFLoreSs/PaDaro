import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart' as geo;
import 'package:maplibre/maplibre.dart';

import 'pickup_map.dart';
import 'resident_app_bar.dart';
import 'resident_theme.dart';
import 'resident_ui.dart';

/// Radius filter options (in km; `null` = show all distances).
const List<double?> kNearbyRadiusOptionsKm = [null, 2, 5, 10, 25];

/// Whether a nearby map pin represents rentable equipment or a farm job.
enum NearbyMapPinKind { equipment, job }

/// Lightweight model representing a pinned item on the nearby map.
@immutable
class NearbyEquipmentItem {
  const NearbyEquipmentItem({
    required this.id,
    required this.title,
    required this.priceLabel,
    required this.coordinates,
    this.kind = NearbyMapPinKind.equipment,
    this.priceUnitSuffix = ' / day',
    this.category,
    this.badgeLabel,
    this.pickupLocation,
    this.photoUrlFuture,
    this.photoAsset,
    this.icon,
    this.distanceMeters,
  });

  final int id;
  final NearbyMapPinKind kind;
  final String title;
  final String priceLabel;
  final String priceUnitSuffix;
  final String? category;
  final String? badgeLabel;
  final String? pickupLocation;
  final PickupCoordinates coordinates;
  final Future<String?>? photoUrlFuture;
  final String? photoAsset;
  final IconData? icon;
  final double? distanceMeters;

  String get mapKey => '${kind.name}:$id';

  NearbyEquipmentItem copyWithDistance(double? meters) {
    return NearbyEquipmentItem(
      id: id,
      kind: kind,
      title: title,
      priceLabel: priceLabel,
      priceUnitSuffix: priceUnitSuffix,
      category: category,
      badgeLabel: badgeLabel,
      pickupLocation: pickupLocation,
      coordinates: coordinates,
      photoUrlFuture: photoUrlFuture,
      photoAsset: photoAsset,
      icon: icon,
      distanceMeters: meters,
    );
  }
}

/// Computes distances from [reference], optionally filters by [radiusKm], and
/// sorts items nearest-first (tie-breaking by [NearbyEquipmentItem.id] and kind).
List<NearbyEquipmentItem> filterAndSortNearbyItems(
  List<NearbyEquipmentItem> items, {
  required PickupCoordinates reference,
  double? radiusKm,
}) {
  final maxMeters = radiusKm != null ? radiusKm * 1000.0 : null;
  final withDistances = <NearbyEquipmentItem>[];
  for (final item in items) {
    final meters = distanceMetersBetween(reference, item.coordinates);
    if (maxMeters != null && meters > maxMeters) continue;
    withDistances.add(item.copyWithDistance(meters));
  }
  withDistances.sort((a, b) {
    final cmp = (a.distanceMeters ?? 0).compareTo(b.distanceMeters ?? 0);
    if (cmp != 0) return cmp;
    final idCmp = a.id.compareTo(b.id);
    return idCmp != 0 ? idCmp : a.kind.index.compareTo(b.kind.index);
  });
  return withDistances;
}

/// Shared thumbnail renderer for both photo map pins and bottom preview cards.
class _EquipmentThumbnail extends StatelessWidget {
  const _EquipmentThumbnail({
    required this.photoAsset,
    required this.photoUrlFuture,
    required this.iconSize,
  });

  final String? photoAsset;
  final Future<String?>? photoUrlFuture;
  final double iconSize;

  Widget _fallback(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ColoredBox(
      color: colors.primaryContainer,
      child: Center(
        child: Icon(
          Icons.agriculture_rounded,
          size: iconSize,
          color: colors.primary,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (photoAsset case final asset? when asset.isNotEmpty) {
      return Image.asset(
        asset,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _fallback(context),
      );
    }
    if (photoUrlFuture case final future?) {
      return FutureBuilder<String?>(
        future: future,
        builder: (context, snapshot) {
          final url = snapshot.data;
          if (url == null || url.isEmpty) {
            return _fallback(context);
          }
          return Image.network(
            url,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => _fallback(context),
          );
        },
      );
    }
    return _fallback(context);
  }
}

/// Foodpanda/Uber-style map marker showing the equipment photo, a compact price
/// pill, and a bottom pointer arrow.
class EquipmentPhotoMapPin extends StatelessWidget {
  const EquipmentPhotoMapPin({
    super.key,
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final NearbyEquipmentItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final photoSize = selected ? 52.0 : 44.0;
    final isJob = item.kind == NearbyMapPinKind.job;
    final accentColor = isJob ? colors.tertiary : colors.primary;

    return Semantics(
      button: true,
      selected: selected,
      label: '${item.title}, ${item.priceLabel}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: PadaroMotion.of(context, PadaroMotion.quick),
              width: photoSize,
              height: photoSize,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(PadaroRadius.md),
                border: Border.all(
                  color: selected ? accentColor : Colors.white,
                  width: selected ? 3 : 2.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(
                      alpha: selected ? 0.34 : 0.22,
                    ),
                    blurRadius: selected ? 10 : 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(PadaroRadius.sm),
                child: isJob
                    ? ColoredBox(
                        color: colors.tertiaryContainer,
                        child: Center(
                          child: Icon(
                            item.icon ?? Icons.work_rounded,
                            size: selected ? 24 : 20,
                            color: colors.onTertiaryContainer,
                          ),
                        ),
                      )
                    : _EquipmentThumbnail(
                        photoAsset: item.photoAsset,
                        photoUrlFuture: item.photoUrlFuture,
                        iconSize: selected ? 24 : 20,
                      ),
              ),
            ),
            Transform.translate(
              offset: const Offset(0, -6),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: selected ? accentColor : colors.surface,
                  borderRadius: BorderRadius.circular(PadaroRadius.pill),
                  border: Border.all(
                    color: selected ? accentColor : colors.outlineVariant,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.16),
                      blurRadius: 4,
                      offset: const Offset(0, 1),
                    ),
                  ],
                ),
                child: Text(
                  item.priceLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: selected
                        ? (isJob ? colors.onTertiary : colors.onPrimary)
                        : colors.onSurface,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
            Transform.translate(
              offset: const Offset(0, -6),
              child: CustomPaint(
                size: const Size(12, 6),
                painter: _PinPointerPainter(
                  color: selected ? accentColor : colors.surface,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PinPointerPainter extends CustomPainter {
  const _PinPointerPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width / 2, size.height)
      ..lineTo(size.width, 0)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.fill,
    );
  }

  @override
  bool shouldRepaint(_PinPointerPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Compact horizontal equipment card shown in the bottom map carousel.
class NearbyEquipmentCard extends StatelessWidget {
  const NearbyEquipmentCard({
    super.key,
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final NearbyEquipmentItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isJob = item.kind == NearbyMapPinKind.job;
    final accentColor = isJob ? colors.tertiary : colors.primary;

    return Material(
      color: colors.surface,
      elevation: selected ? 4 : 2,
      borderRadius: BorderRadius.circular(PadaroRadius.lg),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(PadaroRadius.lg),
        child: Container(
          padding: const EdgeInsets.all(PadaroSpace.sm + 2),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(PadaroRadius.lg),
            border: Border.all(
              color: selected ? accentColor : colors.outlineVariant,
              width: selected ? 1.8 : 1,
            ),
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(PadaroRadius.md),
                child: SizedBox.square(
                  dimension: 76,
                  child: isJob
                      ? ColoredBox(
                          color: colors.tertiaryContainer,
                          child: Center(
                            child: Icon(
                              item.icon ?? Icons.work_rounded,
                              size: 30,
                              color: colors.onTertiaryContainer,
                            ),
                          ),
                        )
                      : _EquipmentThumbnail(
                          photoAsset: item.photoAsset,
                          photoUrlFuture: item.photoUrlFuture,
                          iconSize: 28,
                        ),
                ),
              ),
              const SizedBox(width: PadaroSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text.rich(
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      TextSpan(
                        text: item.priceLabel,
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: accentColor,
                          fontWeight: FontWeight.w800,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                        children: [
                          TextSpan(
                            text: item.priceUnitSuffix,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        if (isJob) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: colors.tertiaryContainer,
                              borderRadius: BorderRadius.circular(
                                PadaroRadius.sm,
                              ),
                            ),
                            child: Text(
                              item.badgeLabel ?? 'Farm job',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colors.onTertiaryContainer,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: PadaroSpace.xs),
                        ],
                        if (item.distanceMeters case final meters?) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: colors.primaryContainer,
                              borderRadius: BorderRadius.circular(
                                PadaroRadius.sm,
                              ),
                            ),
                            child: Text(
                              '${formatNearbyDistance(meters)} away',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colors.onPrimaryContainer,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: PadaroSpace.xs),
                        ],
                        if (item.pickupLocation case final loc?
                            when loc.trim().isNotEmpty)
                          Expanded(
                            child: Text(
                              loc.trim(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: PadaroSpace.xs),
              Icon(Icons.chevron_right_rounded, color: accentColor),
            ],
          ),
        ),
      ),
    );
  }
}

/// Optional map widget builder used in headless widget tests where native
/// MapLibre platform views are unavailable.
typedef NearbyMapBuilder = Widget Function(
  BuildContext context, {
  required PickupCoordinates center,
  required List<NearbyEquipmentItem> visibleItems,
  required int? selectedId,
  required ValueChanged<NearbyEquipmentItem> onPinTap,
  required ValueChanged<PickupCoordinates> onCameraIdle,
  required ValueChanged<MapController> onControllerCreated,
});

/// Foodpanda/Uber-style interactive map screen showing pinned equipment photos,
/// user-selectable search area, radius chips, and a swipeable bottom carousel.
class NearbyEquipmentMapScreen extends StatefulWidget {
  const NearbyEquipmentMapScreen({
    super.key,
    required this.items,
    this.jobItems = const [],
    this.showEquipmentInitially = true,
    this.showJobsInitially = true,
    this.initialLocation,
    this.initialFocusedItemId,
    this.onSelectItem,
    this.onSelectJob,
    this.onLocationChanged,
    this.mapBuilder,
  });

  final List<NearbyEquipmentItem> items;
  final List<NearbyEquipmentItem> jobItems;
  final bool showEquipmentInitially;
  final bool showJobsInitially;
  final NearbyLocationSelection? initialLocation;
  final int? initialFocusedItemId;
  final ValueChanged<NearbyEquipmentItem>? onSelectItem;
  final ValueChanged<NearbyEquipmentItem>? onSelectJob;
  final ValueChanged<NearbyLocationSelection>? onLocationChanged;
  final NearbyMapBuilder? mapBuilder;

  @override
  State<NearbyEquipmentMapScreen> createState() =>
      _NearbyEquipmentMapScreenState();
}

class _NearbyEquipmentMapScreenState extends State<NearbyEquipmentMapScreen> {
  MapController? _controller;
  late NearbyLocationSelection _location;
  late bool _showEquipment;
  late bool _showJobs;
  late List<NearbyEquipmentItem> _visibleItems;
  String? _selectedKey;
  late PageController _pageController;
  bool _syncingPage = false;
  bool _locating = false;
  String? _gpsMessage;
  PickupCoordinates? _cameraCenter;
  bool _showSearchAreaButton = false;

  NearbyEquipmentItem? get _selectedItem {
    if (_selectedKey == null) return null;
    for (final item in _visibleItems) {
      if (item.mapKey == _selectedKey) return item;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _showEquipment = widget.showEquipmentInitially;
    _showJobs = widget.showJobsInitially;
    _location =
        widget.initialLocation ??
        padaroNearbyLocation.value ??
        const NearbyLocationSelection(
          coordinates: kDefaultMapCenter,
          label: 'Malaybalay City',
        );
    _recomputeVisible(preserveSelected: false);
    final initialIndex = _selectedKey == null
        ? 0
        : _visibleItems
              .indexWhere((item) => item.mapKey == _selectedKey)
              .clamp(0, (_visibleItems.length - 1).clamp(0, 9999));
    _pageController = PageController(
      viewportFraction: 0.88,
      initialPage: initialIndex,
    );
  }

  @override
  void didUpdateWidget(covariant NearbyEquipmentMapScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = widget.initialLocation;
    if (next != null &&
        next != oldWidget.initialLocation &&
        next != _location) {
      setState(() {
        _location = next;
        _showSearchAreaButton = false;
        _recomputeVisible();
      });
      _jumpCarouselToSelected();
      unawaited(
        _moveOrAnimateCamera(
          CameraUpdate.position(
            center: next.coordinates.geographic,
            zoom: 13.5,
          ),
        ),
      );
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _recomputeVisible({bool preserveSelected = true}) {
    final source = <NearbyEquipmentItem>[
      if (_showEquipment) ...widget.items,
      if (_showJobs) ...widget.jobItems,
    ];
    _visibleItems = filterAndSortNearbyItems(
      source,
      reference: _location.coordinates,
      radiusKm: _location.radiusKm,
    );
    if (_visibleItems.isEmpty) {
      _selectedKey = null;
      return;
    }
    if (!preserveSelected && widget.initialFocusedItemId != null) {
      for (final item in _visibleItems) {
        if (item.kind == NearbyMapPinKind.equipment &&
            item.id == widget.initialFocusedItemId) {
          _selectedKey = item.mapKey;
          return;
        }
      }
    }
    if (_selectedKey == null ||
        !_visibleItems.any((item) => item.mapKey == _selectedKey)) {
      _selectedKey = _visibleItems.first.mapKey;
    }
  }

  void _jumpCarouselToSelected() {
    if (!_pageController.hasClients || _selectedKey == null) return;
    final idx = _visibleItems.indexWhere((item) => item.mapKey == _selectedKey);
    if (idx < 0) return;
    _syncingPage = true;
    _pageController
        .animateToPage(
          idx,
          duration: PadaroMotion.of(context, PadaroMotion.medium),
          curve: Curves.easeOutCubic,
        )
        .whenComplete(() => _syncingPage = false);
  }

  Future<void> _moveOrAnimateCamera(CameraUpdate update) async {
    final controller = _controller;
    if (controller == null) return;
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      await controller.moveCamera(update);
      return;
    }
    await controller.animateCamera(update);
  }

  Future<void> _applyLocation(
    NearbyLocationSelection next, {
    bool animateToCenter = true,
  }) async {
    setState(() {
      _location = next;
      _showSearchAreaButton = false;
      _gpsMessage = null;
      _recomputeVisible();
    });
    _jumpCarouselToSelected();
    await saveNearbyLocation(next);
    if (!mounted) return;
    widget.onLocationChanged?.call(next);
    if (animateToCenter) {
      await _moveOrAnimateCamera(
        CameraUpdate.position(center: next.coordinates.geographic, zoom: 13.5),
      );
    }
  }

  Future<void> _chooseArea() async {
    final result = await Navigator.of(context).push<PickupPinSelection>(
      MaterialPageRoute(
        builder: (_) => PickupPinPickerScreen(
          initial: _location.coordinates,
          title: 'Choose your area',
          instructionText:
              'Drag the map to choose where to search nearby equipment.',
          confirmLabel: 'Show equipment near here',
          saveAsUsualPickup: false,
        ),
      ),
    );
    if (!mounted || result == null) return;
    final label = (result.city?.trim().isNotEmpty ?? false)
        ? result.city!.trim()
        : extractCityLabel(result.suggestedAddress) ??
              result.coordinates.formatted;
    await _applyLocation(
      _location.copyWith(coordinates: result.coordinates, label: label),
    );
  }

  Future<void> _useMyGps() async {
    if (_locating) return;
    setState(() {
      _locating = true;
      _gpsMessage = null;
    });
    try {
      final err = await ensureLocationPermission();
      if (err != null) {
        if (mounted) setState(() => _gpsMessage = err);
        return;
      }
      final pos = await geo.Geolocator.getCurrentPosition(
        locationSettings: const geo.LocationSettings(
          accuracy: geo.LocationAccuracy.high,
        ),
      );
      if (!mounted) return;
      final coords = PickupCoordinates(lat: pos.latitude, lng: pos.longitude);
      final details = await reverseGeocodePickupDetails(coords);
      final label =
          details.city ?? extractCityLabel(details.address) ?? 'Current GPS';
      if (!mounted) return;
      await _applyLocation(
        _location.copyWith(coordinates: coords, label: label),
      );
    } catch (_) {
      if (mounted) {
        setState(
          () => _gpsMessage =
              'Could not read GPS right now. Tap the top bar to pick an area.',
        );
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _searchThisArea() async {
    final center = _cameraCenter;
    if (center == null) return;
    setState(() => _showSearchAreaButton = false);
    final details = await reverseGeocodePickupDetails(center);
    final label =
        details.city ?? extractCityLabel(details.address) ?? center.formatted;
    if (!mounted) return;
    await _applyLocation(
      _location.copyWith(coordinates: center, label: label),
      animateToCenter: false,
    );
  }

  Future<void> _fitNearbyPins() async {
    final controller = _controller;
    if (controller == null) return;
    if (_visibleItems.isEmpty) {
      await _moveOrAnimateCamera(
        CameraUpdate.position(
          center: _location.coordinates.geographic,
          zoom: 13.5,
        ),
      );
      return;
    }
    final points = <Geographic>[
      _location.coordinates.geographic,
      for (final item in _visibleItems) item.coordinates.geographic,
    ];
    try {
      await _moveOrAnimateCamera(
        CameraUpdate.points(
          points,
          padding: const EdgeInsets.fromLTRB(48, 150, 48, 220),
          maxZoom: 16,
        ),
      );
    } catch (_) {
      // Ignore if map is still initializing.
    }
  }

  void _onPinTapped(NearbyEquipmentItem item) {
    if (item.mapKey == _selectedKey) {
      _onCardTapped(item);
      return;
    }
    setState(() => _selectedKey = item.mapKey);
    _jumpCarouselToSelected();
    unawaited(
      _moveOrAnimateCamera(
        CameraUpdate.position(center: item.coordinates.geographic, zoom: 15),
      ),
    );
  }

  void _onCardTapped(NearbyEquipmentItem item) {
    if (item.kind == NearbyMapPinKind.job && widget.onSelectJob != null) {
      widget.onSelectJob!(item);
      return;
    }
    if (widget.onSelectItem case final onSelect?) {
      onSelect(item);
      return;
    }
    Navigator.of(context).pop(item);
  }

  void _toggleLayer({bool? showEquipment, bool? showJobs}) {
    setState(() {
      if (showEquipment != null) _showEquipment = showEquipment;
      if (showJobs != null) _showJobs = showJobs;
      _recomputeVisible();
    });
    _jumpCarouselToSelected();
  }

  Widget _buildDefaultMap(BuildContext context) {
    final orderedPins = [
      for (final item in _visibleItems)
        if (item.mapKey != _selectedKey) item,
      for (final item in _visibleItems)
        if (item.mapKey == _selectedKey) item,
    ];

    return MapLibreMap(
      options: MapOptions(
        style: kPadaroMapStyle,
        initCamera: CameraUpdate.position(
          center:
              widget.initialFocusedItemId != null && _visibleItems.isNotEmpty
              ? _visibleItems
                    .firstWhere(
                      (i) => i.id == widget.initialFocusedItemId,
                      orElse: () => _visibleItems.first,
                    )
                    .coordinates
                    .geographic
              : _location.coordinates.geographic,
          zoom: widget.initialFocusedItemId != null ? 15 : 13.5,
        ),
        minZoom: 4,
        maxZoom: 20,
      ),
      onMapCreated: (controller) => _controller = controller,
      onCameraMoveEnd: (event) {
        if (!mounted) return;
        final nextCenter = PickupCoordinates(
          lat: event.camera.center.lat,
          lng: event.camera.center.lon,
        );
        final movedMeters = distanceMetersBetween(
          _location.coordinates,
          nextCenter,
        );
        setState(() {
          _cameraCenter = nextCenter;
          _showSearchAreaButton = movedMeters > 500;
        });
      },
      children: [
        WidgetLayer(
          markers: [
            Marker(
              point: _location.coordinates.geographic,
              size: const Size(30, 30),
              alignment: Alignment.center,
              child: const _ReferenceLocationDot(),
            ),
          ],
        ),
        buildNearbyPinWidgetLayer(
          orderedPins: orderedPins,
          selectedKey: _selectedKey,
          onPinTap: _onPinTapped,
        ),
        const SourceAttribution(),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final hasBothKinds = widget.items.isNotEmpty && widget.jobItems.isNotEmpty;
    final appBarTitle = hasBothKinds
        ? 'Nearby on map'
        : widget.jobItems.isNotEmpty
        ? 'Farm jobs near you'
        : 'Equipment near you';

    return Scaffold(
      appBar: ResidentAppBar(title: appBarTitle),
      body: Stack(
        children: [
          if (widget.mapBuilder case final customMapBuilder?)
            customMapBuilder(
              context,
              center: _location.coordinates,
              visibleItems: _visibleItems,
              selectedId: _selectedItem?.id,
              onPinTap: _onPinTapped,
              onCameraIdle: (nextCenter) {
                final movedMeters = distanceMetersBetween(
                  _location.coordinates,
                  nextCenter,
                );
                setState(() {
                  _cameraCenter = nextCenter;
                  _showSearchAreaButton = movedMeters > 500;
                });
              },
              onControllerCreated: (controller) => _controller = controller,
            )
          else
            _buildDefaultMap(context),
          // Top floating location bar + radius chips
          Positioned(
            top: PadaroSpace.md,
            left: PadaroSpace.md,
            right: PadaroSpace.md,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  button: true,
                  label:
                      'Change search area, currently near ${_location.label}',
                  child: Material(
                    elevation: 3,
                    borderRadius: BorderRadius.circular(PadaroRadius.pill),
                    color: colors.surface.withValues(alpha: 0.97),
                    child: InkWell(
                      onTap: _chooseArea,
                      borderRadius: BorderRadius.circular(PadaroRadius.pill),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: PadaroSpace.md,
                            vertical: PadaroSpace.sm + 2,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.location_on_rounded,
                                size: 20,
                                color: colors.primary,
                              ),
                              const SizedBox(width: PadaroSpace.sm),
                              Expanded(
                                child: Text(
                                  'Near ${_location.label}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelLarge?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: PadaroSpace.sm),
                              Text(
                                'Change',
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: colors.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: PadaroSpace.xs),
                if (hasBothKinds) ...[
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        FilterChip(
                          avatar: const Icon(
                            Icons.agriculture_rounded,
                            size: 16,
                          ),
                          label: Text('Equipment (${widget.items.length})'),
                          selected: _showEquipment,
                          onSelected: (value) =>
                              _toggleLayer(showEquipment: value),
                        ),
                        const SizedBox(width: PadaroSpace.xs),
                        FilterChip(
                          avatar: const Icon(
                            Icons.work_outline_rounded,
                            size: 16,
                          ),
                          label: Text('Jobs (${widget.jobItems.length})'),
                          selected: _showJobs,
                          onSelected: (value) => _toggleLayer(showJobs: value),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: PadaroSpace.xs),
                ],
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final radiusKm in kNearbyRadiusOptionsKm) ...[
                        ChoiceChip(
                          label: Text(
                            radiusKm == null ? 'All' : '${radiusKm.round()} km',
                          ),
                          selected: _location.radiusKm == radiusKm,
                          onSelected: (_) {
                            _applyLocation(
                              radiusKm == null
                                  ? _location.copyWith(clearRadius: true)
                                  : _location.copyWith(radiusKm: radiusKm),
                              animateToCenter: false,
                            );
                          },
                        ),
                        const SizedBox(width: PadaroSpace.xs),
                      ],
                      Chip(
                        avatar: Icon(
                          Icons.pin_drop_outlined,
                          size: 15,
                          color: colors.primary,
                        ),
                        label: Text('${_visibleItems.length} nearby'),
                      ),
                    ],
                  ),
                ),
                if (_showSearchAreaButton) ...[
                  const SizedBox(height: PadaroSpace.xs),
                  Center(
                    child: FilledButton.tonalIcon(
                      onPressed: _searchThisArea,
                      icon: const Icon(Icons.refresh_rounded, size: 16),
                      label: const Text('Search this area'),
                    ),
                  ),
                ],
              ],
            ),
          ),
          // Bottom carousel + GPS/fit FABs
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_gpsMessage case final msg?)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: PadaroSpace.md,
                        vertical: PadaroSpace.xs,
                      ),
                      child: PadaroErrorBanner(message: msg),
                    ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Padding(
                      padding: const EdgeInsets.only(
                        right: PadaroSpace.md,
                        bottom: PadaroSpace.sm,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          FloatingActionButton.small(
                            heroTag: 'nearby_map_gps_fab',
                            tooltip: 'Use my GPS location',
                            onPressed: _locating ? null : _useMyGps,
                            child: _locating
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.my_location_rounded),
                          ),
                          const SizedBox(height: PadaroSpace.sm),
                          FloatingActionButton.small(
                            heroTag: 'nearby_map_fit_fab',
                            tooltip: 'Fit nearby pins',
                            onPressed: _fitNearbyPins,
                            child: const Icon(Icons.fit_screen_rounded),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_visibleItems.isEmpty)
                    Container(
                      margin: const EdgeInsets.fromLTRB(
                        PadaroSpace.md,
                        0,
                        PadaroSpace.md,
                        PadaroSpace.md,
                      ),
                      padding: const EdgeInsets.all(PadaroSpace.md),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: BorderRadius.circular(PadaroRadius.lg),
                        boxShadow: PadaroShadows.card(colors),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            !_showEquipment && !_showJobs
                                ? 'Both Equipment and Jobs are hidden'
                                : _location.radiusKm != null
                                ? hasBothKinds
                                      ? 'No pinned results within ${_location.radiusKm!.round()} km'
                                      : widget.jobItems.isNotEmpty
                                      ? 'No pinned farm jobs within ${_location.radiusKm!.round()} km'
                                      : 'No pinned equipment within ${_location.radiusKm!.round()} km'
                                : hasBothKinds
                                ? 'No pinned results in this list yet'
                                : widget.jobItems.isNotEmpty
                                ? 'No pinned farm jobs in this list yet'
                                : 'No pinned equipment in this list yet',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: PadaroSpace.xs),
                          Wrap(
                            spacing: PadaroSpace.sm,
                            children: [
                              if (!_showEquipment || !_showJobs)
                                TextButton(
                                  onPressed: () => _toggleLayer(
                                    showEquipment: true,
                                    showJobs: true,
                                  ),
                                  child: const Text('Show all'),
                                ),
                              if (_location.radiusKm != null)
                                TextButton(
                                  onPressed: () => _applyLocation(
                                    _location.copyWith(clearRadius: true),
                                    animateToCenter: false,
                                  ),
                                  child: const Text('Show all areas'),
                                ),
                              OutlinedButton(
                                onPressed: _chooseArea,
                                child: const Text('Change area'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.only(bottom: PadaroSpace.md),
                      child: SizedBox(
                        height: math.max(
                          118,
                          70 + MediaQuery.textScalerOf(context).scale(48),
                        ),
                        child: PageView.builder(
                          controller: _pageController,
                          itemCount: _visibleItems.length,
                          onPageChanged: (index) {
                            if (_syncingPage) return;
                            final item = _visibleItems[index];
                            setState(() => _selectedKey = item.mapKey);
                            unawaited(
                              _moveOrAnimateCamera(
                                CameraUpdate.position(
                                  center: item.coordinates.geographic,
                                  zoom: 15,
                                ),
                              ),
                            );
                          },
                          itemBuilder: (context, index) {
                            final item = _visibleItems[index];
                            return Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: PadaroSpace.xs,
                              ),
                              child: NearbyEquipmentCard(
                                item: item,
                                selected: item.mapKey == _selectedKey,
                                onTap: () => _onCardTapped(item),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Builds the interactive [WidgetLayer] for nearby equipment and job pins.
@visibleForTesting
WidgetLayer buildNearbyPinWidgetLayer({
  required List<NearbyEquipmentItem> orderedPins,
  required String? selectedKey,
  required ValueChanged<NearbyEquipmentItem> onPinTap,
}) {
  return WidgetLayer(
    allowInteraction: true,
    markers: [
      for (final item in orderedPins)
        Marker(
          point: item.coordinates.geographic,
          size: const Size(92, 92),
          alignment: Alignment.bottomCenter,
          child: EquipmentPhotoMapPin(
            item: item,
            selected: item.mapKey == selectedKey,
            onTap: () => onPinTap(item),
          ),
        ),
    ],
  );
}

class _ReferenceLocationDot extends StatelessWidget {
  const _ReferenceLocationDot();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        color: const Color(0xFF2563EB).withValues(alpha: 0.22),
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Container(
        width: 14,
        height: 14,
        decoration: BoxDecoration(
          color: const Color(0xFF2563EB),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2.5),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.25),
              blurRadius: 4,
            ),
          ],
        ),
      ),
    );
  }
}
