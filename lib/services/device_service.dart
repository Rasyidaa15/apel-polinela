import 'dart:io';
import 'dart:math' as math;

import 'package:device_info_plus/device_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

class DeviceService {
  static const String _kDeviceIdPrefsKey = 'apel_device_unique_id_v1';
  static String? _cachedDeviceId;

  final DeviceInfoPlugin _deviceInfo = DeviceInfoPlugin();

  /// Retrieve a per-installation unique device identifier stored in local preferences.
  ///
  /// Unlike `androidInfo.id` (which is firmware `Build.ID` and shared across identical
  /// OS builds), this ID uniquely distinguishes physical phones and app installations.
  Future<String> getDeviceId() async {
    if (_cachedDeviceId != null && _cachedDeviceId!.isNotEmpty) {
      return _cachedDeviceId!;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final existing = prefs.getString(_kDeviceIdPrefsKey);
      if (existing != null && existing.isNotEmpty) {
        _cachedDeviceId = existing;
        return existing;
      }

      final generated = _generateInstallationDeviceId();
      await prefs.setString(_kDeviceIdPrefsKey, generated);
      _cachedDeviceId = generated;
      return generated;
    } catch (_) {
      return 'fallback_device_id_${DateTime.now().millisecondsSinceEpoch}';
    }
  }

  /// Legacy hardware/build identifier used by older accounts before migration.
  ///
  /// Note: On Android, `androidInfo.id` is `Build.ID` (firmware identifier), NOT
  /// guaranteed unique per device. Retained solely for backward-compatible verification
  /// of existing Firestore `users/{uid}.device_id` records.
  Future<String?> getLegacyDeviceId() async {
    try {
      if (Platform.isAndroid) {
        final androidInfo = await _deviceInfo.androidInfo;
        return androidInfo.id.isNotEmpty ? androidInfo.id : null;
      } else if (Platform.isIOS) {
        final iosInfo = await _deviceInfo.iosInfo;
        return iosInfo.identifierForVendor;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Checks whether [registeredDeviceId] matches either the current installation ID
  /// or the legacy `Build.ID` / `identifierForVendor` stored by older accounts.
  Future<bool> matchesRegisteredDevice(String? registeredDeviceId) async {
    if (registeredDeviceId == null || registeredDeviceId.isEmpty) {
      return true;
    }
    final currentId = await getDeviceId();
    if (registeredDeviceId == currentId) {
      return true;
    }
    final legacyId = await getLegacyDeviceId();
    if (legacyId != null && legacyId.isNotEmpty && registeredDeviceId == legacyId) {
      return true;
    }
    return false;
  }

  /// Retrieve human-friendly device name (e.g., "Samsung Galaxy S23" or "Xiaomi Redmi Note 10")
  Future<String> getDeviceModel() async {
    try {
      if (Platform.isAndroid) {
        final androidInfo = await _deviceInfo.androidInfo;
        return '${androidInfo.manufacturer} ${androidInfo.model}';
      } else if (Platform.isIOS) {
        final iosInfo = await _deviceInfo.iosInfo;
        return iosInfo.utsname.machine;
      }
      return 'Perangkat Tidak Dikenal';
    } catch (_) {
      return 'Perangkat';
    }
  }

  static String _generateInstallationDeviceId() {
    final rand = math.Random.secure();
    final bytes = List<int>.generate(16, (_) => rand.nextInt(256));
    // Set UUID v4 version & variant bits
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    String hex(int b) => b.toRadixString(16).padLeft(2, '0');
    final h = bytes.map(hex).join();
    return 'DEV-${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
  }
}
