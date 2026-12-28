import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart' as geo;
import 'package:http/http.dart' as http;
import 'package:maplibre/maplibre.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'resident_app_bar.dart';
import 'resident_theme.dart';
import 'resident_ui.dart';

/// Free OpenFreeMap Liberty vector style for MapLibre (no API key required).
const MapStyle kPadaroMapStyle = MapStyle.url(
  'https://tiles.openfreemap.org/styles/liberty',
);

/// Default map center (Malaybalay City, Bukidnon — PaDaro's launch area).
const PickupCoordinates kDefaultMapCenter = PickupCoordinates(
  lat: 8.1575,
  lng: 125.1278,
);

/// Distance threshold (meters) for borrower arrival detection.
const double kPickupArrivalThresholdMeters = 35;

const String _kSavedPinLatKey = 'padaro_usual_pickup_lat';
const String _kSavedPinLngKey = 'padaro_usual_pickup_lng';
const String _kSavedPinLabelKey = 'padaro_usual_pickup_label';

const String _kNearbyLatKey = 'padaro_nearby_lat';
const String _kNearbyLngKey = 'padaro_nearby_lng';
const String _kNearbyLabelKey = 'padaro_nearby_label';
const String _kNearbyRadiusKmKey = 'padaro_nearby_radius_km';

/// Quick Bukidnon town presets for one-tap jumping in the pin picker.
const List<({String label, PickupCoordinates coords})> kMapPresets = [
  (label: 'Malaybalay', coords: PickupCoordinates(lat: 8.1575, lng: 125.1278)),
  (label: 'Valencia', coords: PickupCoordinates(lat: 7.9064, lng: 125.0942)),
  (
    label: 'Manolo Fortich',
    coords: PickupCoordinates(lat: 8.3686, lng: 124.8644),
  ),
  (label: 'Maramag', coords: PickupCoordinates(lat: 7.7628, lng: 125.0053)),
];

/// A pinned geographic pickup point for an equipment listing.
@immutable
class PickupCoordinates {
  const PickupCoordinates({required this.lat, required this.lng});

  final double lat;
  final double lng;

  Geographic get geographic => Geographic(lon: lng, lat: lat);

  Position get position => geographic;

  String get formatted =>
      '${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)}';

  static PickupCoordinates? fromRow(Map<String, dynamic> row) {
    final lat = (row['pickup_lat'] as num?)?.toDouble();
    final lng = (row['pickup_lng'] as num?)?.toDouble();
    if (lat == null || lng == null || !lat.isFinite || !lng.isFinite) {
      return null;
    }
    return PickupCoordinates(lat: lat, lng: lng);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PickupCoordinates && other.lat == lat && other.lng == lng;

  @override
  int get hashCode => Object.hash(lat, lng);
}

/// Result returned when an owner confirms a pickup pin on the map.
@immutable
class PickupPinSelection {
  const PickupPinSelection({
    required this.coordinates,
    this.suggestedAddress,
    this.city,
  });

  final PickupCoordinates coordinates;
  final String? suggestedAddress;
  final String? city;
}

/// Persists the owner's most recently confirmed pickup pin locally so they can
/// reuse it in one tap on future listings.
Future<void> saveUsualPickupPin(
  PickupCoordinates coords, {
  String? label,
}) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_kSavedPinLatKey, coords.lat);
    await prefs.setDouble(_kSavedPinLngKey, coords.lng);
    if (label != null && label.trim().isNotEmpty) {
      await prefs.setString(_kSavedPinLabelKey, label.trim());
    }
  } catch (_) {
    // Non-critical convenience cache.
  }
}

/// Loads the owner's previously saved usual pickup pin, if any.
Future<PickupPinSelection?> loadUsualPickupPin() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final lat = prefs.getDouble(_kSavedPinLatKey);
    final lng = prefs.getDouble(_kSavedPinLngKey);
    if (lat == null || lng == null) return null;
    return PickupPinSelection(
      coordinates: PickupCoordinates(lat: lat, lng: lng),
      suggestedAddress: prefs.getString(_kSavedPinLabelKey),
    );
  } catch (_) {
    return null;
  }
}

/// Computes great-circle distance in meters between two coordinates using the
/// Haversine formula (pure Dart, safe in headless unit tests).
double distanceMetersBetween(PickupCoordinates a, PickupCoordinates b) {
  const earthRadiusMeters = 6371000.0;
  final dLat = (b.lat - a.lat) * (math.pi / 180.0);
  final dLng = (b.lng - a.lng) * (math.pi / 180.0);
  final lat1 = a.lat * (math.pi / 180.0);
  final lat2 = b.lat * (math.pi / 180.0);
  final sinHalfLat = math.sin(dLat / 2);
  final sinHalfLng = math.sin(dLng / 2);
  final h =
      sinHalfLat * sinHalfLat +
      math.cos(lat1) * math.cos(lat2) * sinHalfLng * sinHalfLng;
  return 2 * earthRadiusMeters * math.asin(math.sqrt(h.clamp(0.0, 1.0)));
}

/// Formats a distance in meters into a compact nearby label (`450 m`, `1.5 km`, `14 km`).
String formatNearbyDistance(double meters) {
  if (meters < 1000) return '${meters.round()} m';
  if (meters < 10000) return '${(meters / 1000).toStringAsFixed(1)} km';
  return '${(meters / 1000).round()} km';
}

/// User-selected search center and optional radius for "Near me" browsing.
@immutable
class NearbyLocationSelection {
  const NearbyLocationSelection({
    required this.coordinates,
    required this.label,
    this.radiusKm,
  });

  final PickupCoordinates coordinates;
  final String label;
  final double? radiusKm;

  NearbyLocationSelection copyWith({
    PickupCoordinates? coordinates,
    String? label,
    double? radiusKm,
    bool clearRadius = false,
  }) {
    return NearbyLocationSelection(
      coordinates: coordinates ?? this.coordinates,
      label: label ?? this.label,
      radiusKm: clearRadius ? null : (radiusKm ?? this.radiusKm),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is NearbyLocationSelection &&
          other.coordinates == coordinates &&
          other.label == label &&
          other.radiusKm == radiusKm;

  @override
  int get hashCode => Object.hash(coordinates, label, radiusKm);
}

/// Shared in-memory mirror of the persisted nearby search area so Explore,
/// NearbyEquipmentMapScreen, and the Jobs map stay synchronized immediately.
final ValueNotifier<NearbyLocationSelection?> padaroNearbyLocation =
    ValueNotifier<NearbyLocationSelection?>(null);

/// Persists the user's selected nearby search location and radius.
Future<void> saveNearbyLocation(NearbyLocationSelection selection) async {
  padaroNearbyLocation.value = selection;
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_kNearbyLatKey, selection.coordinates.lat);
    await prefs.setDouble(_kNearbyLngKey, selection.coordinates.lng);
    await prefs.setString(_kNearbyLabelKey, selection.label);
    if (selection.radiusKm != null) {
      await prefs.setDouble(_kNearbyRadiusKmKey, selection.radiusKm!);
    } else {
      await prefs.remove(_kNearbyRadiusKmKey);
    }
  } catch (_) {
    // Non-critical convenience cache.
  }
}

/// Loads the user's previously selected nearby search location, if any.
Future<NearbyLocationSelection?> loadNearbyLocation() async {
  final before = padaroNearbyLocation.value;
  NearbyLocationSelection? loaded;
  try {
    final prefs = await SharedPreferences.getInstance();
    final lat = prefs.getDouble(_kNearbyLatKey);
    final lng = prefs.getDouble(_kNearbyLngKey);
    if (lat != null && lng != null) {
      final label = prefs.getString(_kNearbyLabelKey);
      loaded = NearbyLocationSelection(
        coordinates: PickupCoordinates(lat: lat, lng: lng),
        label: (label != null && label.trim().isNotEmpty)
            ? label.trim()
            : PickupCoordinates(lat: lat, lng: lng).formatted,
        radiusKm: prefs.getDouble(_kNearbyRadiusKmKey),
      );
    }
  } catch (_) {
    loaded = null;
  }
  if (padaroNearbyLocation.value == before) {
    padaroNearbyLocation.value = loaded;
  }
  return loaded;
}

/// Clears the persisted nearby search location.
Future<void> clearNearbyLocation() async {
  padaroNearbyLocation.value = null;
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kNearbyLatKey);
    await prefs.remove(_kNearbyLngKey);
    await prefs.remove(_kNearbyLabelKey);
    await prefs.remove(_kNearbyRadiusKmKey);
  } catch (_) {
    // Non-critical convenience cache.
  }
}

/// Extracts the city/municipality segment from a comma-separated address.
String? extractCityLabel(String? address) {
  if (address == null) return null;
  final parts = address
      .split(',')
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();
  if (parts.isEmpty) return null;
  return parts.last;
}

/// Result of reverse geocoding coordinates into a street address and city.
@immutable
class ReverseGeocodeResult {
  const ReverseGeocodeResult({this.address, this.city});

  final String? address;
  final String? city;
}

/// Free OpenStreetMap Nominatim reverse geocoding returning both the full
/// street/landmark label and the city/municipality name.
Future<ReverseGeocodeResult> reverseGeocodePickupDetails(
  PickupCoordinates coords,
) async {
  try {
    final uri = Uri.parse(
      'https://nominatim.openstreetmap.org/reverse'
      '?format=jsonv2&lat=${coords.lat}&lon=${coords.lng}&zoom=18&addressdetails=1',
    );
    final response = await http
        .get(uri, headers: {'User-Agent': 'PaDaro-Mobile/1.0'})
        .timeout(const Duration(seconds: 6));
    if (response.statusCode != 200) return const ReverseGeocodeResult();
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    final address = body['address'] as Map<String, dynamic>?;
    String? resolvedAddress;
    String? resolvedCity;
    if (address != null) {
      final parts = <String>[
        for (final key in const [
          'amenity',
          'building',
          'road',
          'neighbourhood',
          'suburb',
          'quarter',
          'village',
          'city',
        ])
          if (address[key] is String &&
              (address[key] as String).trim().isNotEmpty)
            (address[key] as String).trim(),
      ];
      final deduped = <String>[];
      for (final p in parts) {
        if (!deduped.contains(p)) deduped.add(p);
        if (deduped.length == 3) break;
      }
      if (deduped.isNotEmpty) resolvedAddress = deduped.join(', ');

      for (final key in const [
        'city',
        'town',
        'municipality',
        'city_district',
        'village',
        'county',
        'state_district',
        'state',
      ]) {
        final value = address[key];
        if (value is String && value.trim().isNotEmpty) {
          resolvedCity = value.trim();
          break;
        }
      }
    }
    if (resolvedAddress == null) {
      final display = (body['display_name'] as String?)?.trim();
      if (display != null && display.isNotEmpty) {
        resolvedAddress = display
            .split(',')
            .take(2)
            .map((s) => s.trim())
            .join(', ');
      }
    }
    resolvedCity ??= extractCityLabel(resolvedAddress);
    return ReverseGeocodeResult(address: resolvedAddress, city: resolvedCity);
  } catch (_) {
    // Graceful fallback to coordinates only.
  }
  return const ReverseGeocodeResult();
}

/// Free OpenStreetMap Nominatim reverse geocoding to turn coordinates into a
/// readable street/landmark label. Returns `null` if offline or rate-limited.
Future<String?> reverseGeocodePickup(PickupCoordinates coords) async =>
    (await reverseGeocodePickupDetails(coords)).address;

enum _TravelMode {
  foot('Walk', 'foot', Icons.directions_walk_rounded),
  driving('Drive', 'driving', Icons.directions_car_outlined);

  const _TravelMode(this.label, this.osrmProfile, this.icon);
  final String label;
  final String osrmProfile;
  final IconData icon;
}

@immutable
class RouteTurnStep {
  const RouteTurnStep({
    required this.instruction,
    required this.distanceMeters,
    required this.maneuverType,
    this.modifier,
  });

  final String instruction;
  final double distanceMeters;
  final String maneuverType;
  final String? modifier;

  IconData get icon {
    if (maneuverType == 'arrive') return Icons.flag_rounded;
    final mod = modifier ?? '';
    if (mod.contains('left')) return Icons.turn_left_rounded;
    if (mod.contains('right')) return Icons.turn_right_rounded;
    if (mod.contains('uturn')) return Icons.u_turn_left_rounded;
    return Icons.straight_rounded;
  }
}

class _OsrmRoute {
  const _OsrmRoute({
    required this.points,
    required this.distanceMeters,
    required this.durationSeconds,
    this.nextStep,
  });

  final List<Position> points;
  final double distanceMeters;
  final double durationSeconds;
  final RouteTurnStep? nextStep;
}

/// Parses a human-friendly next-turn instruction from OSRM `legs[0].steps`.
RouteTurnStep? parseNextOsrmStep(Map<String, dynamic> routeJson) {
  final legs = routeJson['legs'] as List<dynamic>?;
  if (legs == null || legs.isEmpty) return null;
  final firstLeg = legs.first as Map<String, dynamic>;
  final steps = firstLeg['steps'] as List<dynamic>?;
  if (steps == null || steps.isEmpty) return null;

  // Prefer the upcoming maneuver (index 1 if available) so the user sees the
  // next turn ahead, falling back to step 0 when already on the final segment.
  final step = (steps.length > 1 ? steps[1] : steps[0]) as Map<String, dynamic>;
  final maneuver = step['maneuver'] as Map<String, dynamic>? ?? const {};
  final type = (maneuver['type'] as String?) ?? 'continue';
  final modifier = maneuver['modifier'] as String?;
  final road = (step['name'] as String?)?.trim() ?? '';
  final dist =
      ((steps.first as Map<String, dynamic>)['distance'] as num?)?.toDouble() ??
      (step['distance'] as num?)?.toDouble() ??
      0;

  final verb = switch (type) {
    'arrive' => 'Arrive at pickup spot',
    'depart' => road.isNotEmpty ? 'Head along $road' : 'Head toward pickup',
    'roundabout' || 'rotary' =>
      road.isNotEmpty ? 'Take roundabout onto $road' : 'Enter roundabout',
    _ => switch (modifier) {
      'left' => road.isNotEmpty ? 'Turn left onto $road' : 'Turn left',
      'slight left' =>
        road.isNotEmpty ? 'Keep left onto $road' : 'Keep slight left',
      'sharp left' =>
        road.isNotEmpty ? 'Sharp left onto $road' : 'Turn sharp left',
      'right' => road.isNotEmpty ? 'Turn right onto $road' : 'Turn right',
      'slight right' =>
        road.isNotEmpty ? 'Keep right onto $road' : 'Keep slight right',
      'sharp right' =>
        road.isNotEmpty ? 'Sharp right onto $road' : 'Turn sharp right',
      'uturn' => 'Make a U-turn',
      _ => road.isNotEmpty ? 'Continue on $road' : 'Continue straight',
    },
  };

  return RouteTurnStep(
    instruction: verb,
    distanceMeters: dist,
    maneuverType: type,
    modifier: modifier,
  );
}

/// Ensures location services are enabled and permissions are granted.
/// Returns a user-facing error message if unavailable, or `null` if ready.
Future<String?> ensureLocationPermission() async {
  final serviceEnabled = await geo.Geolocator.isLocationServiceEnabled();
  if (!serviceEnabled) {
    return 'Turn on GPS / Location Services on your phone to use live location.';
  }
  var permission = await geo.Geolocator.checkPermission();
  if (permission == geo.LocationPermission.denied) {
    permission = await geo.Geolocator.requestPermission();
  }
  if (permission == geo.LocationPermission.denied) {
    return 'Location permission is needed to show your live GPS position.';
  }
  if (permission == geo.LocationPermission.deniedForever) {
    return 'Location permission is permanently denied. Enable it in Settings.';
  }
  return null;
}

/// Compact form field used in Add Listing and Edit Listing to pick, reuse, or
/// clear a MapLibre pickup pin.
class PickupPinField extends StatefulWidget {
  const PickupPinField({
    super.key,
    required this.coordinates,
    required this.enabled,
    required this.onChanged,
    this.onSuggestedLandmark,
  });

  final PickupCoordinates? coordinates;
  final bool enabled;
  final ValueChanged<PickupCoordinates?> onChanged;
  final ValueChanged<String>? onSuggestedLandmark;

  @override
  State<PickupPinField> createState() => _PickupPinFieldState();
}

class _PickupPinFieldState extends State<PickupPinField> {
  PickupPinSelection? _usualPin;
  String? _resolvedLabel;

  @override
  void initState() {
    super.initState();
    _loadUsual();
  }

  Future<void> _loadUsual() async {
    final saved = await loadUsualPickupPin();
    if (mounted && saved != null) {
      setState(() => _usualPin = saved);
    }
  }

  Future<void> _openPicker(BuildContext context) async {
    final result = await Navigator.of(context).push<PickupPinSelection>(
      MaterialPageRoute(
        builder: (_) => PickupPinPickerScreen(initial: widget.coordinates),
      ),
    );
    if (result != null && mounted) {
      setState(() {
        _usualPin = result;
        _resolvedLabel = result.suggestedAddress;
      });
      widget.onChanged(result.coordinates);
      if (result.suggestedAddress case final label? when label.isNotEmpty) {
        widget.onSuggestedLandmark?.call(label);
      }
    }
  }

  void _applyUsualPin() {
    final usual = _usualPin;
    if (usual == null) return;
    setState(() => _resolvedLabel = usual.suggestedAddress);
    widget.onChanged(usual.coordinates);
    if (usual.suggestedAddress case final label? when label.isNotEmpty) {
      widget.onSuggestedLandmark?.call(label);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final status = PadaroStatusColors.of(context);
    final pinned = widget.coordinates != null;

    return Container(
      padding: const EdgeInsets.all(PadaroSpace.md),
      decoration: BoxDecoration(
        color: pinned
            ? status.background[PadaroTone.success]
            : colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(PadaroRadius.md),
        border: Border.all(
          color: pinned
              ? status.foreground[PadaroTone.success]!.withValues(alpha: 0.35)
              : colors.outlineVariant,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                pinned
                    ? Icons.pin_drop_rounded
                    : Icons.add_location_alt_outlined,
                size: 20,
                color: pinned
                    ? status.foreground[PadaroTone.success]
                    : colors.primary,
              ),
              const SizedBox(width: PadaroSpace.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      pinned ? 'Pickup pin set on map' : 'Pickup map pin',
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: pinned
                            ? status.foreground[PadaroTone.success]
                            : colors.onSurface,
                      ),
                    ),
                    const SizedBox(height: PadaroSpace.xs),
                    Text(
                      pinned
                          ? (_resolvedLabel != null
                                ? '$_resolvedLabel (${widget.coordinates!.formatted})'
                                : 'GPS: ${widget.coordinates!.formatted} · Live directions enabled after approval.')
                          : 'Drag the map to pin your handover spot so approved renters get live GPS directions.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: PadaroSpace.sm),
          Wrap(
            spacing: PadaroSpace.sm,
            runSpacing: PadaroSpace.xs,
            children: [
              OutlinedButton.icon(
                onPressed: widget.enabled ? () => _openPicker(context) : null,
                icon: Icon(
                  pinned
                      ? Icons.edit_location_alt_outlined
                      : Icons.map_outlined,
                  size: 18,
                ),
                label: Text(pinned ? 'Change map pin' : 'Pin pickup on map'),
              ),
              if (!pinned && _usualPin != null)
                OutlinedButton.icon(
                  onPressed: widget.enabled ? _applyUsualPin : null,
                  icon: const Icon(Icons.bookmark_outline_rounded, size: 18),
                  label: const Text('Use my usual spot'),
                ),
              if (pinned)
                TextButton(
                  onPressed: widget.enabled
                      ? () {
                          setState(() => _resolvedLabel = null);
                          widget.onChanged(null);
                        }
                      : null,
                  style: PadaroButtonStyles.dangerText(context),
                  child: const Text('Remove pin'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Full-screen MapLibre map with Grab/Uber-style center-pin dragging, free
/// Nominatim reverse geocoding, Bukidnon town preset chips, GPS lock, and an
/// out-of-area sanity warning.
class PickupPinPickerScreen extends StatefulWidget {
  const PickupPinPickerScreen({
    super.key,
    this.initial,
    this.title = 'Pin pickup location',
    this.instructionText = 'Drag the map or tap to position the pickup pin.',
    this.confirmLabel = 'Confirm pickup pin',
    this.saveAsUsualPickup = true,
  });

  final PickupCoordinates? initial;
  final String title;
  final String instructionText;
  final String confirmLabel;
  final bool saveAsUsualPickup;

  @override
  State<PickupPinPickerScreen> createState() => _PickupPinPickerScreenState();
}

class _PickupPinPickerScreenState extends State<PickupPinPickerScreen> {
  MapController? _controller;
  late PickupCoordinates _selected = widget.initial ?? kDefaultMapCenter;
  bool _dragging = false;
  bool _locating = false;
  bool _lookingUpAddress = false;
  String? _resolvedAddress;
  String? _resolvedCity;
  String? _gpsMessage;
  Timer? _geocodeDebounce;

  @override
  void initState() {
    super.initState();
    _scheduleReverseGeocode(_selected);
  }

  @override
  void dispose() {
    _geocodeDebounce?.cancel();
    super.dispose();
  }

  void _scheduleReverseGeocode(PickupCoordinates target) {
    _geocodeDebounce?.cancel();
    setState(() => _lookingUpAddress = true);
    _geocodeDebounce = Timer(const Duration(milliseconds: 550), () async {
      final details = await reverseGeocodePickupDetails(target);
      if (!mounted || target != _selected) return;
      setState(() {
        _resolvedAddress = details.address;
        _resolvedCity = details.city;
        _lookingUpAddress = false;
      });
    });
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

  Future<void> _moveTo(PickupCoordinates coords, {double zoom = 17}) async {
    setState(() {
      _selected = coords;
      _gpsMessage = null;
    });
    _scheduleReverseGeocode(coords);
    await _moveOrAnimateCamera(
      CameraUpdate.position(center: coords.geographic, zoom: zoom),
    );
  }

  Future<void> _useCurrentLocation() async {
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
      await _moveTo(PickupCoordinates(lat: pos.latitude, lng: pos.longitude));
    } catch (_) {
      if (mounted) {
        setState(
          () => _gpsMessage =
              'Could not read GPS right now. Drag the map to place the pin.',
        );
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _confirm() async {
    if (widget.saveAsUsualPickup) {
      await saveUsualPickupPin(_selected, label: _resolvedAddress);
    }
    if (!mounted) return;
    Navigator.of(context).pop(
      PickupPinSelection(
        coordinates: _selected,
        suggestedAddress: _resolvedAddress,
        city: _resolvedCity,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      appBar: ResidentAppBar(title: widget.title),
      body: Stack(
        children: [
          MapLibreMap(
            options: MapOptions(
              style: kPadaroMapStyle,
              initCamera: CameraUpdate.position(
                center: _selected.geographic,
                zoom: widget.initial != null ? 17 : 15.5,
              ),
              minZoom: 4,
              maxZoom: 20,
            ),
            onMapCreated: (controller) => _controller = controller,
            onCameraMoveStart: (_) {
              if (!_dragging) setState(() => _dragging = true);
            },
            onCameraMoveEnd: (event) {
              final next = PickupCoordinates(
                lat: event.camera.center.lat,
                lng: event.camera.center.lon,
              );
              setState(() {
                _dragging = false;
                _selected = next;
                _gpsMessage = null;
              });
              _scheduleReverseGeocode(next);
            },
            onClick: (event) {
              _moveTo(
                PickupCoordinates(lat: event.point.lat, lng: event.point.lon),
                zoom: 17,
              );
            },
            children: const [SourceAttribution()],
          ),
          // Fixed Grab/Uber-style center pin overlay
          IgnorePointer(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedSlide(
                    duration: PadaroMotion.of(context, PadaroMotion.quick),
                    curve: Curves.easeOut,
                    offset: _dragging
                        ? const Offset(0, -0.72)
                        : const Offset(0, -0.5),
                    child: _MapPinBadge(
                      icon: Icons.location_pin,
                      color: colors.error,
                    ),
                  ),
                  AnimatedContainer(
                    duration: PadaroMotion.of(context, PadaroMotion.quick),
                    width: _dragging ? 12 : 8,
                    height: _dragging ? 5 : 4,
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(
                        alpha: _dragging ? 0.22 : 0.35,
                      ),
                      borderRadius: BorderRadius.circular(PadaroRadius.sm),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Top instruction + quick Bukidnon town preset chips
          Positioned(
            top: PadaroSpace.md,
            left: PadaroSpace.md,
            right: PadaroSpace.md,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Material(
                  elevation: 2,
                  borderRadius: BorderRadius.circular(PadaroRadius.md),
                  color: colors.surface.withValues(alpha: 0.96),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: PadaroSpace.md,
                      vertical: PadaroSpace.sm,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.open_with_rounded,
                          size: 18,
                          color: colors.primary,
                        ),
                        const SizedBox(width: PadaroSpace.sm),
                        Expanded(
                          child: Text(
                            widget.instructionText,
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: PadaroSpace.xs),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final preset in kMapPresets) ...[
                        ActionChip(
                          avatar: Icon(
                            Icons.place_outlined,
                            size: 16,
                            color: colors.primary,
                          ),
                          label: Text(preset.label),
                          backgroundColor: colors.surface.withValues(
                            alpha: 0.96,
                          ),
                          onPressed: () => _moveTo(preset.coords, zoom: 16.5),
                        ),
                        const SizedBox(width: PadaroSpace.xs),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          // GPS button anchored above bottom confirmation sheet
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
                  Align(
                    alignment: Alignment.centerRight,
                    child: Padding(
                      padding: const EdgeInsets.only(right: PadaroSpace.md),
                      child: FloatingActionButton.small(
                        heroTag: 'pickup_pin_gps_fab',
                        tooltip: 'Use my current GPS location',
                        onPressed: _locating ? null : _useCurrentLocation,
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
                    ),
                  ),
                  Container(
                    margin: const EdgeInsets.all(PadaroSpace.md),
                    padding: const EdgeInsets.all(PadaroSpace.md),
                    decoration: BoxDecoration(
                      color: colors.surface,
                      borderRadius: BorderRadius.circular(PadaroRadius.lg),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.14),
                          blurRadius: 16,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_gpsMessage case final msg?) ...[
                          PadaroErrorBanner(message: msg),
                          const SizedBox(height: PadaroSpace.sm),
                        ],
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.pin_drop_rounded,
                              color: colors.error,
                              size: 20,
                            ),
                            const SizedBox(width: PadaroSpace.xs),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _lookingUpAddress
                                        ? 'Looking up street name…'
                                        : (_resolvedAddress ??
                                              'Selected pin: ${_selected.formatted}'),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.labelLarge?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: PadaroSpace.xs),
                                  Text(
                                    'Selected pin: ${_selected.formatted}',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: colors.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: PadaroSpace.md),
                        FilledButton.icon(
                          onPressed: _confirm,
                          icon: const Icon(Icons.check_rounded, size: 18),
                          label: Text(widget.confirmLabel),
                        ),
                      ],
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

/// Full-screen MapLibre real-time GPS & directions screen for the borrower
/// (receiver) heading to the pickup location.
class PickupDirectionsScreen extends StatefulWidget {
  const PickupDirectionsScreen({
    super.key,
    required this.pickup,
    required this.itemTitle,
    this.pickupLandmark,
    this.isOwnerPreview = false,
    this.onMessageOwner,
  });

  final PickupCoordinates pickup;
  final String itemTitle;
  final String? pickupLandmark;
  final bool isOwnerPreview;
  final VoidCallback? onMessageOwner;

  @override
  State<PickupDirectionsScreen> createState() => _PickupDirectionsScreenState();
}

class _PickupDirectionsScreenState extends State<PickupDirectionsScreen> {
  MapController? _controller;
  StreamSubscription<geo.Position>? _gpsSubscription;
  PickupCoordinates? _userLocation;
  PickupCoordinates? _lastRoutedFrom;
  _OsrmRoute? _route;
  _TravelMode _travelMode = _TravelMode.foot;
  bool _loadingGps = true;
  bool _loadingRoute = false;
  int _routeRequestId = 0;
  bool _hasFittedBounds = false;
  bool _followUser = false;
  String? _gpsError;
  String? _routeNotice;

  @override
  void initState() {
    super.initState();
    _startLiveGps();
  }

  @override
  void dispose() {
    _gpsSubscription?.cancel();
    super.dispose();
  }

  Future<void> _startLiveGps() async {
    setState(() {
      _loadingGps = true;
      _gpsError = null;
    });
    final permissionError = await ensureLocationPermission();
    if (!mounted) return;
    if (permissionError != null) {
      setState(() {
        _loadingGps = false;
        _gpsError = permissionError;
      });
      return;
    }

    try {
      final initial = await geo.Geolocator.getCurrentPosition(
        locationSettings: const geo.LocationSettings(
          accuracy: geo.LocationAccuracy.high,
        ),
      );
      if (!mounted) return;
      _onGpsUpdate(initial);
    } catch (_) {
      // Stream below will still deliver fixes once GPS locks.
    }

    _gpsSubscription?.cancel();
    _gpsSubscription =
        geo.Geolocator.getPositionStream(
          locationSettings: const geo.LocationSettings(
            accuracy: geo.LocationAccuracy.high,
            distanceFilter: 5,
          ),
        ).listen(
          _onGpsUpdate,
          onError: (_) {
            if (mounted) {
              setState(() {
                _loadingGps = false;
                _gpsError =
                    'Live GPS signal interrupted. Check location settings.';
              });
            }
          },
        );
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

  void _onGpsUpdate(geo.Position pos) {
    if (!mounted) return;
    final next = PickupCoordinates(lat: pos.latitude, lng: pos.longitude);
    setState(() {
      _userLocation = next;
      _loadingGps = false;
      _gpsError = null;
    });

    if (_followUser) {
      unawaited(
        _moveOrAnimateCamera(
          CameraUpdate.position(center: next.geographic, zoom: 17.5),
        ),
      );
    } else if (!_hasFittedBounds) {
      _hasFittedBounds = true;
      _fitUserAndPickup(next);
    }

    final shouldReroute =
        _lastRoutedFrom == null ||
        geo.Geolocator.distanceBetween(
              _lastRoutedFrom!.lat,
              _lastRoutedFrom!.lng,
              next.lat,
              next.lng,
            ) >=
            20;
    if (shouldReroute) {
      _fetchRoute(next);
    }
  }

  Future<void> _fitUserAndPickup(PickupCoordinates user) async {
    final controller = _controller;
    if (controller == null) return;
    try {
      await _moveOrAnimateCamera(
        CameraUpdate.points(
          [user.geographic, widget.pickup.geographic],
          padding: const EdgeInsets.fromLTRB(56, 130, 56, 260),
          maxZoom: 17,
        ),
      );
    } catch (_) {
      // Ignore if map is still initializing.
    }
  }

  Future<void> _fetchRoute(PickupCoordinates origin) async {
    final requestId = ++_routeRequestId;
    setState(() {
      _loadingRoute = true;
      _routeNotice = null;
    });
    _lastRoutedFrom = origin;
    try {
      final profile = _travelMode.osrmProfile;
      final uri = Uri.parse(
        'https://router.project-osrm.org/route/v1/$profile/'
        '${origin.lng},${origin.lat};${widget.pickup.lng},${widget.pickup.lat}'
        '?overview=full&geometries=geojson&steps=true',
      );
      final response = await http
          .get(uri, headers: {'User-Agent': 'PaDaro-Mobile/1.0'})
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) {
        throw Exception('HTTP ${response.statusCode}');
      }
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final routes = body['routes'] as List<dynamic>?;
      if (routes == null || routes.isEmpty) {
        throw Exception('No route found');
      }
      final first = routes.first as Map<String, dynamic>;
      final geometry = first['geometry'] as Map<String, dynamic>;
      final coords = geometry['coordinates'] as List<dynamic>;
      final points = coords
          .map((pair) {
            final list = pair as List<dynamic>;
            return Geographic(
              lon: (list[0] as num).toDouble(),
              lat: (list[1] as num).toDouble(),
            );
          })
          .toList(growable: false);
      if (!mounted || requestId != _routeRequestId) return;
      setState(() {
        _route = _OsrmRoute(
          points: points,
          distanceMeters: (first['distance'] as num).toDouble(),
          durationSeconds: (first['duration'] as num).toDouble(),
          nextStep: parseNextOsrmStep(first),
        );
      });
    } catch (_) {
      if (!mounted || requestId != _routeRequestId) return;
      setState(() {
        _route = null;
        _routeNotice =
            'Road route unavailable right now—showing straight-line distance.';
      });
    } finally {
      if (mounted && requestId == _routeRequestId) {
        setState(() => _loadingRoute = false);
      }
    }
  }

  Future<void> _openExternalMaps() async {
    final uri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1'
      '&destination=${widget.pickup.lat},${widget.pickup.lng}'
      '&travelmode=${_travelMode == _TravelMode.foot ? 'walking' : 'driving'}',
    );
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not open Google Maps on this device.'),
        ),
      );
    }
  }

  double? get _directDistanceMeters {
    final user = _userLocation;
    if (user == null) return null;
    return geo.Geolocator.distanceBetween(
      user.lat,
      user.lng,
      widget.pickup.lat,
      widget.pickup.lng,
    );
  }

  bool get _hasArrived {
    final dist = _directDistanceMeters;
    return !widget.isOwnerPreview &&
        dist != null &&
        dist <= kPickupArrivalThresholdMeters;
  }

  String _formatDistance(double meters) {
    if (meters < 1000) return '${meters.round()} m';
    return '${(meters / 1000).toStringAsFixed(1)} km';
  }

  String _formatDuration(double seconds) {
    final mins = (seconds / 60).ceil();
    if (mins < 60) return '$mins min';
    final hrs = mins ~/ 60;
    final rem = mins % 60;
    return rem == 0 ? '${hrs}h' : '${hrs}h ${rem}m';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final status = PadaroStatusColors.of(context);
    final user = _userLocation;

    final routeLinePoints =
        _route?.points ??
        (user != null ? [user.position, widget.pickup.position] : <Position>[]);

    final displayedDistance = _route?.distanceMeters ?? _directDistanceMeters;
    final nextStep = _route?.nextStep;

    return Scaffold(
      appBar: ResidentAppBar(
        title: widget.isOwnerPreview
            ? 'Pickup pin preview'
            : 'Directions to pickup',
      ),
      body: Stack(
        children: [
          MapLibreMap(
            options: MapOptions(
              style: kPadaroMapStyle,
              initCamera: CameraUpdate.position(
                center: widget.pickup.geographic,
                zoom: 16,
              ),
              minZoom: 4,
              maxZoom: 20,
            ),
            onMapCreated: (controller) {
              _controller = controller;
              if (_userLocation != null && !_hasFittedBounds) {
                _hasFittedBounds = true;
                _fitUserAndPickup(_userLocation!);
              }
            },
            onCameraMoveStart: (event) {
              if (_followUser && event.reason == CameraChangeReason.gesture) {
                setState(() => _followUser = false);
              }
            },
            layers: [
              if (routeLinePoints.length >= 2)
                PolylineLayer(
                  polylines: [
                    Feature(geometry: LineString.from(routeLinePoints)),
                  ],
                  color: Expression.literal(colors.primary),
                  width: const Expression.literal(5),
                  opacity: const Expression.literal(0.9),
                ),
            ],
            children: [
              WidgetLayer(
                markers: [
                  Marker(
                    point: widget.pickup.geographic,
                    size: const Size(44, 44),
                    alignment: Alignment.bottomCenter,
                    child: _MapPinBadge(
                      icon: Icons.location_pin,
                      color: colors.error,
                    ),
                  ),
                  if (user != null)
                    Marker(
                      point: user.geographic,
                      size: const Size(26, 26),
                      alignment: Alignment.center,
                      child: const _LiveUserDot(),
                    ),
                ],
              ),
              const SourceAttribution(),
            ],
          ),
          // Top live GPS status + Walk/Drive toggle + Next-turn banner
          Positioned(
            top: PadaroSpace.md,
            left: PadaroSpace.md,
            right: PadaroSpace.md,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Material(
                  elevation: 2,
                  borderRadius: BorderRadius.circular(PadaroRadius.md),
                  color: colors.surface.withValues(alpha: 0.96),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: PadaroSpace.md,
                      vertical: PadaroSpace.sm,
                    ),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final stackToggle =
                            MediaQuery.textScalerOf(context).scale(1) >= 1.25 ||
                            constraints.maxWidth < 340;
                        final gpsStatus = Semantics(
                          container: true,
                          liveRegion: true,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: user != null
                                      ? status.foreground[PadaroTone.success]
                                      : colors.outline,
                                ),
                              ),
                              const SizedBox(width: PadaroSpace.sm),
                              Flexible(
                                child: Text(
                                  _loadingGps
                                      ? 'Finding your live GPS…'
                                      : user != null
                                      ? 'Live GPS active'
                                      : 'GPS unavailable',
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                        final modeToggle = SegmentedButton<_TravelMode>(
                          showSelectedIcon: false,
                          segments: [
                            for (final mode in _TravelMode.values)
                              ButtonSegment(
                                value: mode,
                                icon: Icon(mode.icon, size: 16),
                                label: Text(mode.label),
                              ),
                          ],
                          selected: {_travelMode},
                          onSelectionChanged: (selection) {
                            final next = selection.first;
                            if (next == _travelMode) return;
                            setState(() => _travelMode = next);
                            if (_userLocation != null) {
                              _fetchRoute(_userLocation!);
                            }
                          },
                        );
                        if (stackToggle) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              gpsStatus,
                              const SizedBox(height: PadaroSpace.sm),
                              modeToggle,
                            ],
                          );
                        }
                        return Row(
                          children: [
                            Expanded(child: gpsStatus),
                            const SizedBox(width: PadaroSpace.sm),
                            modeToggle,
                          ],
                        );
                      },
                    ),
                  ),
                ),
                if (nextStep != null && !_hasArrived) ...[
                  const SizedBox(height: PadaroSpace.xs),
                  Semantics(
                    container: true,
                    liveRegion: true,
                    child: Material(
                      elevation: 2,
                      borderRadius: BorderRadius.circular(PadaroRadius.md),
                      color: colors.primary,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: PadaroSpace.md,
                          vertical: PadaroSpace.sm,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              nextStep.icon,
                              color: colors.onPrimary,
                              size: 22,
                            ),
                            const SizedBox(width: PadaroSpace.sm),
                            Expanded(
                              child: Text(
                                nextStep.distanceMeters > 5
                                    ? '${nextStep.instruction} · in ${_formatDistance(nextStep.distanceMeters)}'
                                    : nextStep.instruction,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelLarge?.copyWith(
                                  color: colors.onPrimary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          // Follow-me + Fit-route FAB stack anchored above bottom pickup details card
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
                  Align(
                    alignment: Alignment.centerRight,
                    child: Padding(
                      padding: const EdgeInsets.only(right: PadaroSpace.md),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (user != null) ...[
                            FloatingActionButton.small(
                              heroTag: 'pickup_directions_follow_fab',
                              tooltip: _followUser
                                  ? 'Following your GPS (tap to stop)'
                                  : 'Follow my live GPS',
                              backgroundColor: _followUser
                                  ? colors.primary
                                  : colors.surface,
                              foregroundColor: _followUser
                                  ? colors.onPrimary
                                  : colors.onSurface,
                              onPressed: () {
                                final nextFollow = !_followUser;
                                setState(() => _followUser = nextFollow);
                                if (nextFollow) {
                                  unawaited(
                                    _moveOrAnimateCamera(
                                      CameraUpdate.position(
                                        center: user.geographic,
                                        zoom: 17.5,
                                      ),
                                    ),
                                  );
                                }
                              },
                              child: Icon(
                                _followUser
                                    ? Icons.gps_fixed_rounded
                                    : Icons.navigation_rounded,
                              ),
                            ),
                            const SizedBox(height: PadaroSpace.sm),
                          ],
                          FloatingActionButton.small(
                            heroTag: 'pickup_directions_recenter_fab',
                            tooltip: 'Fit route on map',
                            onPressed: () {
                              setState(() => _followUser = false);
                              if (_userLocation != null) {
                                _fitUserAndPickup(_userLocation!);
                              } else {
                                unawaited(
                                  _moveOrAnimateCamera(
                                    CameraUpdate.position(
                                      center: widget.pickup.geographic,
                                      zoom: 16,
                                    ),
                                  ),
                                );
                              }
                            },
                            child: const Icon(Icons.my_location_rounded),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Container(
                    margin: const EdgeInsets.all(PadaroSpace.md),
                    padding: const EdgeInsets.all(PadaroSpace.md),
                    decoration: BoxDecoration(
                      color: colors.surface,
                      borderRadius: BorderRadius.circular(PadaroRadius.lg),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.14),
                          blurRadius: 16,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (_hasArrived) ...[
                          Semantics(
                            container: true,
                            liveRegion: true,
                            child: Container(
                              padding: const EdgeInsets.all(PadaroSpace.sm),
                              decoration: BoxDecoration(
                                color: status.background[PadaroTone.success],
                                borderRadius: BorderRadius.circular(
                                  PadaroRadius.sm,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.check_circle_rounded,
                                    size: 18,
                                    color:
                                        status.foreground[PadaroTone.success],
                                  ),
                                  const SizedBox(width: PadaroSpace.sm),
                                  Expanded(
                                    child: Text(
                                      'You’ve arrived near the pickup spot!',
                                      style: theme.textTheme.labelMedium
                                          ?.copyWith(
                                            color: status
                                                .foreground[PadaroTone.success],
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                  ),
                                  if (widget.onMessageOwner case final onMsg?)
                                    TextButton(
                                      onPressed: onMsg,
                                      child: const Text('Message owner'),
                                    ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: PadaroSpace.sm),
                        ],
                        if (_gpsError case final err?) ...[
                          PadaroErrorBanner(message: err),
                          const SizedBox(height: PadaroSpace.sm),
                          Row(
                            children: [
                              OutlinedButton.icon(
                                onPressed: _startLiveGps,
                                icon: const Icon(
                                  Icons.refresh_rounded,
                                  size: 16,
                                ),
                                label: const Text('Retry GPS'),
                              ),
                              const SizedBox(width: PadaroSpace.sm),
                              TextButton(
                                onPressed: geo.Geolocator.openAppSettings,
                                child: const Text('Settings'),
                              ),
                            ],
                          ),
                          const SizedBox(height: PadaroSpace.sm),
                        ],
                        Text(
                          widget.itemTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (widget.pickupLandmark != null &&
                            widget.pickupLandmark!.trim().isNotEmpty) ...[
                          const SizedBox(height: PadaroSpace.xs),
                          Text(
                            widget.pickupLandmark!.trim(),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                        const SizedBox(height: PadaroSpace.sm),
                        Row(
                          children: [
                            if (displayedDistance != null) ...[
                              Icon(
                                _travelMode.icon,
                                size: 18,
                                color: colors.primary,
                              ),
                              const SizedBox(width: PadaroSpace.sm),
                              Expanded(
                                child: Text(
                                  _route != null
                                      ? '${_formatDuration(_route!.durationSeconds)} · ${_formatDistance(displayedDistance)}'
                                      : '${_formatDistance(displayedDistance)} away',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    color: colors.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ] else
                              Expanded(
                                child: Text(
                                  'Pin: ${widget.pickup.formatted}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            if (_loadingRoute) ...[
                              const SizedBox(width: PadaroSpace.sm),
                              const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (_routeNotice case final notice?) ...[
                          const SizedBox(height: PadaroSpace.xs),
                          Text(
                            notice,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                        const SizedBox(height: PadaroSpace.md),
                        FilledButton.icon(
                          onPressed: _openExternalMaps,
                          icon: const Icon(Icons.navigation_outlined, size: 18),
                          label: const Text('Open turn-by-turn in Google Maps'),
                        ),
                      ],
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

class _MapPinBadge extends StatelessWidget {
  const _MapPinBadge({required this.icon, required this.color});

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Icon(
      icon,
      size: 42,
      color: color,
      shadows: [
        Shadow(
          color: Colors.black.withValues(alpha: 0.35),
          blurRadius: 8,
          offset: const Offset(0, 2),
        ),
      ],
    );
  }
}

class _LiveUserDot extends StatelessWidget {
  const _LiveUserDot();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        color: const Color(0xFF2563EB).withValues(alpha: 0.22),
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Container(
        width: 13,
        height: 13,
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
