import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart' hide Path;
import 'package:marketfind/services/open_route_service.dart';

void main() {
  group('CoordinateGuard', () {
    test('rejects null, NaN, infinity, out-of-range, and (0,0)', () {
      expect(CoordinateGuard.isValidPair(null, 124.29), isFalse);
      expect(CoordinateGuard.isValidPair(double.nan, 124.29), isFalse);
      expect(CoordinateGuard.isValidPair(double.infinity, 124.29), isFalse);
      expect(CoordinateGuard.isValidPair(95.0, 124.29), isFalse);
      expect(CoordinateGuard.isValidPair(8.0, 181.0), isFalse);
      expect(CoordinateGuard.isValidPair(0.0, 0.0), isFalse);
      expect(CoordinateGuard.isValidPair(7.9975, 124.2591), isTrue);
    });

    test('parses string coordinates safely and rejects invalid strings', () {
      final valid = CoordinateGuard.fromDynamic(
        lat: ' 7.9975 ',
        lng: '124.2591',
      );
      expect(valid, isNotNull);
      expect(valid!.latitude, closeTo(7.9975, 1e-6));
      expect(valid.longitude, closeTo(124.2591, 1e-6));

      expect(
        CoordinateGuard.fromDynamic(lat: 'not-a-number', lng: 124.2591),
        isNull,
      );
    });

    test('converts GeoJSON [lng, lat] pairs to LatLng(lat, lng) accurately', () {
      final pts = CoordinateGuard.parseGeoJsonCoordinates([
        [124.2591, 7.9975],
        [124.2750, 8.0010],
        ['bad', 8.0],
        [0, 0],
      ]);
      expect(pts.length, 2);
      expect(pts.first.latitude, closeTo(7.9975, 1e-6));
      expect(pts.first.longitude, closeTo(124.2591, 1e-6));
      expect(pts.last.latitude, closeTo(8.0010, 1e-6));
      expect(pts.last.longitude, closeTo(124.2750, 1e-6));
    });
  });

  group('OpenRouteService', () {
    test('parses full OSRM GeoJSON route with turn-by-turn steps and ETA', () {
      final mockResponse = jsonEncode({
        'code': 'Ok',
        'routes': [
          {
            'distance': 1850.5,
            'duration': 240.0,
            'geometry': {
              'type': 'LineString',
              'coordinates': [
                [124.2591, 7.9975],
                [124.2650, 7.9990],
                [124.2750, 8.0010],
              ],
            },
            'legs': [
              {
                'steps': [
                  {
                    'distance': 500.0,
                    'duration': 60.0,
                    'name': 'MSU Main Road',
                    'maneuver': {
                      'type': 'depart',
                      'modifier': 'east',
                      'location': [124.2591, 7.9975],
                    },
                  },
                  {
                    'distance': 1350.5,
                    'duration': 180.0,
                    'name': 'Amai Pakpak Ave',
                    'maneuver': {
                      'type': 'turn',
                      'modifier': 'right',
                      'location': [124.2650, 7.9990],
                    },
                  },
                  {
                    'distance': 0.0,
                    'duration': 0.0,
                    'name': '',
                    'maneuver': {
                      'type': 'arrive',
                      'location': [124.2750, 8.0010],
                    },
                  },
                ],
              },
            ],
          },
        ],
      });

      const origin = LatLng(7.9974, 124.2590);
      const destination = LatLng(8.0011, 124.2751);

      final result = OpenRouteService.parseOsrmResponse(
        responseBody: mockResponse,
        origin: origin,
        destination: destination,
        mode: RouteTravelMode.driving,
        destinationLabel: 'Marawi Fresh Mart',
        providerLabel: 'OSRM (GeoJSON)',
      );

      expect(result, isNotNull);
      expect(result!.isRoadSnapped, isTrue);
      // origin + 3 road points + destination
      expect(result.points.length, 5);
      expect(result.points.first, origin);
      expect(result.points.last, destination);
      expect(result.points[1].latitude, closeTo(7.9975, 1e-6));
      expect(result.points[1].longitude, closeTo(124.2591, 1e-6));
      expect(result.formattedDistance, '1.85 km');
      expect(result.formattedEta, '4 min drive');
      expect(result.steps.length, 3);
      expect(result.steps[0].instruction, 'Head east on MSU Main Road');
      expect(result.steps[1].instruction, 'Turn right onto Amai Pakpak Ave');
      expect(result.steps[2].instruction, 'Arrive at Marawi Fresh Mart');
    });

    test('builds open-source OpenStreetMap directions fallback URI', () {
      final uri = OpenRouteService.buildOpenStreetMapDirectionsUri(
        originLat: 7.9975,
        originLng: 124.2591,
        destLat: 8.0010,
        destLng: 124.2750,
        mode: RouteTravelMode.walking,
      );

      expect(uri.host, 'www.openstreetmap.org');
      expect(uri.path, '/directions');
      expect(uri.queryParameters['engine'], 'fossgis_osrm_foot');
      expect(uri.queryParameters['route'], '7.997500,124.259100;8.001000,124.275000');
    });
  });
}
