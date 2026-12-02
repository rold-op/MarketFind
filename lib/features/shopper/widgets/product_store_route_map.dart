import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart' hide Path;
import 'package:material_ui/material_ui.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../services/open_route_service.dart';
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

/// Decodes an OSRM encoded polyline string (precision 1e5) into [LatLng] points.
List<LatLng> decodeEncodedPolyline(String encoded, {int precision = 5}) =>
    CoordinateGuard.decodeEncodedPolyline(encoded);

AppIconGlyph _maneuverIconFor(RouteManeuverStep step) {
  switch (step.maneuverType) {
    case 'arrive':
      return AppIconGlyph.locationPinSolid;
    case 'depart':
      return AppIconGlyph.gps;
    case 'roundabout':
    case 'rotary':
      return AppIconGlyph.restart;
    case 'turn':
    case 'end of road':
    case 'fork':
      if (step.modifier.contains('left')) return AppIconGlyph.arrowBack;
      if (step.modifier.contains('right')) return AppIconGlyph.chevronRight;
      return AppIconGlyph.nearMe;
    default:
      return AppIconGlyph.nearMe;
  }
}

/// Computes the exact 50% cumulative-distance geographic midpoint along a route path
/// so the floating ETA + Distance callout sits cleanly on the route line.
LatLng? _computeRouteMidpoint(List<LatLng> points) {
  if (points.length < 2) return null;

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
  if (total <= 10) {
    return LatLng(
      (points.first.latitude + points.last.latitude) / 2,
      (points.first.longitude + points.last.longitude) / 2,
    );
  }

  final halfDist = total * 0.5;
  var segIdx = 0;
  for (var i = 1; i < cumulative.length; i++) {
    if (cumulative[i] >= halfDist) {
      segIdx = i - 1;
      break;
    }
  }
  final a = points[segIdx];
  final b = points[(segIdx + 1).clamp(0, points.length - 1)];
  final segStart = cumulative[segIdx];
  final segLen = cumulative[segIdx + 1] - segStart;
  final t =
      segLen > 0 ? ((halfDist - segStart) / segLen).clamp(0.0, 1.0) : 0.5;

  return LatLng(
    a.latitude + (b.latitude - a.latitude) * t,
    a.longitude + (b.longitude - a.longitude) * t,
  );
}

class ProductStoreRouteMap extends StatefulWidget {
  final String storeName;
  final String storeAddress;
  final double storeLatitude;
  final double storeLongitude;
  final double? fallbackOriginLatitude;
  final double? fallbackOriginLongitude;

  const ProductStoreRouteMap({
    super.key,
    required this.storeName,
    required this.storeAddress,
    required this.storeLatitude,
    required this.storeLongitude,
    this.fallbackOriginLatitude,
    this.fallbackOriginLongitude,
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
  RouteTravelMode _travelMode = RouteTravelMode.driving;
  _LocationAccessState _locationState = _LocationAccessState.idle;

  LatLng? _userLatLng;
  List<LatLng> _routePoints = const [];
  LatLng? _routeMidpoint;
  List<RouteManeuverStep> _routeSteps = const [];
  double? _routeDistanceMeters;
  double? _routeDurationSeconds;
  bool _isRoadSnapped = false;
  bool _isFetchingRoute = false;
  String? _routeErrorMessage;
  int _routeRequestId = 0;
  int _routeVersion = 0;

  bool get _hasValidStoreCoords =>
      CoordinateGuard.isValidPair(widget.storeLatitude, widget.storeLongitude);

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
          _routeMidpoint = null;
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
    final hasCustomFallback = CoordinateGuard.isValidPair(
      widget.fallbackOriginLatitude,
      widget.fallbackOriginLongitude,
    );
    var originLat = hasCustomFallback
        ? widget.fallbackOriginLatitude!
        : AppConstants.defaultLatitude;
    var originLng = hasCustomFallback
        ? widget.fallbackOriginLongitude!
        : AppConstants.defaultLongitude;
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
    RouteTravelMode mode,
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
        _routeErrorMessage = null;
        if (_routePoints.length < 2) {
          _routePoints = immediatePoints;
          _routeMidpoint = _computeRouteMidpoint(immediatePoints);
          _routeDistanceMeters = directDistance;
          _routeSteps = [
            RouteManeuverStep(
              maneuverType: 'depart',
              modifier: 'straight',
              streetName: '',
              instruction: 'Head toward ${widget.storeName}',
              distanceMeters: directDistance,
              location: origin,
            ),
            RouteManeuverStep(
              maneuverType: 'arrive',
              modifier: '',
              streetName: '',
              instruction: 'Arrive at ${widget.storeName}',
              distanceMeters: 0,
              location: destination,
            ),
          ];
          _routeVersion++;
        }
      });
      _fitCameraToScene();
    }

    final payload = await OpenRouteService.fetchRoute(
      origin: origin,
      destination: destination,
      mode: mode,
      destinationLabel: widget.storeName,
    );

    if (!mounted || reqId != _routeRequestId) return;
    setState(() {
      _routePoints = payload.points;
      _routeMidpoint = _computeRouteMidpoint(payload.points);
      _routeSteps = payload.steps;
      _routeDistanceMeters = payload.distanceMeters;
      _routeDurationSeconds = payload.durationSeconds;
      _isRoadSnapped = payload.isRoadSnapped;
      _routeErrorMessage = payload.errorMessage;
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
      _routeMidpoint = null;
      _routeSteps = const [];
      _routeDistanceMeters = null;
      _routeDurationSeconds = null;
      _isRoadSnapped = false;
      _routeErrorMessage = null;
      _routeVersion++;
    });
    _fitCameraToScene();
  }

  Future<void> _switchTravelMode(RouteTravelMode nextMode) async {
    if (_travelMode == nextMode) return;
    setState(() => _travelMode = nextMode);
    if (_isRouteActive && _userLatLng != null) {
      await _fetchRoute(_userLatLng!, _storeLatLng, nextMode);
    }
  }

  Future<void> _launchExternalNav() async {
    final result = await OpenRouteService.launchExternalNavigation(
      destLat: _storeLatLng.latitude,
      destLng: _storeLatLng.longitude,
      label: widget.storeName,
      originLat: _userLatLng?.latitude,
      originLng: _userLatLng?.longitude,
      mode: _travelMode,
    );
    if (!result.launched) {
      await Clipboard.setData(
        ClipboardData(text: result.fallbackUri.toString()),
      );
      if (!mounted) return;
      AppSnackBar.info(
        context,
        'OpenStreetMap directions link copied for ${widget.storeName}.',
      );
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

  String _formatDistance(double meters) =>
      OpenRouteResult.formatRouteDistance(meters);

  String _formatEta(
    double? durationSeconds,
    double distanceMeters,
    RouteTravelMode mode,
  ) =>
      OpenRouteResult.formatRouteEta(
        durationSeconds: durationSeconds,
        distanceMeters: distanceMeters,
        mode: mode,
      );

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
                      urlTemplate: OpenRouteService.osmTileUrl,
                      userAgentPackageName:
                          OpenRouteService.userAgentPackageName,
                    ),
                    if (_isRouteActive && _routePoints.length >= 2)
                      RoutePathLayer(
                        key: ValueKey(
                          'route-path-$_routeVersion-${_routePoints.length}',
                        ),
                        points: _routePoints,
                        isRoadSnapped: _isRoadSnapped,
                        isDark: isDark,
                      ),
                    IgnorePointer(
                      child: MarkerLayer(
                        markers: [
                          if (_isRouteActive &&
                              _routeMidpoint != null &&
                              _routeDistanceMeters != null)
                            Marker(
                              point: _routeMidpoint!,
                              width: 142,
                              height: 46,
                              alignment: Alignment.center,
                              child: _RouteMidpointCallout(
                                etaLabel: _formatEta(
                                  _routeDurationSeconds,
                                  _routeDistanceMeters!,
                                  _travelMode,
                                ),
                                distanceLabel:
                                    _formatDistance(_routeDistanceMeters!),
                                mode: _travelMode,
                              ),
                            ),
                          if (_isRouteActive && _userLatLng != null)
                            Marker(
                              point: _userLatLng!,
                              width: 82,
                              height: 62,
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
                            width: 146,
                            height: 68,
                            alignment: Alignment.topCenter,
                            child: _StoreDestinationMarker(
                              label: widget.storeName,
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

                // OSM attribution (bottom-right)
                Positioned(
                  right: 8,
                  bottom: 6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2.5,
                    ),
                    decoration: BoxDecoration(
                      color: controlBg.withValues(alpha: 0.88),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      OpenRouteService.osmAttribution,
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
                                children: RouteTravelMode.values.map((mode) {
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
                        if (_routeErrorMessage != null &&
                            !_isFetchingRoute) ...[
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.lowStockBg,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    _routeErrorMessage!,
                                    style: const TextStyle(
                                      fontFamily: AppTheme.fontFamily,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.lowStockAmber,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                TextButton(
                                  onPressed: _userLatLng == null
                                      ? null
                                      : () => _fetchRoute(
                                            _userLatLng!,
                                            _storeLatLng,
                                            _travelMode,
                                          ),
                                  style: TextButton.styleFrom(
                                    foregroundColor: AppColors.primaryMaroon,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    minimumSize: Size.zero,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  child: const Text('Retry'),
                                ),
                              ],
                            ),
                          ),
                        ],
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
                              final step = entry.value;
                              return Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      width: 24,
                                      height: 24,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: isDark
                                            ? const Color(0xFF26232D)
                                            : AppColors.pureWhite,
                                        borderRadius: BorderRadius.circular(7),
                                      ),
                                      child: AppIcon(
                                        _maneuverIconFor(step),
                                        size: 13,
                                        color: routeColor,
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
                                        step.formattedDistance,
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
                        const SizedBox(height: 12),
                        SizedBox(
                          height: 44,
                          child: OutlinedButton.icon(
                            onPressed: _launchExternalNav,
                            style: OutlinedButton.styleFrom(
                              backgroundColor: isDark
                                  ? const Color(0xFF26232D)
                                  : AppColors.pureWhite,
                              foregroundColor: primaryText,
                              side: BorderSide.none,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            icon: AppIcon(
                              AppIconGlyph.nearMe,
                              size: 16,
                              color: routeColor,
                            ),
                            label: const Text(
                              'Start Navigation',
                              style: TextStyle(
                                fontFamily: AppTheme.fontFamily,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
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
  final List<RouteManeuverStep> initialSteps;
  final double? initialDistanceMeters;
  final double? initialDurationSeconds;
  final RouteTravelMode initialMode;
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
  late RouteTravelMode _mode;
  LatLng? _origin;
  late List<LatLng> _routePoints;
  LatLng? _routeMidpoint;
  late List<RouteManeuverStep> _steps;
  double? _distanceMeters;
  double? _durationSeconds;
  bool _isRoadSnapped = true;
  bool _mapReady = false;
  bool _isFetching = false;
  bool _stepsExpanded = false;
  bool _userMovedCamera = false;
  String? _routeErrorMessage;
  int _routeVersion = 0;
  StreamSubscription<Position>? _positionSub;

  @override
  void initState() {
    super.initState();
    _mode = widget.initialMode;
    _origin = widget.initialOrigin;
    _routePoints = widget.initialRoutePoints;
    _routeMidpoint = _computeRouteMidpoint(widget.initialRoutePoints);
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
          if (!CoordinateGuard.isValidPair(pos.latitude, pos.longitude)) {
            return;
          }
          final nextOrigin = LatLng(pos.latitude, pos.longitude);
          final movedMeters = _origin == null
              ? 999.0
              : Geolocator.distanceBetween(
                  _origin!.latitude,
                  _origin!.longitude,
                  nextOrigin.latitude,
                  nextOrigin.longitude,
                );
          setState(() => _origin = nextOrigin);

          // Gently follow buyer only while user has not manually panned/zoomed
          if (!_userMovedCamera && _mapReady) {
            _mapController.move(nextOrigin, _mapController.camera.zoom);
          }
          if (movedMeters >= 45 && !_isFetching) {
            _recalculate(_mode, recenterAfter: false);
          }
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

  Future<void> _recalculate(
    RouteTravelMode nextMode, {
    bool recenterAfter = true,
  }) async {
    setState(() {
      _mode = nextMode;
      _isFetching = true;
      _routeErrorMessage = null;
    });
    final origin = _origin;
    if (origin == null) {
      setState(() => _isFetching = false);
      return;
    }

    final payload = await OpenRouteService.fetchRoute(
      origin: origin,
      destination: widget.storeLatLng,
      mode: nextMode,
      destinationLabel: widget.storeName,
    );

    if (!mounted) return;
    setState(() {
      _routePoints = payload.points;
      _routeMidpoint = _computeRouteMidpoint(payload.points);
      _steps = payload.steps;
      _distanceMeters = payload.distanceMeters;
      _durationSeconds = payload.durationSeconds;
      _isRoadSnapped = payload.isRoadSnapped;
      _routeErrorMessage = payload.errorMessage;
      _isFetching = false;
      _routeVersion++;
    });
    if (recenterAfter) {
      _recenterCamera();
    }
  }

  void _recenterCamera() {
    setState(() => _userMovedCamera = false);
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
          padding: const EdgeInsets.fromLTRB(48, 100, 48, 250),
          maxZoom: 17.0,
        ),
      );
    });
  }

  Future<void> _launchExternalNav() async {
    final result = await OpenRouteService.launchExternalNavigation(
      destLat: widget.storeLatLng.latitude,
      destLng: widget.storeLatLng.longitude,
      label: widget.storeName,
      originLat: _origin?.latitude,
      originLng: _origin?.longitude,
      mode: _mode,
    );
    if (!result.launched) {
      await Clipboard.setData(
        ClipboardData(text: result.fallbackUri.toString()),
      );
      if (!mounted) return;
      AppSnackBar.info(
        context,
        'OpenStreetMap directions link copied for ${widget.storeName}.',
      );
    }
  }

  String _formatDistance(double meters) =>
      OpenRouteResult.formatRouteDistance(meters);

  String _formatEta(double? durationSeconds, double distanceMeters) =>
      OpenRouteResult.formatRouteEta(
        durationSeconds: durationSeconds,
        distanceMeters: distanceMeters,
        mode: _mode,
      );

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
              onPositionChanged: (_, hasGesture) {
                if (hasGesture && !_userMovedCamera && mounted) {
                  setState(() => _userMovedCamera = true);
                }
              },
              onMapReady: () {
                _mapReady = true;
                _fitBounds();
              },
            ),
            children: [
              TileLayer(
                urlTemplate: OpenRouteService.osmTileUrl,
                userAgentPackageName: OpenRouteService.userAgentPackageName,
              ),
              if (_routePoints.length >= 2)
                RoutePathLayer(
                  key: ValueKey(
                    'fs-path-$_routeVersion-${_routePoints.length}',
                  ),
                  points: _routePoints,
                  isRoadSnapped: _isRoadSnapped,
                  isDark: isDark,
                  strokeWidth: 6.5,
                ),
              IgnorePointer(
                child: MarkerLayer(
                  markers: [
                    if (_routeMidpoint != null && _distanceMeters != null)
                      Marker(
                        point: _routeMidpoint!,
                        width: 142,
                        height: 46,
                        alignment: Alignment.center,
                        child: _RouteMidpointCallout(
                          etaLabel: _formatEta(
                            _durationSeconds,
                            _distanceMeters!,
                          ),
                          distanceLabel: _formatDistance(_distanceMeters!),
                          mode: _mode,
                        ),
                      ),
                    if (_origin != null)
                      Marker(
                        point: _origin!,
                        width: 82,
                        height: 62,
                        alignment: Alignment.center,
                        child: _UserLocationMarker(
                          label: widget.isFallbackOrigin ? 'Start' : 'You',
                          isDark: isDark,
                        ),
                      ),
                    Marker(
                      point: widget.storeLatLng,
                      width: 146,
                      height: 68,
                      alignment: Alignment.topCenter,
                      child: _StoreDestinationMarker(
                        label: widget.storeName,
                        accentColor: AppColors.primaryMaroon,
                        isDark: isDark,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          // Pinned Top-Left Back Button + Top-Right Floating "Recenter" Pill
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
                    color: _userMovedCamera
                        ? AppColors.primaryMaroon
                        : sheetBg.withValues(alpha: 0.94),
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      onTap: _recenterCamera,
                      borderRadius: BorderRadius.circular(14),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 11,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AppIcon(
                              AppIconGlyph.gps,
                              size: 18,
                              color: _userMovedCamera
                                  ? AppColors.pureWhite
                                  : routeColor,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Recenter',
                              style: TextStyle(
                                fontFamily: AppTheme.fontFamily,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: _userMovedCamera
                                    ? AppColors.pureWhite
                                    : primaryText,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Bottom Route Summary, Turn-by-Turn Directions & Start Navigation Sheet
          Positioned(
            left: 14,
            right: 14,
            bottom: MediaQuery.paddingOf(context).bottom + 14,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: sheetBg.withValues(alpha: 0.90),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    OpenRouteService.osmAttribution,
                    style: TextStyle(
                      fontFamily: AppTheme.fontFamily,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: subtleText,
                    ),
                  ),
                ),
                Container(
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
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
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
                              children: RouteTravelMode.values.map((m) {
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
                                        color: sel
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
                      if (_routeErrorMessage != null && !_isFetching) ...[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.lowStockBg,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  _routeErrorMessage!,
                                  style: const TextStyle(
                                    fontFamily: AppTheme.fontFamily,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.lowStockAmber,
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: () => _recalculate(_mode),
                                style: TextButton.styleFrom(
                                  foregroundColor: AppColors.primaryMaroon,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  minimumSize: Size.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        ),
                      ],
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
                            constraints: const BoxConstraints(maxHeight: 190),
                            child: ListView.separated(
                              shrinkWrap: true,
                              padding: const EdgeInsets.only(top: 8),
                              itemCount: _steps.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 8),
                              itemBuilder: (_, idx) {
                                final step = _steps[idx];
                                return Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      width: 24,
                                      height: 24,
                                      decoration: BoxDecoration(
                                        color: chipSurface,
                                        borderRadius: BorderRadius.circular(7),
                                      ),
                                      alignment: Alignment.center,
                                      child: AppIcon(
                                        _maneuverIconFor(step),
                                        size: 13,
                                        color: routeColor,
                                      ),
                                    ),
                                    const SizedBox(width: 9),
                                    Expanded(
                                      child: Text(
                                        step.instruction,
                                        style: TextStyle(
                                          fontFamily: AppTheme.fontFamily,
                                          fontSize: 12.5,
                                          height: 1.35,
                                          color: primaryText,
                                        ),
                                      ),
                                    ),
                                    if (step.distanceMeters > 0) ...[
                                      const SizedBox(width: 8),
                                      Text(
                                        step.formattedDistance,
                                        style: TextStyle(
                                          fontFamily: AppTheme.fontFamily,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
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
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 46,
                        child: ElevatedButton.icon(
                          onPressed: _launchExternalNav,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primaryMaroon,
                            foregroundColor: AppColors.pureWhite,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          icon: const AppIcon(
                            AppIconGlyph.nearMe,
                            size: 17,
                            color: AppColors.pureWhite,
                          ),
                          label: const Text(
                            'Start Navigation',
                            style: TextStyle(
                              fontFamily: AppTheme.fontFamily,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// High-visibility continuous solid road route overlay painted directly from
/// [MapCamera.latLngToScreenOffset], immune to PolylineLayer culling/sizing bugs.
class RoutePathLayer extends StatelessWidget {
  final List<LatLng> points;
  final bool isRoadSnapped;
  final bool isDark;
  final double strokeWidth;

  const RoutePathLayer({
    super.key,
    required this.points,
    required this.isRoadSnapped,
    required this.isDark,
    this.strokeWidth = 5.5,
  });

  @override
  Widget build(BuildContext context) {
    final camera = MapCamera.of(context);
    return Positioned.fill(
      child: IgnorePointer(
        child: CustomPaint(
          painter: _RoutePathPainter(
            camera: camera,
            points: points,
            isRoadSnapped: isRoadSnapped,
            isDark: isDark,
            strokeWidth: strokeWidth,
          ),
        ),
      ),
    );
  }
}

class _RoutePathPainter extends CustomPainter {
  final MapCamera camera;
  final List<LatLng> points;
  final bool isRoadSnapped;
  final bool isDark;
  final double strokeWidth;

  static const Color _routeFill = Color(0xFF2B4EFF);
  static const Color _routeOutline = Color(0xFF1A2A7A);

  const _RoutePathPainter({
    required this.camera,
    required this.points,
    required this.isRoadSnapped,
    required this.isDark,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2 || size.isEmpty) return;

    final screenPoints = <Offset>[];
    for (final pt in points) {
      final offset = camera.latLngToScreenOffset(pt);
      if (!offset.dx.isFinite || !offset.dy.isFinite) continue;
      if (screenPoints.isEmpty ||
          (offset - screenPoints.last).distanceSquared >= 0.25) {
        screenPoints.add(offset);
      }
    }
    if (screenPoints.length < 2) {
      screenPoints
        ..clear()
        ..add(camera.latLngToScreenOffset(points.first))
        ..add(camera.latLngToScreenOffset(points.last));
    }

    final rawPath = Path()..moveTo(screenPoints.first.dx, screenPoints.first.dy);
    for (var i = 1; i < screenPoints.length; i++) {
      rawPath.lineTo(screenPoints[i].dx, screenPoints[i].dy);
    }

    final drawPath = isRoadSnapped
        ? rawPath
        : _buildDashedPath(rawPath, dashLength: 10, gapLength: 7);

    // 1. Subtle high-contrast outer halo
    final haloPaint = Paint()
      ..color = (isDark ? const Color(0xFF121116) : AppColors.pureWhite)
          .withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth + 5.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // 2. Crisp dark royal-indigo route casing (matches modern navigation maps)
    final outlinePaint = Paint()
      ..color = _routeOutline
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth + 3.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // 3. Vibrant continuous royal-blue route core
    final corePaint = Paint()
      ..color = _routeFill
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(drawPath, haloPaint);
    canvas.drawPath(drawPath, outlinePaint);
    canvas.drawPath(drawPath, corePaint);
  }

  Path _buildDashedPath(
    Path source, {
    required double dashLength,
    required double gapLength,
  }) {
    final dashed = Path();
    for (final metric in source.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final end = (distance + dashLength).clamp(0.0, metric.length);
        dashed.addPath(metric.extractPath(distance, end), Offset.zero);
        distance += dashLength + gapLength;
      }
    }
    return dashed;
  }

  @override
  bool shouldRepaint(covariant _RoutePathPainter oldDelegate) =>
      oldDelegate.camera != camera ||
      oldDelegate.points != points ||
      oldDelegate.isRoadSnapped != isRoadSnapped ||
      oldDelegate.isDark != isDark ||
      oldDelegate.strokeWidth != strokeWidth;
}

class _RouteMidpointCallout extends StatelessWidget {
  final String etaLabel;
  final String distanceLabel;
  final RouteTravelMode mode;

  const _RouteMidpointCallout({
    required this.etaLabel,
    required this.distanceLabel,
    required this.mode,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFF2B4EFF),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: AppColors.pureWhite,
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.22),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppIcon(
                mode == RouteTravelMode.walking
                    ? AppIconGlyph.walking
                    : AppIconGlyph.nearMe,
                size: 12,
                color: AppColors.pureWhite,
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  etaLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: AppTheme.fontFamily,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: AppColors.pureWhite,
                    height: 1.15,
                  ),
                ),
              ),
            ],
          ),
          Text(
            distanceLabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: AppColors.pureWhite.withValues(alpha: 0.88),
              height: 1.15,
            ),
          ),
        ],
      ),
    );
  }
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
        const SizedBox(height: 2),
        Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: markerBlue.withValues(alpha: 0.22),
                shape: BoxShape.circle,
              ),
            ),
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
        ),
      ],
    );
  }
}

class _StoreDestinationMarker extends StatelessWidget {
  final String label;
  final Color accentColor;
  final bool isDark;

  const _StoreDestinationMarker({
    required this.label,
    required this.accentColor,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final display = label.trim().isNotEmpty ? label.trim() : 'Store';
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          constraints: const BoxConstraints(maxWidth: 138),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: accentColor,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            display,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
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
