import 'package:geolocator/geolocator.dart';

enum LocationCheckResultStatus {
  serviceDisabled,
  permissionDenied,
  permissionDeniedForever,
  mockDetected,
  success,
}

class LocationCheckResult {
  final LocationCheckResultStatus status;
  final Position? position;
  final String? errorMessage;

  LocationCheckResult({
    required this.status,
    this.position,
    this.errorMessage,
  });

  bool get isSuccess => status == LocationCheckResultStatus.success && position != null;
}

class LocationService {
  /// Check if location service is enabled
  Future<bool> isLocationServiceEnabled() async {
    return await Geolocator.isLocationServiceEnabled();
  }

  /// Check and request permission
  Future<LocationPermission> checkAndRequestPermission() async {
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    return permission;
  }

  /// Open Android location / GPS settings
  Future<bool> openLocationSettings() async {
    return await Geolocator.openLocationSettings();
  }

  /// Open application app settings
  Future<bool> openAppSettings() async {
    return await Geolocator.openAppSettings();
  }

  /// Comprehensive check: GPS service, permission, mock location, and current position
  Future<LocationCheckResult> getCurrentPositionSafely() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return LocationCheckResult(
        status: LocationCheckResultStatus.serviceDisabled,
        errorMessage: 'Layanan lokasi (GPS) pada perangkat Anda belum aktif.',
      );
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        return LocationCheckResult(
          status: LocationCheckResultStatus.permissionDenied,
          errorMessage: 'Izin akses lokasi ditolak. Izin diperlukan untuk validasi apel.',
        );
      }
    }

    if (permission == LocationPermission.deniedForever) {
      return LocationCheckResult(
        status: LocationCheckResultStatus.permissionDeniedForever,
        errorMessage: 'Izin akses lokasi ditolak secara permanen. Buka pengaturan aplikasi untuk mengizinkan.',
      );
    }

    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );

      // Check mock location (Fake GPS)
      if (position.isMocked) {
        return LocationCheckResult(
          status: LocationCheckResultStatus.mockDetected,
          errorMessage: 'Terdeteksi penggunaan Lokasi Palsu (Mock Location/Fake GPS). Mohon matikan aplikasi pemalsu lokasi.',
        );
      }

      return LocationCheckResult(
        status: LocationCheckResultStatus.success,
        position: position,
      );
    } catch (e) {
      return LocationCheckResult(
        status: LocationCheckResultStatus.serviceDisabled,
        errorMessage: 'Gagal mendapatkan koordinat GPS: ${e.toString()}',
      );
    }
  }
}
