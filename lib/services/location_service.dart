import 'package:geolocator/geolocator.dart';
import '../core/constants/app_constants.dart';

class UserCoordinates {
  final double latitude;
  final double longitude;
  final String label;
  final bool isFallback;

  const UserCoordinates({
    required this.latitude,
    required this.longitude,
    required this.label,
    this.isFallback = false,
  });

  UserCoordinates copyWith({
    double? latitude,
    double? longitude,
    String? label,
    bool? isFallback,
  }) {
    return UserCoordinates(
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      label: label ?? this.label,
      isFallback: isFallback ?? this.isFallback,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is UserCoordinates &&
        other.latitude == latitude &&
        other.longitude == longitude &&
        other.label == label &&
        other.isFallback == isFallback;
  }

  @override
  int get hashCode => Object.hash(latitude, longitude, label, isFallback);
}

class LocationService {
  UserCoordinates _defaultCoords({bool isManualFallback = false}) {
    final suffix = isManualFallback ? ' (Manual)' : '';
    return UserCoordinates(
      latitude: AppConstants.defaultLatitude,
      longitude: AppConstants.defaultLongitude,
      label: '${AppConstants.defaultLocationName}$suffix',
      isFallback: true,
    );
  }

  Future<UserCoordinates> resolveUserLocation() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return _defaultCoords();
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return _defaultCoords(isManualFallback: true);
      }

      try {
        final pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 8),
          ),
        );

        return UserCoordinates(
          latitude: pos.latitude,
          longitude: pos.longitude,
          label: 'Current GPS Location',
          isFallback: false,
        );
      } catch (_) {
        final lastKnown = await Geolocator.getLastKnownPosition();
        if (lastKnown != null) {
          return UserCoordinates(
            latitude: lastKnown.latitude,
            longitude: lastKnown.longitude,
            label: 'Recent GPS Location',
            isFallback: false,
          );
        }
        return _defaultCoords();
      }
    } catch (_) {
      return _defaultCoords();
    }
  }
}
