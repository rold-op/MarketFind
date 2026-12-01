import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart' hide Path;
import 'package:material_ui/material_ui.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../widgets/app_icon.dart';
import '../../../widgets/app_loader.dart';
import '../../../widgets/app_snack_bar.dart';

enum _LocationAccessState {
  idle,
  loading,
  granted,
  fallbackOrigin,
  denied,
  deniedForever,
  serviceDisabled,
}

enum _TravelMode {
  driving('Drive', 'driving', 'routed-car'),
  walking('Walk', 'foot', 'routed-foot');

  final String label;
  final String osrmProfile;
  final String osmDeProfile;

  const _TravelMode(this.label, this.osrmProfile, this.osmDeProfile);
}

class _RouteStep {
  final String instruction;
  final double distanceMeters;

  const _RouteStep({
    required this.instruction,
    required this.distanceMeters,
  });
}

class _DirectionArrowMarkerData {
  final LatLng point;
  final double angleRadians;

  const _DirectionArrowMarkerData({
    required this.point,
    required this.angleRadians,
  });
}

/// Decodes a Google/OSRM encoded polyline string (precision 1e5) into [LatLng] points.
List<LatLng> decodeEncodedPolyline(String encoded, {int precision = 5}) {
  if (encoded.isEmpty) return const [];
  final factor = math.pow(10, precision).toDouble();
  final points = <LatLng>[];
  var index = 0;
  var lat = 0;
  var lng = 0;

  while (index < encoded.length) {
    var shift = 0;
    var result = 0;
    int byte;
    do {
      if (index >= encoded.length) return points;
      byte = encoded.codeUnitAt(index++) - 63;
      result |= (byte & 0x1F) << shift;
      shift += 5;
    } while (byte >= 0x20);
    lat += (result & 1) != 0 ? ~(result >> 1) : (result >> 1);

    shift = 0;
    result = 0;
    do {
      if (index >= encoded.length) return points;
      byte = encoded.codeUnitAt(index++) - 63;
      result |= (byte & 0x1F) << shift;
      shift += 5;
    } while (byte >= 0x20);
    lng += (result & 1) != 0 ? ~(result >> 1) : (result >> 1);

    points.add(LatLng(lat / factor, lng / factor));
  }

  return points;
}

String _formatOsrmStepInstruction(
  Map<String, dynamic> step,
  String storeName,
) {
  final maneuver = step['maneuver'];
  final type = maneuver is Map<String, dynamic>
      ? (maneuver['type']?.toString().trim().toLowerCase() ?? '')
      : '';
  final modifier = maneuver is Map<String, dynamic>
      ? (maneuver['modifier']?.toString().trim().toLowerCase() ?? '')
      : '';
  final road = step['name']?.toString().trim() ?? '';
  final onRoad = road.isNotEmpty ? ' onto $road' : '';

  if (type == 'arrive') {
    return 'Arrive at $storeName';
  }
  if (type == 'depart') {
    final dir = modifier.isNotEmpty ? ' $modifier' : '';
    return road.isNotEmpty ? 'Head$dir on $road' : 'Start heading$dir';
  }
  if (type == 'turn' || type == 'end of road' || type == 'fork') {
    final modLabel = modifier.isNotEmpty ? modifier : 'ahead';
    return 'Turn $modLabel$onRoad';
  }
  if (type == 'roundabout' || type == 'rotary') {
    return 'Take the roundabout$onRoad';
  }
  if (type == 'continue' || type == 'new name') {
    return road.isNotEmpty ? 'Continue on $road' : 'Continue straight';
  }
  if (modifier.isNotEmpty) {
    return 'Keep $modifier$onRoad';
  }
  return road.isNotEmpty ? 'Follow $road' : 'Continue along route';
}

/// Computes evenly spaced directional arrow markers along a route polyline.
List<_DirectionArrowMarkerData> _computeRouteArrows(
  List<LatLng> points, {
  int maxArrows = 5,
}) {
  if (points.length < 2) return const [];

  // Build cumulative distance along route so arrows are evenly spaced visually
  final cumulative = <double>[0.0];
  var total = 0.0;
  for (var i = 1; i < points.length; i++) {
    final seg = Geolocator.distanceBetween(
      points[i - 1].latitude,
      points[i - 1].longitude,
      points[i].latitude,
      points[i].longitude,
    );
    total += seg;
    cumulative.add(total);
  }
  if (total <= 10) return const [];

  final count = total < 400
      ? 1
      : total < 1500
          ? 2
          : total < 8000
              ? 3
              : maxArrows;
  final arrows = <_DirectionArrowMarkerData>[];

  for (var k = 1; k <= count; k++) {
    final targetDist = total * (k / (count + 1));
    var segIdx = 0;
    for (var i = 1; i < cumulative.length; i++) {
      if (cumulative[i] >= targetDist) {
        segIdx = i - 1;
        break;
      }
    }
    final a = points[segIdx];
    final b = points[(segIdx + 1).clamp(0, points.length - 1)];
    final segStart = cumulative[segIdx];
    final segLen = cumulative[segIdx + 1] - segStart;
    final t = segLen > 0 ? ((targetDist - segStart) / segLen).clamp(0.0, 1.0) : 0.5;

    final midLat = a.latitude + (b.latitude - a.latitude) * t;
    final midLng = a.longitude + (b.longitude - a.longitude) * t;

    // Bearing angle in screen coordinates (east = +x, south = +y)
    final cosLat = math.cos(midLat * math.pi / 180.0);
    final dx = (b.longitude - a.longitude) * cosLat;
    final dy = -(b.latitude - a.latitude);
    final angle = math.atan2(dy, dx);

    arrows.add(
      _DirectionArrowMarkerData(
        point: LatLng(midLat, midLng),
        angleRadians: angle,
      ),
    );
  }
  return arrows;
}

class _FetchedRoutePayload {
  final List<LatLng> points;
  final double distanceMeters;
  final double? durationSeconds;
  final List<_RouteStep> steps;
  final bool isRoadSnapped;

  const _FetchedRoutePayload({
    required this.points,
    required this.distanceMeters,
    required this.durationSeconds,
    required this.steps,
    required this.isRoadSnapped,
  });
}

Future<_FetchedRoutePayload> _requestOsrmRoute({
  required LatLng origin,
  required LatLng destination,
  required _TravelMode mode,
  required String storeName,
}) async {
  final fallbackDistance = Geolocator.distanceBetween(
    origin.latitude,
    origin.longitude,
    destination.latitude,
    destination.longitude,
  );
  final fallbackSteps = <_RouteStep>[
    _RouteStep(
      instruction: 'Head toward $storeName',
      distanceMeters: fallbackDistance,
    ),
    _RouteStep(
      instruction: 'Arrive at $storeName',
      distanceMeters: 0,
    ),
  ];

  final coordPath =
      '${origin.longitude},${origin.latitude};${destination.longitude},${destination.latitude}';

  // Compact polyline5 encoding keeps even 300km routes under ~400 bytes
  final endpoints = <Uri>[
    Uri.parse(
      'https://router.project-osrm.org/route/v1/${mode.osrmProfile}/$coordPath'
      '?overview=simplified&geometries=polyline&steps=true',
    ),
    Uri.parse(
      'https://routing.openstreetmap.de/${mode.osmDeProfile}/route/v1/${mode.osrmProfile}/$coordPath'
      '?overview=simplified&geometries=polyline&steps=true',
    ),
  ];

  for (final uri in endpoints) {
    try {
      final response = await http
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 10));

      if (response.statusCode != 200) continue;
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) continue;
      final routes = decoded['routes'];
      if (routes is! List || routes.isEmpty) continue;
      final primary = routes.first;
      if (primary is! Map<String, dynamic>) continue;

      final dist = (primary['distance'] as num?)?.toDouble();
      final dur = (primary['duration'] as num?)?.toDouble();

      List<LatLng> parsedPoints = const [];
      final rawGeom = primary['geometry'];
      if (rawGeom is String && rawGeom.isNotEmpty) {
        parsedPoints = decodeEncodedPolyline(rawGeom);
      } else if (rawGeom is Map<String, dynamic>) {
        final rawCoords = rawGeom['coordinates'];
        if (rawCoords is List && rawCoords.length >= 2) {
          final pts = <LatLng>[];
          for (final pair in rawCoords) {
            if (pair is List && pair.length >= 2) {
              final lng = (pair[0] as num?)?.toDouble();
              final lat = (pair[1] as num?)?.toDouble();
              if (lat != null && lng != null) pts.add(LatLng(lat, lng));
            }
          }
          parsedPoints = pts;
        }
      }

      if (parsedPoints.length < 2) continue;

      // Ensure exact origin/destination endpoints are visually connected
      final connectedPoints = <LatLng>[
        origin,
        ...parsedPoints,
        destination,
      ];

      final parsedSteps = <_RouteStep>[];
      final legs = primary['legs'];
      if (legs is List && legs.isNotEmpty) {
        final firstLeg = legs.first;
        if (firstLeg is Map<String, dynamic>) {
          final rawSteps = firstLeg['steps'];
          if (rawSteps is List) {
            for (final s in rawSteps) {
              if (s is Map<String, dynamic>) {
                final stepDist = (s['distance'] as num?)?.toDouble() ?? 0.0;
                final instruction = _formatOsrmStepInstruction(s, storeName);
                if (instruction.isNotEmpty) {
                  parsedSteps.add(
                    _RouteStep(
                      instruction: instruction,
                      distanceMeters: stepDist,
                    ),
                  );
                }
              }
            }
          }
        }
      }

      return _FetchedRoutePayload(
        points: connectedPoints,
        distanceMeters: (dist != null && dist > 0) ? dist : fallbackDistance,
        durationSeconds: (dur != null && dur > 0) ? dur : null,
        steps: parsedSteps.isNotEmpty ? parsedSteps : fallbackSteps,
        isRoadSnapped: true,
      );
    } catch (_) {
      // Try next mirror endpoint
    }
  }

  return _FetchedRoutePayload(
    points: [origin, destination],
    distanceMeters: fallbackDistance,
    durationSeconds: null,
    steps: fallbackSteps,
    isRoadSnapped: false,
  );
}

class ProductStoreRouteMap extends StatefulWidget {
  final String storeName;
  final String storeAddress;
  final double storeLatitude;
  final double storeLongitude;

  const ProductStoreRouteMap({
    super.key,
    required this.storeName,
    required this.storeAddress,
    required this.storeLatitude,
    required this.storeLongitude,
  });

  @override
  State<ProductStoreRouteMap> createState() => _ProductStoreRouteMapState();
}

class _ProductStoreRouteMapState extends State<ProductStoreRouteMap> {
  final MapController _mapController = MapController();

  bool _mapReady = false;
  bool _isPanEnabled = false;
  bool _isRouteActive = false;
  bool _showSteps = false;
  _TravelMode _travelMode = _TravelMode.driving;
  _LocationAccessState _locationState = _LocationAccessState.idle;

  LatLng? _userLatLng;
  List<LatLng> _routePoints = const [];
  List<_DirectionArrowMarkerData> _routeArrows = const [];
  List<_RouteStep> _routeSteps = const [];
  double? _routeDistanceMeters;
  double? _routeDurationSeconds;
  bool _isRoadSnapped = false;
  bool _isFetchingRoute = false;
  int _routeRequestId = 0;
  int _routeVersion = 0;

  bool get _hasValidStoreCoords =>
      widget.storeLatitude != 0.0 || widget.storeLongitude != 0.0;

  LatLng get _storeLatLng => LatLng(
        _hasValidStoreCoords
            ? widget.storeLatitude
            : AppConstants.defaultLatitude,
        _hasValidStoreCoords
            ? widget.storeLongitude
            : AppConstants.defaultLongitude,
      );

  @override
  void didUpdateWidget(covariant ProductStoreRouteMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.storeLatitude != widget.storeLatitude ||
        oldWidget.storeLongitude != widget.storeLongitude) {
      if (_isRouteActive && _userLatLng != null && _hasValidStoreCoords) {
        _fetchRoute(_userLatLng!, _storeLatLng, _travelMode);
      } else {
        setState(() {
          _routePoints = const [];
          _routeArrows = const [];
          _routeSteps = const [];
          _routeDistanceMeters = null;
          _routeDurationSeconds = null;
          _isRoadSnapped = false;
          _routeVersion++;
        });
        _fitCameraToScene();
      }
    }
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _onGetDirectionPressed() async {
    if (!_hasValidStoreCoords) {
      AppSnackBar.warning(
        context,
        'Store GPS coordinates are not available yet.',
      );
      return;
    }

    await _acquireLocationAndDisplayRoute(requestPermissionIfNeeded: true);
  }

  Future<void> _acquireLocationAndDisplayRoute({
    required bool requestPermissionIfNeeded,
  }) async {
    if (!mounted) return;
    setState(() {
      _locationState = _LocationAccessState.loading;
      _isFetchingRoute = true;
    });

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (!mounted) return;
        setState(() {
          _locationState = _LocationAccessState.serviceDisabled;
          _isFetchingRoute = false;
        });
        await _showLocationNeededDialog(isServiceOff: true);
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied &&
          requestPermissionIfNeeded) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (!mounted) return;
        setState(() {
          _locationState = permission == LocationPermission.deniedForever
              ? _LocationAccessState.deniedForever
              : _LocationAccessState.denied;
          _isFetchingRoute = false;
        });
        await _showLocationNeededDialog(isServiceOff: false);
        return;
      }

      Position? pos;
      try {
        pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 7),
          ),
        );
      } catch (_) {
        pos = await Geolocator.getLastKnownPosition();
      }

      if (!mounted) return;
      if (pos == null) {
        setState(() {
          _locationState = _LocationAccessState.denied;
          _isFetchingRoute = false;
        });
        await _showLocationNeededDialog(isServiceOff: false);
        return;
      }

      final origin = LatLng(pos.latitude, pos.longitude);
      setState(() {
        _locationState = _LocationAccessState.granted;
        _userLatLng = origin;
        _isRouteActive = true;
        _isPanEnabled = true;
      });
      await _fetchRoute(origin, _storeLatLng, _travelMode);
    } catch (_) {
      if (!mounted) return;
      await _displayRouteFromFallbackOrigin();
    }
  }

  Future<void> _displayRouteFromFallbackOrigin() async {
    if (!mounted) return;
    var originLat = AppConstants.defaultLatitude;
    var originLng = AppConstants.defaultLongitude;
    final dist = Geolocator.distanceBetween(
      originLat,
      originLng,
      _storeLatLng.latitude,
      _storeLatLng.longitude,
    );
    if (dist < 40) {
      originLat += 0.0022;
      originLng -= 0.0018;
    }

    final origin = LatLng(originLat, originLng);
    setState(() {
      _locationState = _LocationAccessState.fallbackOrigin;
      _userLatLng = origin;
      _isRouteActive = true;
      _isPanEnabled = true;
    });
    await _fetchRoute(origin, _storeLatLng, _travelMode);
  }

  Future<void> _fetchRoute(
    LatLng origin,
    LatLng destination,
    _TravelMode mode,
  ) async {
    final reqId = ++_routeRequestId;
    final directDistance = Geolocator.distanceBetween(
      origin.latitude,
      origin.longitude,
      destination.latitude,
      destination.longitude,
    );
    final immediatePoints = <LatLng>[origin, destination];

    // Paint an immediate route line right away while the road-snapped route loads
    if (mounted) {
      setState(() {
        _isFetchingRoute = true;
        if (_routePoints.length < 2) {
          _routePoints = immediatePoints;
          _routeArrows = _computeRouteArrows(immediatePoints);
          _routeDistanceMeters = directDistance;
          _routeSteps = [
            _RouteStep(
              instruction: 'Head toward ${widget.storeName}',
              distanceMeters: directDistance,
            ),
            _RouteStep(
              instruction: 'Arrive at ${widget.storeName}',
              distanceMeters: 0,
            ),
          ];
          _routeVersion++;
        }
      });
      _fitCameraToScene();
    }

    final payload = await _requestOsrmRoute(
      origin: origin,
      destination: destination,
      mode: mode,
      storeName: widget.storeName,
    );

    if (!mounted || reqId != _routeRequestId) return;
    setState(() {
      _routePoints = payload.points;
      _routeArrows = _computeRouteArrows(payload.points);
      _routeSteps = payload.steps;
      _routeDistanceMeters = payload.distanceMeters;
      _routeDurationSeconds = payload.durationSeconds;
      _isRoadSnapped = payload.isRoadSnapped;
      _isFetchingRoute = false;
      _routeVersion++;
    });
    _fitCameraToScene();
  }

  void _clearRoute() {
    setState(() {
      _isRouteActive = false;
      _showSteps = false;
      _isPanEnabled = false;
      _routePoints = const [];
      _routeArrows = const [];
      _routeSteps = const [];
      _routeDistanceMeters = null;
      _routeDurationSeconds = null;
      _isRoadSnapped = false;
      _routeVersion++;
    });
    _fitCameraToScene();
  }

  Future<void> _switchTravelMode(_TravelMode nextMode) async {
    if (_travelMode == nextMode) return;
    setState(() => _travelMode = nextMode);
    if (_isRouteActive && _userLatLng != null) {
      await _fetchRoute(_userLatLng!, _storeLatLng, nextMode);
    }
  }

  void _openFullScreenRouteMap() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _FullScreenRouteMapPage(
          storeName: widget.storeName,
          storeAddress: widget.storeAddress,
          storeLatLng: _storeLatLng,
          initialOrigin: _userLatLng,
          initialRoutePoints: _routePoints,
          initialSteps: _routeSteps,
          initialDistanceMeters: _routeDistanceMeters,
          initialDurationSeconds: _routeDurationSeconds,
          initialMode: _travelMode,
          isFallbackOrigin:
              _locationState == _LocationAccessState.fallbackOrigin,
        ),
      ),
    );
  }

  void _fitCameraToScene() {
    if (!_mapReady || !mounted) return;

    final points = <LatLng>[
      _storeLatLng,
      if (_isRouteActive && _userLatLng != null) _userLatLng!,
      if (_isRouteActive) ..._routePoints,
    ];

    if (points.length <= 1) {
      _mapController.move(_storeLatLng, 15.8);
      return;
    }

    final bounds = LatLngBounds.fromPoints(points);
    final latSpan = (bounds.north - bounds.south).abs();
    final lngSpan = (bounds.east - bounds.west).abs();
    if (latSpan < 0.0002 && lngSpan < 0.0002) {
      _mapController.move(_storeLatLng, 16.0);
      return;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_mapReady || !mounted) return;
      _mapController.fitCamera(
        CameraFit.bounds(
          bounds: bounds,
          padding: const EdgeInsets.all(44),
          maxZoom: 16.8,
        ),
      );
    });
  }

  void _zoomBy(double delta) {
    if (!_mapReady) return;
    final cam = _mapController.camera;
    final nextZoom = (cam.zoom + delta).clamp(4.0, 18.5);
    _mapController.move(cam.center, nextZoom);
  }

  String _formatDistance(double meters) {
    if (meters < 1000) return '${meters.round()} m';
    return '${(meters / 1000).toStringAsFixed(1)} km';
  }

  String _formatEta(
    double? durationSeconds,
    double distanceMeters,
    _TravelMode mode,
  ) {
    final suffix = mode == _TravelMode.driving ? 'drive' : 'walk';
    if (durationSeconds != null && durationSeconds > 0) {
      final mins = (durationSeconds / 60).round().clamp(1, 9999);
      return mins < 60
          ? '~$mins min $suffix'
          : '~${mins ~/ 60}h ${mins % 60}m $suffix';
    }
    final metersPerMin = mode == _TravelMode.driving ? 420.0 : 78.0;
    final mins = (distanceMeters / metersPerMin).round().clamp(1, 9999);
    return mins < 60
        ? '~$mins min $suffix'
        : '~${mins ~/ 60}h ${mins % 60}m $suffix';
  }

  Future<void> _showLocationNeededDialog({required bool isServiceOff}) async {
    if (!mounted) return;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? const Color(0xFF1C1A21) : AppColors.pureWhite;
    final primaryText = isDark ? const Color(0xFFF4F1F6) : AppColors.inkBlack;
    final mutedText = isDark ? const Color(0xFFA8A2B3) : AppColors.mutedSlate;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 24, 22, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                isServiceOff
                    ? 'Enable Location Services'
                    : 'Location Access Needed',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: primaryText,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                isServiceOff
                    ? 'Turn on GPS to plot live directions from your position to ${widget.storeName}, or preview the route from MSU Main Campus.'
                    : 'Allow location permission to display your live route to ${widget.storeName}, or preview the route from MSU Main Campus.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 13.5,
                  height: 1.45,
                  color: mutedText,
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryMaroon,
                    foregroundColor: AppColors.pureWhite,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: () async {
                    Navigator.of(dialogContext).pop();
                    if (isServiceOff) {
                      await Geolocator.openLocationSettings();
                    } else if (_locationState ==
                        _LocationAccessState.deniedForever) {
                      await Geolocator.openAppSettings();
                    } else {
                      await _acquireLocationAndDisplayRoute(
                        requestPermissionIfNeeded: true,
                      );
                    }
                  },
                  child: Text(
                    isServiceOff
                        ? 'Open Location Settings'
                        : (_locationState == _LocationAccessState.deniedForever
                            ? 'Open App Settings'
                            : 'Allow Location'),
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: TextButton(
                  style: TextButton.styleFrom(
                    backgroundColor: isDark
                        ? const Color(0xFF26232D)
                        : AppColors.softSurface,
                    foregroundColor: primaryText,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: () {
                    Navigator.of(dialogContext).pop();
                    _displayRouteFromFallbackOrigin();
                  },
                  child: const Text(
                    'Preview Route on Map',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              SizedBox(
                width: double.infinity,
                height: 44,
                child: TextButton(
                  style: TextButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    foregroundColor: AppColors.primaryMaroon,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text(
                    'Cancel',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = isDark ? const Color(0xFFF4F1F6) : AppColors.inkBlack;
    final subtleText = isDark ? const Color(0xFFA8A2B3) : AppColors.mutedSlate;
    final surfaceTone =
        isDark ? const Color(0xFF1C1A21) : AppColors.softSurface;
    final controlBg = isDark
        ? const Color(0xFF1C1A21).withValues(alpha: 0.92)
        : AppColors.pureWhite.withValues(alpha: 0.94);
    final routeColor =
        isDark ? const Color(0xFFE05A78) : AppColors.primaryMaroon;
    final routeCasing = isDark ? const Color(0xFF121116) : AppColors.pureWhite;
    final innerDivider =
        isDark ? const Color(0xFF2B2833) : const Color(0xFFE6E6EA);

    final String statusText;
    if (_isFetchingRoute) {
      statusText = 'Calculating direction route...';
    } else if (_isRouteActive &&
        _routeDistanceMeters != null &&
        _userLatLng != null) {
      final originNote = _locationState == _LocationAccessState.fallbackOrigin
          ? ' (from MSU Campus)'
          : '';
      statusText =
          '${_formatDistance(_routeDistanceMeters!)} • ${_formatEta(_routeDurationSeconds, _routeDistanceMeters!, _travelMode)}$originNote';
    } else {
      statusText = widget.storeAddress;
    }

    final mapFlags = _isPanEnabled
        ? InteractiveFlag.all & ~InteractiveFlag.rotate
        : InteractiveFlag.pinchZoom | InteractiveFlag.doubleTapZoom;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Section header & live distance badge
        Row(
          children: [
            Expanded(
              child: Text(
                'Location & Directions',
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.2,
                  color: primaryText,
                ),
              ),
            ),
            if (_isRouteActive && _routeDistanceMeters != null)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF3A1A24)
                      : AppColors.lightPinkBlush,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppIcon(
                      AppIconGlyph.nearMe,
                      size: 13,
                      color: routeColor,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      _formatDistance(_routeDistanceMeters!),
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: routeColor,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            AppIcon(
              _isRouteActive && _userLatLng != null
                  ? AppIconGlyph.gps
                  : AppIconGlyph.locationPin,
              size: 14,
              color: subtleText,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                statusText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: subtleText,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Embedded Interactive Map Viewport (fixed height prevents MapCamera resize thrashing during mouse hover)
        ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Container(
            height: 272,
            color: surfaceTone,
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: _storeLatLng,
                    initialZoom: 15.6,
                    interactionOptions: InteractionOptions(flags: mapFlags),
                    onMapReady: () {
                      _mapReady = true;
                      _fitCameraToScene();
                    },
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.marketfind.app',
                    ),
                    if (_isRouteActive && _routePoints.length >= 2)
                      IgnorePointer(
                        child: PolylineLayer(
                          key: ValueKey(
                            'route-poly-$_routeVersion-${_routePoints.length}',
                          ),
                          cullingMargin: null,
                          simplificationTolerance: 0,
                          polylines: [
                            Polyline(
                              points: _routePoints,
                              strokeWidth: 8.5,
                              color: routeCasing,
                              pattern: _isRoadSnapped
                                  ? const StrokePattern.solid()
                                  : StrokePattern.dashed(
                                      segments: const [12, 8],
                                    ),
                            ),
                            Polyline(
                              points: _routePoints,
                              strokeWidth: 5.0,
                              color: routeColor,
                              pattern: _isRoadSnapped
                                  ? const StrokePattern.solid()
                                  : StrokePattern.dashed(
                                      segments: const [12, 8],
                                    ),
                            ),
                          ],
                        ),
                      ),
                    IgnorePointer(
                      child: MarkerLayer(
                        markers: [
                          if (_isRouteActive)
                            ..._routeArrows.map(
                              (arrow) => Marker(
                                point: arrow.point,
                                width: 22,
                                height: 22,
                                alignment: Alignment.center,
                                child: _RouteDirectionArrow(
                                  angleRadians: arrow.angleRadians,
                                  color: routeColor,
                                  casingColor: routeCasing,
                                ),
                              ),
                            ),
                          if (_isRouteActive && _userLatLng != null)
                            Marker(
                              point: _userLatLng!,
                              width: 78,
                              height: 56,
                              alignment: Alignment.center,
                              child: _UserLocationMarker(
                                label: _locationState ==
                                        _LocationAccessState.fallbackOrigin
                                    ? 'Start'
                                    : 'You',
                                isDark: isDark,
                              ),
                            ),
                          Marker(
                            point: _storeLatLng,
                            width: 96,
                            height: 64,
                            alignment: Alignment.topCenter,
                            child: _StoreDestinationMarker(
                              accentColor: AppColors.primaryMaroon,
                              isDark: isDark,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                // Top-left pan toggle / full-screen expand controls
                Positioned(
                  top: 10,
                  left: 10,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Material(
                        color:
                            _isPanEnabled ? AppColors.primaryMaroon : controlBg,
                        borderRadius: BorderRadius.circular(12),
                        child: InkWell(
                          onTap: () =>
                              setState(() => _isPanEnabled = !_isPanEnabled),
                          borderRadius: BorderRadius.circular(12),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 7,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                AppIcon(
                                  AppIconGlyph.map,
                                  size: 14,
                                  color: _isPanEnabled
                                      ? AppColors.pureWhite
                                      : primaryText,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  _isPanEnabled ? 'Pan On' : 'Tap to Pan',
                                  style: TextStyle(
                                    fontFamily: AppTheme.fontFamily,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: _isPanEnabled
                                        ? AppColors.pureWhite
                                        : primaryText,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (_isRouteActive) ...[
                        const SizedBox(width: 6),
                        Material(
                          color: controlBg,
                          borderRadius: BorderRadius.circular(12),
                          child: InkWell(
                            onTap: _openFullScreenRouteMap,
                            borderRadius: BorderRadius.circular(12),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 7,
                              ),
                              child: Text(
                                'Expand',
                                style: TextStyle(
                                  fontFamily: AppTheme.fontFamily,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: routeColor,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                // Top-right compact zoom & recenter controls
                Positioned(
                  top: 10,
                  right: 10,
                  child: Column(
                    children: [
                      _MapControlButton(
                        icon: AppIconGlyph.plus,
                        tooltip: 'Zoom in',
                        backgroundColor: controlBg,
                        iconColor: primaryText,
                        onTap: () => _zoomBy(1.0),
                      ),
                      const SizedBox(height: 6),
                      _MapControlButton(
                        icon: AppIconGlyph.minus,
                        tooltip: 'Zoom out',
                        backgroundColor: controlBg,
                        iconColor: primaryText,
                        onTap: () => _zoomBy(-1.0),
                      ),
                      const SizedBox(height: 6),
                      _MapControlButton(
                        icon: AppIconGlyph.gps,
                        tooltip: 'Fit route',
                        backgroundColor: controlBg,
                        iconColor: routeColor,
                        onTap: _fitCameraToScene,
                      ),
                    ],
                  ),
                ),

                // Subtle loading badge while fetching live route
                if (_isFetchingRoute)
                  Positioned(
                    left: 10,
                    bottom: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: controlBg,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const AppLoader(size: 16),
                          const SizedBox(width: 8),
                          Text(
                            'Loading route...',
                            style: TextStyle(
                              fontFamily: AppTheme.fontFamily,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: primaryText,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                // OSM attribution (subtle bottom-right)
                Positioned(
                  right: 8,
                  bottom: 6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: controlBg.withValues(alpha: 0.8),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '© OpenStreetMap',
                      style: TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w600,
                        color: subtleText,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        // In-App Direction Route Details Card (shown once Get Direction is pressed)
        AnimatedSize(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: _isRouteActive && _routeDistanceMeters != null
              ? Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: surfaceTone,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${_formatDistance(_routeDistanceMeters!)} • ${_formatEta(_routeDurationSeconds, _routeDistanceMeters!, _travelMode)}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: AppTheme.fontFamily,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      color: primaryText,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Route to ${widget.storeName}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: AppTheme.fontFamily,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w500,
                                      color: subtleText,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            // Drive / Walk flat switcher
                            Container(
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF26232D)
                                    : AppColors.pureWhite,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: _TravelMode.values.map((mode) {
                                  final selected = _travelMode == mode;
                                  return GestureDetector(
                                    onTap: () => _switchTravelMode(mode),
                                    child: AnimatedContainer(
                                      duration:
                                          const Duration(milliseconds: 180),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: selected
                                            ? AppColors.primaryMaroon
                                            : Colors.transparent,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        mode.label,
                                        style: TextStyle(
                                          fontFamily: AppTheme.fontFamily,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: selected
                                              ? AppColors.pureWhite
                                              : subtleText,
                                        ),
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                            ),
                          ],
                        ),
                        if (_routeSteps.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Divider(height: 1, thickness: 1, color: innerDivider),
                          const SizedBox(height: 8),
                          InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () =>
                                setState(() => _showSteps = !_showSteps),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Row(
                                children: [
                                  AppIcon(
                                    AppIconGlyph.nearMe,
                                    size: 14,
                                    color: routeColor,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      _showSteps
                                          ? 'Hide Turn-by-Turn Steps (${_routeSteps.length})'
                                          : 'View Turn-by-Turn Steps (${_routeSteps.length})',
                                      style: TextStyle(
                                        fontFamily: AppTheme.fontFamily,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: primaryText,
                                      ),
                                    ),
                                  ),
                                  AppIcon(
                                    AppIconGlyph.chevronRight,
                                    size: 16,
                                    color: subtleText,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (_showSteps) ...[
                            const SizedBox(height: 6),
                            ..._routeSteps.asMap().entries.map((entry) {
                              final stepIdx = entry.key;
                              final step = entry.value;
                              return Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      width: 22,
                                      height: 22,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: isDark
                                            ? const Color(0xFF26232D)
                                            : AppColors.pureWhite,
                                        borderRadius: BorderRadius.circular(7),
                                      ),
                                      child: Text(
                                        '${stepIdx + 1}',
                                        style: TextStyle(
                                          fontFamily: AppTheme.fontFamily,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                          color: routeColor,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        step.instruction,
                                        style: TextStyle(
                                          fontFamily: AppTheme.fontFamily,
                                          fontSize: 13,
                                          height: 1.35,
                                          fontWeight: FontWeight.w500,
                                          color: primaryText,
                                        ),
                                      ),
                                    ),
                                    if (step.distanceMeters > 0) ...[
                                      const SizedBox(width: 8),
                                      Text(
                                        _formatDistance(step.distanceMeters),
                                        style: TextStyle(
                                          fontFamily: AppTheme.fontFamily,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: subtleText,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              );
                            }),
                          ],
                        ],
                      ],
                    ),
                  ),
                )
              : const SizedBox.shrink(),
        ),
        const SizedBox(height: 14),

        // Prominent Full-Width "Get Direction" CTA (or Full-Screen + Clear when active)
        if (!_isRouteActive)
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton.icon(
              onPressed: _isFetchingRoute ? null : _onGetDirectionPressed,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryMaroon,
                foregroundColor: AppColors.pureWhite,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                textStyle: const TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              icon: const AppIcon(
                AppIconGlyph.nearMe,
                size: 18,
                color: AppColors.pureWhite,
              ),
              label: const Text('Get Direction'),
            ),
          )
        else
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: ElevatedButton.icon(
                    onPressed: _openFullScreenRouteMap,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryMaroon,
                      foregroundColor: AppColors.pureWhite,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      textStyle: const TextStyle(
                        fontFamily: AppTheme.fontFamily,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    icon: const AppIcon(
                      AppIconGlyph.map,
                      size: 18,
                      color: AppColors.pureWhite,
                    ),
                    label: const Text('Full-Screen Route'),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                height: 48,
                child: TextButton(
                  onPressed: _clearRoute,
                  style: TextButton.styleFrom(
                    backgroundColor: surfaceTone,
                    foregroundColor: primaryText,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    textStyle: const TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: const Text('Clear'),
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class _FullScreenRouteMapPage extends StatefulWidget {
  final String storeName;
  final String storeAddress;
  final LatLng storeLatLng;
  final LatLng? initialOrigin;
  final List<LatLng> initialRoutePoints;
  final List<_RouteStep> initialSteps;
  final double? initialDistanceMeters;
  final double? initialDurationSeconds;
  final _TravelMode initialMode;
  final bool isFallbackOrigin;

  const _FullScreenRouteMapPage({
    required this.storeName,
    required this.storeAddress,
    required this.storeLatLng,
    required this.initialOrigin,
    required this.initialRoutePoints,
    required this.initialSteps,
    required this.initialDistanceMeters,
    required this.initialDurationSeconds,
    required this.initialMode,
    required this.isFallbackOrigin,
  });

  @override
  State<_FullScreenRouteMapPage> createState() =>
      _FullScreenRouteMapPageState();
}

class _FullScreenRouteMapPageState extends State<_FullScreenRouteMapPage> {
  final MapController _mapController = MapController();
  late _TravelMode _mode;
  LatLng? _origin;
  late List<LatLng> _routePoints;
  late List<_DirectionArrowMarkerData> _routeArrows;
  late List<_RouteStep> _steps;
  double? _distanceMeters;
  double? _durationSeconds;
  bool _isRoadSnapped = true;
  bool _mapReady = false;
  bool _isFetching = false;
  bool _stepsExpanded = false;
  int _routeVersion = 0;
  StreamSubscription<Position>? _positionSub;

  @override
  void initState() {
    super.initState();
    _mode = widget.initialMode;
    _origin = widget.initialOrigin;
    _routePoints = widget.initialRoutePoints;
    _routeArrows = _computeRouteArrows(widget.initialRoutePoints);
    _steps = widget.initialSteps;
    _distanceMeters = widget.initialDistanceMeters;
    _durationSeconds = widget.initialDurationSeconds;
    _isRoadSnapped = widget.initialRoutePoints.length > 2;

    if (!widget.isFallbackOrigin) {
      _startLiveLocationStream();
    }
  }

  void _startLiveLocationStream() {
    try {
      _positionSub = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 15,
        ),
      ).listen(
        (pos) {
          if (!mounted) return;
          final nextOrigin = LatLng(pos.latitude, pos.longitude);
          setState(() => _origin = nextOrigin);
        },
        onError: (_) {},
      );
    } catch (_) {
      // Non-fatal if stream unsupported on platform
    }
  }

  @override
  void dispose() {
    _positionSub?.cancel();
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _recalculate(_TravelMode nextMode) async {
    setState(() {
      _mode = nextMode;
      _isFetching = true;
    });
    final origin = _origin;
    if (origin == null) {
      setState(() => _isFetching = false);
      return;
    }

    final payload = await _requestOsrmRoute(
      origin: origin,
      destination: widget.storeLatLng,
      mode: nextMode,
      storeName: widget.storeName,
    );

    if (!mounted) return;
    setState(() {
      _routePoints = payload.points;
      _routeArrows = _computeRouteArrows(payload.points);
      _steps = payload.steps;
      _distanceMeters = payload.distanceMeters;
      _durationSeconds = payload.durationSeconds;
      _isRoadSnapped = payload.isRoadSnapped;
      _isFetching = false;
      _routeVersion++;
    });
    _fitBounds();
  }

  void _fitBounds() {
    if (!_mapReady || !mounted) return;
    final pts = <LatLng>[
      widget.storeLatLng,
      if (_origin != null) _origin!,
      ..._routePoints,
    ];
    if (pts.length <= 1) {
      _mapController.move(widget.storeLatLng, 16.0);
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_mapReady || !mounted) return;
      _mapController.fitCamera(
        CameraFit.bounds(
          bounds: LatLngBounds.fromPoints(pts),
          padding: const EdgeInsets.fromLTRB(48, 100, 48, 220),
          maxZoom: 17.0,
        ),
      );
    });
  }

  String _formatDistance(double meters) {
    if (meters < 1000) return '${meters.round()} m';
    return '${(meters / 1000).toStringAsFixed(1)} km';
  }

  String _formatEta(double? durationSeconds, double distanceMeters) {
    final suffix = _mode == _TravelMode.driving ? 'drive' : 'walk';
    if (durationSeconds != null && durationSeconds > 0) {
      final mins = (durationSeconds / 60).round().clamp(1, 9999);
      return mins < 60
          ? '~$mins min $suffix'
          : '~${mins ~/ 60}h ${mins % 60}m $suffix';
    }
    final mpm = _mode == _TravelMode.driving ? 420.0 : 78.0;
    final mins = (distanceMeters / mpm).round().clamp(1, 9999);
    return mins < 60
        ? '~$mins min $suffix'
        : '~${mins ~/ 60}h ${mins % 60}m $suffix';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = isDark ? const Color(0xFFF4F1F6) : AppColors.inkBlack;
    final subtleText = isDark ? const Color(0xFFA8A2B3) : AppColors.mutedSlate;
    final sheetBg = isDark ? const Color(0xFF1C1A21) : AppColors.pureWhite;
    final chipSurface =
        isDark ? const Color(0xFF26232D) : AppColors.softSurface;
    final routeColor =
        isDark ? const Color(0xFFE05A78) : AppColors.primaryMaroon;
    final routeCasing = isDark ? const Color(0xFF121116) : AppColors.pureWhite;

    return Scaffold(
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: widget.storeLatLng,
              initialZoom: 15.5,
              interactionOptions: const InteractionOptions(
                flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
              ),
              onMapReady: () {
                _mapReady = true;
                _fitBounds();
              },
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.marketfind.app',
              ),
              if (_routePoints.length >= 2)
                IgnorePointer(
                  child: PolylineLayer(
                    key: ValueKey(
                      'fs-poly-$_routeVersion-${_routePoints.length}',
                    ),
                    cullingMargin: null,
                    simplificationTolerance: 0,
                    polylines: [
                      Polyline(
                        points: _routePoints,
                        strokeWidth: 9.0,
                        color: routeCasing,
                        pattern: _isRoadSnapped
                            ? const StrokePattern.solid()
                            : StrokePattern.dashed(segments: const [12, 8]),
                      ),
                      Polyline(
                        points: _routePoints,
                        strokeWidth: 5.5,
                        color: routeColor,
                        pattern: _isRoadSnapped
                            ? const StrokePattern.solid()
                            : StrokePattern.dashed(segments: const [12, 8]),
                      ),
                    ],
                  ),
                ),
              IgnorePointer(
                child: MarkerLayer(
                  markers: [
                    ..._routeArrows.map(
                      (arrow) => Marker(
                        point: arrow.point,
                        width: 24,
                        height: 24,
                        alignment: Alignment.center,
                        child: _RouteDirectionArrow(
                          angleRadians: arrow.angleRadians,
                          color: routeColor,
                          casingColor: routeCasing,
                        ),
                      ),
                    ),
                    if (_origin != null)
                      Marker(
                        point: _origin!,
                        width: 78,
                        height: 56,
                        alignment: Alignment.center,
                        child: _UserLocationMarker(
                          label: widget.isFallbackOrigin ? 'Start' : 'You',
                          isDark: isDark,
                        ),
                      ),
                    Marker(
                      point: widget.storeLatLng,
                      width: 96,
                      height: 64,
                      alignment: Alignment.topCenter,
                      child: _StoreDestinationMarker(
                        accentColor: AppColors.primaryMaroon,
                        isDark: isDark,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          // Pinned Top-Left Back Button + Top-Right Recenter
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Row(
                children: [
                  Material(
                    color: sheetBg.withValues(alpha: 0.94),
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      onTap: () => Navigator.of(context).pop(),
                      borderRadius: BorderRadius.circular(14),
                      child: SizedBox(
                        width: 44,
                        height: 44,
                        child: Center(
                          child: AppIcon(
                            AppIconGlyph.arrowBack,
                            size: 20,
                            color: primaryText,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const Spacer(),
                  Material(
                    color: sheetBg.withValues(alpha: 0.94),
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      onTap: _fitBounds,
                      borderRadius: BorderRadius.circular(14),
                      child: SizedBox(
                        width: 44,
                        height: 44,
                        child: Center(
                          child: AppIcon(
                            AppIconGlyph.gps,
                            size: 20,
                            color: routeColor,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Bottom Route Summary & Turn-by-Turn Sheet
          Positioned(
            left: 14,
            right: 14,
            bottom: MediaQuery.paddingOf(context).bottom + 14,
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: sheetBg,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.storeName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: AppTheme.fontFamily,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: primaryText,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              _isFetching
                                  ? 'Updating route...'
                                  : (_distanceMeters != null
                                      ? '${_formatDistance(_distanceMeters!)} • ${_formatEta(_durationSeconds, _distanceMeters!)}'
                                      : widget.storeAddress),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: AppTheme.fontFamily,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: routeColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: chipSurface,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: _TravelMode.values.map((m) {
                            final sel = _mode == m;
                            return GestureDetector(
                              onTap: () => _recalculate(m),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: sel
                                      ? AppColors.primaryMaroon
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  m.label,
                                  style: TextStyle(
                                    fontFamily: AppTheme.fontFamily,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color:
                                        sel ? AppColors.pureWhite : subtleText,
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                  ),
                  if (_steps.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () =>
                          setState(() => _stepsExpanded = !_stepsExpanded),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                _stepsExpanded
                                    ? 'Hide Directions (${_steps.length} steps)'
                                    : 'Turn-by-Turn Directions (${_steps.length} steps)',
                                style: TextStyle(
                                  fontFamily: AppTheme.fontFamily,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: primaryText,
                                ),
                              ),
                            ),
                            AppIcon(
                              AppIconGlyph.chevronRight,
                              size: 16,
                              color: subtleText,
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (_stepsExpanded)
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 180),
                        child: ListView.separated(
                          shrinkWrap: true,
                          padding: const EdgeInsets.only(top: 8),
                          itemCount: _steps.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 6),
                          itemBuilder: (_, idx) {
                            final step = _steps[idx];
                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${idx + 1}.',
                                  style: TextStyle(
                                    fontFamily: AppTheme.fontFamily,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                    color: routeColor,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    step.instruction,
                                    style: TextStyle(
                                      fontFamily: AppTheme.fontFamily,
                                      fontSize: 12.5,
                                      color: primaryText,
                                    ),
                                  ),
                                ),
                                if (step.distanceMeters > 0) ...[
                                  const SizedBox(width: 8),
                                  Text(
                                    _formatDistance(step.distanceMeters),
                                    style: TextStyle(
                                      fontFamily: AppTheme.fontFamily,
                                      fontSize: 12,
                                      color: subtleText,
                                    ),
                                  ),
                                ],
                              ],
                            );
                          },
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RouteDirectionArrow extends StatelessWidget {
  final double angleRadians;
  final Color color;
  final Color casingColor;

  const _RouteDirectionArrow({
    required this.angleRadians,
    required this.color,
    required this.casingColor,
  });

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: angleRadians,
      child: CustomPaint(
        size: const Size(20, 20),
        painter: _ArrowHeadPainter(
          fillColor: color,
          casingColor: casingColor,
        ),
      ),
    );
  }
}

class _ArrowHeadPainter extends CustomPainter {
  final Color fillColor;
  final Color casingColor;

  const _ArrowHeadPainter({
    required this.fillColor,
    required this.casingColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final path = Path()
      ..moveTo(cx + 6.5, cy)
      ..lineTo(cx - 4.5, cy - 5.5)
      ..lineTo(cx - 2.0, cy)
      ..lineTo(cx - 4.5, cy + 5.5)
      ..close();

    final casingPaint = Paint()
      ..color = casingColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..strokeJoin = StrokeJoin.round;
    final fillPaint = Paint()
      ..color = fillColor
      ..style = PaintingStyle.fill;

    canvas.drawPath(path, casingPaint);
    canvas.drawPath(path, fillPaint);
  }

  @override
  bool shouldRepaint(covariant _ArrowHeadPainter oldDelegate) =>
      oldDelegate.fillColor != fillColor ||
      oldDelegate.casingColor != casingColor;
}

class _MapControlButton extends StatelessWidget {
  final AppIconGlyph icon;
  final String tooltip;
  final Color backgroundColor;
  final Color iconColor;
  final VoidCallback onTap;

  const _MapControlButton({
    required this.icon,
    required this.tooltip,
    required this.backgroundColor,
    required this.iconColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: SizedBox(
            width: 36,
            height: 36,
            child: Center(
              child: AppIcon(icon, size: 17, color: iconColor),
            ),
          ),
        ),
      ),
    );
  }
}

class _UserLocationMarker extends StatelessWidget {
  final String label;
  final bool isDark;

  const _UserLocationMarker({
    required this.label,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    const markerBlue = Color(0xFF1A73E8);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1C1A21) : AppColors.pureWhite,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            label,
            style: const TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: markerBlue,
            ),
          ),
        ),
        const SizedBox(height: 3),
        Container(
          width: 18,
          height: 18,
          decoration: const BoxDecoration(
            color: AppColors.pureWhite,
            shape: BoxShape.circle,
          ),
          padding: const EdgeInsets.all(3),
          child: const DecoratedBox(
            decoration: BoxDecoration(
              color: markerBlue,
              shape: BoxShape.circle,
            ),
          ),
        ),
      ],
    );
  }
}

class _StoreDestinationMarker extends StatelessWidget {
  final Color accentColor;
  final bool isDark;

  const _StoreDestinationMarker({
    required this.accentColor,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: accentColor,
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Text(
            'Store',
            style: TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: AppColors.pureWhite,
            ),
          ),
        ),
        const SizedBox(height: 3),
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1C1A21) : AppColors.pureWhite,
            shape: BoxShape.circle,
          ),
          padding: const EdgeInsets.all(3),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: accentColor,
              shape: BoxShape.circle,
            ),
            child: const Center(
              child: AppIcon(
                AppIconGlyph.shopWindow,
                size: 16,
                color: AppColors.pureWhite,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
