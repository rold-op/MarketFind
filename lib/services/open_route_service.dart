import 'dart:convert';
import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart' hide Path;
import 'package:url_launcher/url_launcher.dart';

/// Travel profile for OSRM open-source routing.
enum RouteTravelMode {
  driving,
  walking;

  String get label => this == driving ? 'Drive' : 'Walk';

  String get osrmProfile => this == driving ? 'driving' : 'foot';

  String get osmDeProfile => this == driving ? 'routed-car' : 'routed-foot';

  String get osmWebEngine =>
      this == driving ? 'fossgis_osrm_car' : 'fossgis_osrm_foot';
}

/// Strict coordinate integrity utilities preventing null/NaN/string/swapped-axis bugs.
class CoordinateGuard {
  CoordinateGuard._();

  static double? tryParseDouble(Object? raw) {
    if (raw == null) return null;
    if (raw is num) {
      final v = raw.toDouble();
      return v.isFinite ? v : null;
    }
    if (raw is String) {
      final parsed = double.tryParse(raw.trim());
      return (parsed != null && parsed.isFinite) ? parsed : null;
    }
    return null;
  }

  static bool isValidPair(double? lat, double? lng) {
    if (lat == null || lng == null) return false;
    if (!lat.isFinite || !lng.isFinite) return false;
    if (lat < -90.0 || lat > 90.0) return false;
    if (lng < -180.0 || lng > 180.0) return false;
    if (lat == 0.0 && lng == 0.0) return false;
    return true;
  }

  static bool isValidLatLng(LatLng? point) {
    if (point == null) return false;
    return isValidPair(point.latitude, point.longitude);
  }

  static LatLng? fromDynamic({
    required Object? lat,
    required Object? lng,
  }) {
    final parsedLat = tryParseDouble(lat);
    final parsedLng = tryParseDouble(lng);
    if (!isValidPair(parsedLat, parsedLng)) return null;
    return LatLng(parsedLat!, parsedLng!);
  }

  /// Converts GeoJSON `[longitude, latitude]` array into validated `LatLng(latitude, longitude)` list.
  static List<LatLng> parseGeoJsonCoordinates(List<dynamic> rawCoords) {
    final points = <LatLng>[];
    for (final entry in rawCoords) {
      if (entry is List && entry.length >= 2) {
        final lng = tryParseDouble(entry[0]);
        final lat = tryParseDouble(entry[1]);
        if (isValidPair(lat, lng)) {
          points.add(LatLng(lat!, lng!));
        }
      }
    }
    return points;
  }

  /// Pure-Dart polyline5 decoder (used as compact fallback when full GeoJSON times out).
  static List<LatLng> decodeEncodedPolyline(String encoded) {
    final points = <LatLng>[];
    var index = 0;
    final len = encoded.length;
    var lat = 0;
    var lng = 0;

    while (index < len) {
      var shift = 0;
      var result = 0;
      int byte;
      do {
        if (index >= len) return points;
        byte = encoded.codeUnitAt(index++) - 63;
        result |= (byte & 0x1F) << shift;
        shift += 5;
      } while (byte >= 0x20);
      final deltaLat = (result & 1) != 0 ? ~(result >> 1) : (result >> 1);
      lat += deltaLat;

      shift = 0;
      result = 0;
      do {
        if (index >= len) return points;
        byte = encoded.codeUnitAt(index++) - 63;
        result |= (byte & 0x1F) << shift;
        shift += 5;
      } while (byte >= 0x20);
      final deltaLng = (result & 1) != 0 ? ~(result >> 1) : (result >> 1);
      lng += deltaLng;

      final resolvedLat = lat / 1e5;
      final resolvedLng = lng / 1e5;
      if (isValidPair(resolvedLat, resolvedLng)) {
        points.add(LatLng(resolvedLat, resolvedLng));
      }
    }
    return points;
  }
}

/// Strongly-typed turn-by-turn maneuver parsed from an OSRM route step.
class RouteManeuverStep {
  final String maneuverType;
  final String modifier;
  final String streetName;
  final String instruction;
  final double distanceMeters;
  final double durationSeconds;
  final LatLng? location;

  const RouteManeuverStep({
    required this.maneuverType,
    required this.modifier,
    required this.streetName,
    required this.instruction,
    required this.distanceMeters,
    this.durationSeconds = 0,
    this.location,
  });

  String get formattedDistance {
    if (distanceMeters <= 0) return 'Destination';
    if (distanceMeters < 1000) return '${distanceMeters.round()} m';
    return '${(distanceMeters / 1000).toStringAsFixed(1)} km';
  }
}

/// Complete parsed route response from OSRM (or resilient fallback).
class OpenRouteResult {
  final LatLng origin;
  final LatLng destination;
  final List<LatLng> points;
  final double distanceMeters;
  final double? durationSeconds;
  final List<RouteManeuverStep> steps;
  final bool isRoadSnapped;
  final RouteTravelMode mode;
  final String providerLabel;
  final String? errorMessage;

  const OpenRouteResult({
    required this.origin,
    required this.destination,
    required this.points,
    required this.distanceMeters,
    required this.durationSeconds,
    required this.steps,
    required this.isRoadSnapped,
    required this.mode,
    required this.providerLabel,
    this.errorMessage,
  });

  String get formattedDistance => formatRouteDistance(distanceMeters);

  String get formattedEta => formatRouteEta(
        durationSeconds: durationSeconds,
        distanceMeters: distanceMeters,
        mode: mode,
      );

  static String formatRouteDistance(double meters) {
    if (!meters.isFinite || meters <= 0) return '0 m';
    if (meters < 1000) return '${meters.round()} m';
    return '${(meters / 1000).toStringAsFixed(2)} km';
  }

  static String formatRouteEta({
    required double? durationSeconds,
    required double distanceMeters,
    required RouteTravelMode mode,
  }) {
    final suffix = mode == RouteTravelMode.driving ? 'drive' : 'walk';
    if (durationSeconds != null &&
        durationSeconds.isFinite &&
        durationSeconds > 0) {
      final mins = (durationSeconds / 60.0).round().clamp(1, 9999);
      return mins < 60
          ? '$mins min $suffix'
          : '${mins ~/ 60}h ${mins % 60}m $suffix';
    }
    final metersPerMin = mode == RouteTravelMode.driving ? 420.0 : 75.0;
    final mins = (distanceMeters / metersPerMin).round().clamp(1, 9999);
    return mins < 60
        ? '~$mins min $suffix'
        : '~${mins ~/ 60}h ${mins % 60}m $suffix';
  }
}

/// Outcome of launching an external open-source / native navigation app.
class ExternalNavLaunchResult {
  final bool launched;
  final Uri fallbackUri;

  const ExternalNavLaunchResult({
    required this.launched,
    required this.fallbackUri,
  });
}

/// 100% Free, Keyless Open-Source GIS Service powered by OpenStreetMap, OSRM & Nominatim.
class OpenRouteService {
  OpenRouteService._();

  static const String osmTileUrl =
      'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
  static const String userAgent =
      'MARKETFind-App/1.0 (+https://marketfind.app)';
  static const String userAgentPackageName = 'com.marketfind.marketfind';
  static const String osmAttribution = '© OpenStreetMap contributors';

  static const Map<String, String> _requestHeaders = {
    'Accept': 'application/json',
    'User-Agent': userAgent,
  };

  /// Fetches an exact road route from OSRM (`overview=full&geometries=geojson&steps=true`)
  /// with automatic compact/mirror fallback and graceful direct-path resilience offline.
  static Future<OpenRouteResult> fetchRoute({
    required LatLng origin,
    required LatLng destination,
    required RouteTravelMode mode,
    required String destinationLabel,
    http.Client? client,
  }) async {
    final cleanLabel =
        destinationLabel.trim().isNotEmpty ? destinationLabel.trim() : 'Store';

    if (!CoordinateGuard.isValidLatLng(origin) ||
        !CoordinateGuard.isValidLatLng(destination)) {
      return OpenRouteResult(
        origin: origin,
        destination: destination,
        points: const [],
        distanceMeters: 0,
        durationSeconds: null,
        steps: const [],
        isRoadSnapped: false,
        mode: mode,
        providerLabel: 'Invalid coordinates',
        errorMessage: 'Origin or store coordinates are invalid.',
      );
    }

    final directDistance = Geolocator.distanceBetween(
      origin.latitude,
      origin.longitude,
      destination.latitude,
      destination.longitude,
    );

    // OSRM strictly requires `{longitude},{latitude};{longitude},{latitude}`
    final coordPath =
        '${origin.longitude},${origin.latitude};${destination.longitude},${destination.latitude}';

    final endpoints = <({Uri uri, String provider})>[
      (
        uri: Uri.parse(
          'https://router.project-osrm.org/route/v1/${mode.osrmProfile}/$coordPath'
          '?overview=full&geometries=geojson&steps=true',
        ),
        provider: 'OSRM (GeoJSON)',
      ),
      (
        uri: Uri.parse(
          'https://router.project-osrm.org/route/v1/${mode.osrmProfile}/$coordPath'
          '?overview=simplified&geometries=polyline&steps=true',
        ),
        provider: 'OSRM (Compact)',
      ),
      (
        uri: Uri.parse(
          'https://routing.openstreetmap.de/${mode.osmDeProfile}/route/v1/${mode.osrmProfile}/$coordPath'
          '?overview=full&geometries=geojson&steps=true',
        ),
        provider: 'OSM.de OSRM',
      ),
    ];

    final httpClient = client ?? http.Client();
    final shouldCloseClient = client == null;

    try {
      for (final endpoint in endpoints) {
        try {
          final response = await httpClient
              .get(endpoint.uri, headers: _requestHeaders)
              .timeout(const Duration(seconds: 10));

          if (response.statusCode != 200) continue;

          final parsed = parseOsrmResponse(
            responseBody: response.body,
            origin: origin,
            destination: destination,
            mode: mode,
            destinationLabel: cleanLabel,
            providerLabel: endpoint.provider,
            fallbackDistance: directDistance,
          );
          if (parsed != null) return parsed;
        } catch (_) {
          continue;
        }
      }
    } finally {
      if (shouldCloseClient) {
        httpClient.close();
      }
    }

    // Graceful offline / timeout fallback with clear retry cue
    return OpenRouteResult(
      origin: origin,
      destination: destination,
      points: <LatLng>[origin, destination],
      distanceMeters: directDistance,
      durationSeconds: null,
      steps: <RouteManeuverStep>[
        RouteManeuverStep(
          maneuverType: 'depart',
          modifier: 'straight',
          streetName: '',
          instruction: 'Head toward $cleanLabel',
          distanceMeters: directDistance,
          location: origin,
        ),
        RouteManeuverStep(
          maneuverType: 'arrive',
          modifier: '',
          streetName: '',
          instruction: 'Arrive at $cleanLabel',
          distanceMeters: 0,
          location: destination,
        ),
      ],
      isRoadSnapped: false,
      mode: mode,
      providerLabel: 'Direct Preview',
      errorMessage:
          'Could not reach OSRM routing server. Showing direct path — tap Retry to fetch road route.',
    );
  }

  /// Pure, deterministic OSRM JSON parser (unit-testable without network).
  static OpenRouteResult? parseOsrmResponse({
    required String responseBody,
    required LatLng origin,
    required LatLng destination,
    required RouteTravelMode mode,
    required String destinationLabel,
    required String providerLabel,
    double? fallbackDistance,
  }) {
    final dynamic decoded;
    try {
      decoded = jsonDecode(responseBody);
    } catch (_) {
      return null;
    }
    if (decoded is! Map<String, dynamic>) return null;

    final routes = decoded['routes'];
    if (routes is! List || routes.isEmpty) return null;
    final primary = routes.first;
    if (primary is! Map<String, dynamic>) return null;

    final dist = CoordinateGuard.tryParseDouble(primary['distance']);
    final dur = CoordinateGuard.tryParseDouble(primary['duration']);

    List<LatLng> parsedPoints = const [];
    final rawGeom = primary['geometry'];
    if (rawGeom is Map<String, dynamic>) {
      final rawCoords = rawGeom['coordinates'];
      if (rawCoords is List) {
        parsedPoints = CoordinateGuard.parseGeoJsonCoordinates(rawCoords);
      }
    } else if (rawGeom is String && rawGeom.isNotEmpty) {
      parsedPoints = CoordinateGuard.decodeEncodedPolyline(rawGeom);
    }

    if (parsedPoints.length < 2) return null;

    final connectedPoints = <LatLng>[
      origin,
      ...parsedPoints,
      destination,
    ];

    final parsedSteps = <RouteManeuverStep>[];
    final legs = primary['legs'];
    if (legs is List && legs.isNotEmpty) {
      final firstLeg = legs.first;
      if (firstLeg is Map<String, dynamic>) {
        final rawSteps = firstLeg['steps'];
        if (rawSteps is List) {
          for (final rawStep in rawSteps) {
            if (rawStep is Map<String, dynamic>) {
              final step = _parseStep(rawStep, destinationLabel);
              if (step != null) parsedSteps.add(step);
            }
          }
        }
      }
    }

    final resolvedDist = dist ??
        fallbackDistance ??
        Geolocator.distanceBetween(
          origin.latitude,
          origin.longitude,
          destination.latitude,
          destination.longitude,
        );

    final effectiveSteps = parsedSteps.isNotEmpty
        ? parsedSteps
        : <RouteManeuverStep>[
            RouteManeuverStep(
              maneuverType: 'depart',
              modifier: 'straight',
              streetName: '',
              instruction: 'Follow highlighted route to $destinationLabel',
              distanceMeters: resolvedDist,
              location: origin,
            ),
            RouteManeuverStep(
              maneuverType: 'arrive',
              modifier: '',
              streetName: '',
              instruction: 'Arrive at $destinationLabel',
              distanceMeters: 0,
              location: destination,
            ),
          ];

    return OpenRouteResult(
      origin: origin,
      destination: destination,
      points: connectedPoints,
      distanceMeters: resolvedDist,
      durationSeconds: dur,
      steps: effectiveSteps,
      isRoadSnapped: true,
      mode: mode,
      providerLabel: providerLabel,
    );
  }

  static RouteManeuverStep? _parseStep(
    Map<String, dynamic> step,
    String destinationLabel,
  ) {
    final maneuver = step['maneuver'] is Map<String, dynamic>
        ? step['maneuver'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final type = (maneuver['type'] as String?)?.trim().toLowerCase() ?? '';
    final modifier =
        (maneuver['modifier'] as String?)?.trim().toLowerCase() ?? '';
    final streetName = (step['name'] as String?)?.trim() ?? '';
    final stepDist = CoordinateGuard.tryParseDouble(step['distance']) ?? 0.0;
    final stepDur = CoordinateGuard.tryParseDouble(step['duration']) ?? 0.0;

    LatLng? loc;
    final rawLoc = maneuver['location'];
    if (rawLoc is List && rawLoc.length >= 2) {
      loc = CoordinateGuard.fromDynamic(lat: rawLoc[1], lng: rawLoc[0]);
    }

    final onto = streetName.isNotEmpty ? ' onto $streetName' : '';
    final String instruction;
    switch (type) {
      case 'depart':
        instruction = streetName.isNotEmpty
            ? 'Head ${_formatModifier(modifier)} on $streetName'
            : 'Start toward $destinationLabel';
        break;
      case 'arrive':
        instruction = 'Arrive at $destinationLabel';
        break;
      case 'turn':
        instruction = 'Turn ${_formatModifier(modifier)}$onto';
        break;
      case 'new name':
      case 'continue':
        instruction = streetName.isNotEmpty
            ? 'Continue on $streetName'
            : 'Continue straight';
        break;
      case 'roundabout':
      case 'rotary':
        final exit = (maneuver['exit'] as num?)?.toInt();
        instruction = exit != null
            ? 'Take exit $exit at the roundabout$onto'
            : 'Enter roundabout$onto';
        break;
      case 'fork':
        instruction = 'Keep ${_formatModifier(modifier)} at the fork$onto';
        break;
      case 'merge':
        instruction = 'Merge ${_formatModifier(modifier)}$onto';
        break;
      case 'end of road':
        instruction = 'Turn ${_formatModifier(modifier)} at end of road$onto';
        break;
      case 'on ramp':
      case 'off ramp':
        instruction = 'Take the ramp ${_formatModifier(modifier)}$onto';
        break;
      default:
        instruction = streetName.isNotEmpty
            ? 'Continue on $streetName'
            : (modifier.isNotEmpty
                ? 'Go ${_formatModifier(modifier)}'
                : 'Continue ahead');
    }

    return RouteManeuverStep(
      maneuverType: type.isNotEmpty ? type : 'continue',
      modifier: modifier,
      streetName: streetName,
      instruction: instruction.trim(),
      distanceMeters: stepDist,
      durationSeconds: stepDur,
      location: loc,
    );
  }

  static String _formatModifier(String raw) {
    final cleaned = raw.replaceAll('_', ' ').trim();
    return cleaned.isEmpty ? 'straight' : cleaned;
  }

  /// Reverse-geocodes coordinates to a human-readable address via Nominatim (OSM).
  static Future<String?> reverseGeocode(
    LatLng point, {
    http.Client? client,
  }) async {
    if (!CoordinateGuard.isValidLatLng(point)) return null;

    final uri = Uri.parse(
      'https://nominatim.openstreetmap.org/reverse'
      '?format=jsonv2&lat=${point.latitude}&lon=${point.longitude}&zoom=18&addressdetails=1',
    );
    final httpClient = client ?? http.Client();
    final shouldCloseClient = client == null;

    try {
      final res = await httpClient
          .get(uri, headers: _requestHeaders)
          .timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return null;
      final data = jsonDecode(res.body);
      if (data is Map<String, dynamic>) {
        final displayName = (data['display_name'] as String?)?.trim();
        if (displayName != null && displayName.isNotEmpty) {
          return displayName;
        }
      }
      return null;
    } catch (_) {
      return null;
    } finally {
      if (shouldCloseClient) {
        httpClient.close();
      }
    }
  }

  /// Builds a 100% open-source OpenStreetMap Directions URL fallback.
  static Uri buildOpenStreetMapDirectionsUri({
    required double destLat,
    required double destLng,
    double? originLat,
    double? originLng,
    RouteTravelMode mode = RouteTravelMode.driving,
  }) {
    if (CoordinateGuard.isValidPair(originLat, originLng)) {
      return Uri.parse(
        'https://www.openstreetmap.org/directions'
        '?engine=${mode.osmWebEngine}'
        '&route=${originLat!.toStringAsFixed(6)}%2C${originLng!.toStringAsFixed(6)}'
        '%3B${destLat.toStringAsFixed(6)}%2C${destLng.toStringAsFixed(6)}',
      );
    }
    return Uri.parse(
      'https://www.openstreetmap.org/directions'
      '?engine=${mode.osmWebEngine}'
      '&to=${destLat.toStringAsFixed(6)}%2C${destLng.toStringAsFixed(6)}',
    );
  }

  /// Deep-links into the device's installed navigation app using open standards:
  /// - Android: `geo:{lat},{lng}?q={lat},{lng}({label})`
  /// - iOS/macOS: `maps://?daddr={lat},{lng}&q={label}`
  /// - Universal Fallback: `https://www.openstreetmap.org/directions?...`
  static Future<ExternalNavLaunchResult> launchExternalNavigation({
    required double destLat,
    required double destLng,
    required String label,
    double? originLat,
    double? originLng,
    RouteTravelMode mode = RouteTravelMode.driving,
  }) async {
    final encodedLabel = Uri.encodeComponent(
      label.trim().isNotEmpty ? label.trim() : 'Store',
    );
    final osmFallback = buildOpenStreetMapDirectionsUri(
      destLat: destLat,
      destLng: destLng,
      originLat: originLat,
      originLng: originLng,
      mode: mode,
    );

    final candidates = <Uri>[];
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      candidates.add(
        Uri.parse(
          'geo:${destLat.toStringAsFixed(6)},${destLng.toStringAsFixed(6)}'
          '?q=${destLat.toStringAsFixed(6)},${destLng.toStringAsFixed(6)}($encodedLabel)',
        ),
      );
    } else if (!kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.iOS ||
            defaultTargetPlatform == TargetPlatform.macOS)) {
      candidates.add(
        Uri.parse(
          'maps://?daddr=${destLat.toStringAsFixed(6)},${destLng.toStringAsFixed(6)}'
          '&q=$encodedLabel',
        ),
      );
    }
    candidates.add(osmFallback);

    for (final uri in candidates) {
      try {
        if (await canLaunchUrl(uri)) {
          final opened = await launchUrl(
            uri,
            mode: LaunchMode.externalApplication,
          );
          if (opened) {
            return ExternalNavLaunchResult(
              launched: true,
              fallbackUri: osmFallback,
            );
          }
        }
      } catch (_) {
        // Try next candidate
      }
    }

    return ExternalNavLaunchResult(
      launched: false,
      fallbackUri: osmFallback,
    );
  }
}
