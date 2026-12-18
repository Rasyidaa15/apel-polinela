import 'dart:math' as math;
import 'package:geolocator/geolocator.dart';

class LocationUtils {
  LocationUtils._();

  /// Earth radius in meters
  static const double earthRadius = 6371000.0;

  /// Haversine formula to compute great-circle distance between two GPS coordinates in meters
  static double calculateDistanceMeters(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    final dLat = _degreesToRadians(lat2 - lat1);
    final dLon = _degreesToRadians(lon2 - lon1);

    final rLat1 = _degreesToRadians(lat1);
    final rLat2 = _degreesToRadians(lat2);

    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(rLat1) * math.cos(rLat2) * math.sin(dLon / 2) * math.sin(dLon / 2);

    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadius * c;
  }

  static double _degreesToRadians(double degrees) {
    return degrees * math.pi / 180.0;
  }

  /// Format distance into readable Indonesian string
  /// e.g. "45 meter" or "1.3 km"
  static String formatDistance(double meters) {
    if (meters < 1000) {
      return '${meters.toStringAsFixed(0)} meter';
    }
    final km = meters / 1000;
    return '${km.toStringAsFixed(1)} km';
  }

  /// Verify if user position is within session radius
  static bool isWithinRadius({
    required double userLat,
    required double userLng,
    required double sessionLat,
    required double sessionLng,
    required double radiusMeter,
  }) {
    final distance = calculateDistanceMeters(
      userLat,
      userLng,
      sessionLat,
      sessionLng,
    );
    return distance <= radiusMeter;
  }

  /// Check if mock location is active (Android developer options mock GPS)
  static bool isMockLocation(Position position) {
    return position.isMocked;
  }
}
