import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_face_liveness/flutter_face_liveness.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Snapshot of local encrypted face embeddings stored by [FaceIdentityService].
class FaceLocalGallerySnapshot {
  final List<String> registeredFaceIds;
  final int totalEmbeddingCount;
  final String? error;

  const FaceLocalGallerySnapshot({
    required this.registeredFaceIds,
    required this.totalEmbeddingCount,
    this.error,
  });

  bool containsFaceId(String? faceId) =>
      faceId != null && faceId.isNotEmpty && registeredFaceIds.contains(faceId);
}

/// Helper to safely inspect and reconcile [FaceIdentityService] outside
/// [FlutterFaceLiveness] camera sessions without leaking TFLite interpreters.
class FaceIdentityHelper {
  FaceIdentityHelper._();

  static const String _kFaceOwnersPrefsKey = 'apel_local_face_owners_v1';

  static Future<FaceLocalGallerySnapshot> inspectLocalGallery() async {
    final service = FaceIdentityService();
    try {
      await service.initialize();
      return FaceLocalGallerySnapshot(
        registeredFaceIds: List<String>.from(service.registeredFaceIds),
        totalEmbeddingCount: service.totalEmbeddingCount,
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[FACE] FaceIdentityHelper.inspectLocalGallery error: $e');
      }
      return FaceLocalGallerySnapshot(
        registeredFaceIds: const [],
        totalEmbeddingCount: 0,
        error: e.toString(),
      );
    } finally {
      service.dispose();
    }
  }

  /// Reconcile local face storage before starting face registration.
  ///
  /// When Firestore shows the user has no `face_id`:
  /// - If [enforceUniqueFacePerDevice] is `true`, removes any stale local face
  ///   owned exclusively by [uid] so an admin-reset lecturer can re-register
  ///   without hitting a self-duplicate, while preserving other accounts' faces.
  /// - If [enforceUniqueFacePerDevice] is `false`, keeps local embeddings intact
  ///   so other test accounts sharing this device (or the same faceId) are not broken,
  ///   and relies on `FaceIdMode.auto` during registration.
  static Future<FaceLocalGallerySnapshot> reconcileBeforeRegister({
    required String uid,
    required String? firestoreFaceId,
    required bool enforceUniqueFacePerDevice,
  }) async {
    final service = FaceIdentityService();
    try {
      await service.initialize();

      if ((firestoreFaceId == null || firestoreFaceId.isEmpty) &&
          enforceUniqueFacePerDevice) {
        final ownersMap = await _loadOwnersMap();
        final toRemove = <String>[];
        for (final faceId in service.registeredFaceIds) {
          final owners = ownersMap[faceId] ?? const <String>[];
          if (owners.contains(uid) && owners.every((o) => o == uid)) {
            toRemove.add(faceId);
          }
        }
        for (final faceId in toRemove) {
          await service.removeFace(faceId);
          ownersMap.remove(faceId);
          if (kDebugMode) {
            debugPrint(
              '[FACE] Reconcile: removed stale local faceId=$faceId for reset uid=$uid',
            );
          }
        }
        if (toRemove.isNotEmpty) {
          await _saveOwnersMap(ownersMap);
        }
      }

      return FaceLocalGallerySnapshot(
        registeredFaceIds: List<String>.from(service.registeredFaceIds),
        totalEmbeddingCount: service.totalEmbeddingCount,
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[FACE] FaceIdentityHelper.reconcileBeforeRegister error: $e');
      }
      return FaceLocalGallerySnapshot(
        registeredFaceIds: const [],
        totalEmbeddingCount: 0,
        error: e.toString(),
      );
    } finally {
      service.dispose();
    }
  }

  /// Record that [uid] is associated with [faceId] on this device.
  static Future<void> recordFaceOwner({
    required String faceId,
    required String uid,
  }) async {
    try {
      final ownersMap = await _loadOwnersMap();
      final list = List<String>.from(ownersMap[faceId] ?? const <String>[]);
      if (!list.contains(uid)) {
        list.add(uid);
        ownersMap[faceId] = list;
        await _saveOwnersMap(ownersMap);
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[FACE] recordFaceOwner error: $e');
      }
    }
  }

  /// Returns list of UIDs that previously registered [faceId] on this device.
  static Future<List<String>> getOwnersForFace(String faceId) async {
    try {
      final ownersMap = await _loadOwnersMap();
      return List<String>.from(ownersMap[faceId] ?? const <String>[]);
    } catch (_) {
      return const [];
    }
  }

  static Future<Map<String, List<String>>> _loadOwnersMap() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_kFaceOwnersPrefsKey);
    if (raw == null || raw.isEmpty) return {};
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    return decoded.map(
      (k, v) => MapEntry(
        k,
        (v as List).map((e) => e.toString()).toList(),
      ),
    );
  }

  static Future<void> _saveOwnersMap(Map<String, List<String>> map) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kFaceOwnersPrefsKey, jsonEncode(map));
  }
}
