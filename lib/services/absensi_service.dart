import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/constants/app_constants.dart';
import '../models/absensi_model.dart';

class AbsensiService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _absensiCol =>
      _firestore.collection('absensi');

  /// Helper to generate document ID ensuring single attendance per session per lecturer
  static String makeDocId(String sesiId, String userId) => '${sesiId}_$userId';

  /// Stream today's attendance document for a specific lecturer on a session.
  /// Uses a scoped query instead of doc().snapshots() so non-existent docs
  /// do not trigger a null-resource permission error under firestore.rules.
  Stream<AbsensiModel?> streamUserSessionAbsensi(String sesiId, String userId) {
    return _absensiCol
        .where('user_id', isEqualTo: userId)
        .where('sesi_id', isEqualTo: sesiId)
        .limit(1)
        .snapshots()
        .map((snapshot) {
      if (snapshot.docs.isEmpty) return null;
      return AbsensiModel.fromFirestore(snapshot.docs.first);
    });
  }

  /// Get attendance document for a specific session and user
  Future<AbsensiModel?> getUserSessionAbsensi(String sesiId, String userId) async {
    final snapshot = await _absensiCol
        .where('user_id', isEqualTo: userId)
        .where('sesi_id', isEqualTo: sesiId)
        .limit(1)
        .get();
    if (snapshot.docs.isEmpty) return null;
    return AbsensiModel.fromFirestore(snapshot.docs.first);
  }

  /// Record lecturer attendance using face recognition
  /// Crucial: uses FieldValue.serverTimestamp() for waktu_absen (never phone clock)
  Future<void> submitFaceAttendance({
    required String sesiId,
    required String userId,
    required Timestamp sessionDate,
    required double latitude,
    required double longitude,
    required double jarakMeter,
    required double? faceMatchScore,
    required String deviceId,
  }) async {
    final docId = makeDocId(sesiId, userId);

    // Ensure document does not already exist before writing (query avoids null-resource rule error)
    final existing = await _absensiCol
        .where('user_id', isEqualTo: userId)
        .where('sesi_id', isEqualTo: sesiId)
        .limit(1)
        .get();
    if (existing.docs.isNotEmpty) {
      throw Exception('Anda sudah melakukan absensi untuk sesi apel ini.');
    }

    final data = {
      'user_id': userId,
      'sesi_id': sesiId,
      'tanggal': sessionDate,
      'waktu_absen': FieldValue.serverTimestamp(),
      'latitude': latitude,
      'longitude': longitude,
      'jarak_meter': jarakMeter,
      'face_match_score': faceMatchScore,
      'device_id': deviceId,
      'metode': AppConstants.metodeWajah,
      'alasan_manual': null,
      'dicatat_oleh': null,
    };

    await _absensiCol.doc(docId).set(data);
  }

  /// Admin action: Record manual attendance for a lecturer
  Future<void> submitManualAttendance({
    required String sesiId,
    required String userId,
    required Timestamp sessionDate,
    required String adminUid,
    required String alasanManual,
    Timestamp? waktuAbsen,
  }) async {
    final docId = makeDocId(sesiId, userId);

    // Admin tidak boleh menimpa absensi yang sudah ada (rules melarang update).
    final existing = await _absensiCol
        .where('user_id', isEqualTo: userId)
        .where('sesi_id', isEqualTo: sesiId)
        .limit(1)
        .get();
    if (existing.docs.isNotEmpty) {
      throw Exception('Dosen ini sudah memiliki catatan absensi pada sesi tersebut.');
    }

    final data = {
      'user_id': userId,
      'sesi_id': sesiId,
      'tanggal': sessionDate,
      // Jika admin menentukan waktu (mis. tepat waktu), pakai itu.
      // Jika tidak, pakai waktu server.
      'waktu_absen': waktuAbsen ?? FieldValue.serverTimestamp(),
      'latitude': 0.0,
      'longitude': 0.0,
      'jarak_meter': 0.0,
      'face_match_score': null,
      'device_id': 'manual_admin',
      'metode': AppConstants.metodeManual,
      'alasan_manual': alasanManual,
      'dicatat_oleh': adminUid,
    };

    await _absensiCol.doc(docId).set(data);
  }

  /// Stream all attendances for a specific session (used by admin monitoring)
  Stream<List<AbsensiModel>> streamSessionAttendances(String sesiId) {
    return _absensiCol
        .where('sesi_id', isEqualTo: sesiId)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) => AbsensiModel.fromFirestore(doc)).toList();
    });
  }

  /// Fetch all attendances for a specific user across a date range
  Future<List<AbsensiModel>> getUserAttendancesInRange({
    required String userId,
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    final snapshot = await _absensiCol
        .where('user_id', isEqualTo: userId)
        .where('tanggal', isGreaterThanOrEqualTo: Timestamp.fromDate(startDate))
        .where('tanggal', isLessThanOrEqualTo: Timestamp.fromDate(endDate))
        .orderBy('tanggal', descending: true)
        .get();

    return snapshot.docs.map((doc) => AbsensiModel.fromFirestore(doc)).toList();
  }

  /// Fetch all attendances for all users across a date range (for admin recap)
  Future<List<AbsensiModel>> getAllAttendancesInRange({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    final snapshot = await _absensiCol
        .where('tanggal', isGreaterThanOrEqualTo: Timestamp.fromDate(startDate))
        .where('tanggal', isLessThanOrEqualTo: Timestamp.fromDate(endDate))
        .orderBy('tanggal', descending: true)
        .get();

    return snapshot.docs.map((doc) => AbsensiModel.fromFirestore(doc)).toList();
  }
}
