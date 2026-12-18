import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/apel_sesi_model.dart';

class SesiService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _sesiCol =>
      _firestore.collection('apel_sesi');

  /// Stream today's apel session (if any)
  /// Looks for session where tanggal matches today's midnight to 23:59:59
  Stream<ApelSesiModel?> streamTodaySession() {
    final now = DateTime.now();
    final startOfDay = DateTime(now.year, now.month, now.day, 0, 0, 0);
    final endOfDay = DateTime(now.year, now.month, now.day, 23, 59, 59);

    return _sesiCol
        .where('tanggal', isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay))
        .where('tanggal', isLessThanOrEqualTo: Timestamp.fromDate(endOfDay))
        .orderBy('tanggal', descending: false)
        .limit(1)
        .snapshots()
        .map((snapshot) {
      if (snapshot.docs.isEmpty) return null;
      return ApelSesiModel.fromFirestore(snapshot.docs.first);
    });
  }

  /// Get today's apel session once
  Future<ApelSesiModel?> getTodaySession() async {
    final now = DateTime.now();
    final startOfDay = DateTime(now.year, now.month, now.day, 0, 0, 0);
    final endOfDay = DateTime(now.year, now.month, now.day, 23, 59, 59);

    final snapshot = await _sesiCol
        .where('tanggal', isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay))
        .where('tanggal', isLessThanOrEqualTo: Timestamp.fromDate(endOfDay))
        .orderBy('tanggal', descending: false)
        .limit(1)
        .get();

    if (snapshot.docs.isEmpty) return null;
    return ApelSesiModel.fromFirestore(snapshot.docs.first);
  }

  /// Get session by document ID
  Future<ApelSesiModel?> getSessionById(String id) async {
    final doc = await _sesiCol.doc(id).get();
    if (!doc.exists) return null;
    return ApelSesiModel.fromFirestore(doc);
  }

  /// Stream all sessions ordered by date descending
  Stream<List<ApelSesiModel>> streamAllSessions() {
    return _sesiCol
        .orderBy('tanggal', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) => ApelSesiModel.fromFirestore(doc)).toList();
    });
  }

  /// Fetch all sessions for a specific month and year
  Future<List<ApelSesiModel>> getSessionsByMonth(int year, int month) async {
    final startOfMonth = DateTime(year, month, 1, 0, 0, 0);
    final nextMonth = month == 12 ? DateTime(year + 1, 1, 1) : DateTime(year, month + 1, 1);
    final endOfMonth = nextMonth.subtract(const Duration(seconds: 1));

    final snapshot = await _sesiCol
        .where('tanggal', isGreaterThanOrEqualTo: Timestamp.fromDate(startOfMonth))
        .where('tanggal', isLessThanOrEqualTo: Timestamp.fromDate(endOfMonth))
        .orderBy('tanggal', descending: false)
        .get();

    return snapshot.docs.map((doc) => ApelSesiModel.fromFirestore(doc)).toList();
  }

  /// Fetch all sessions for a full calendar year
  Future<List<ApelSesiModel>> getSessionsByYear(int year) async {
    final startOfYear = DateTime(year, 1, 1, 0, 0, 0);
    final endOfYear = DateTime(year, 12, 31, 23, 59, 59);

    final snapshot = await _sesiCol
        .where('tanggal', isGreaterThanOrEqualTo: Timestamp.fromDate(startOfYear))
        .where('tanggal', isLessThanOrEqualTo: Timestamp.fromDate(endOfYear))
        .orderBy('tanggal', descending: false)
        .get();

    return snapshot.docs.map((doc) => ApelSesiModel.fromFirestore(doc)).toList();
  }

  /// Admin: Create a new apel session
  Future<String> createSession(ApelSesiModel session) async {
    final docRef = await _sesiCol.add(session.toMap());
    return docRef.id;
  }

  /// Admin: Update an existing apel session
  Future<void> updateSession(ApelSesiModel session) async {
    await _sesiCol.doc(session.id).update(session.toMap());
  }

  /// Admin: Delete a session
  Future<void> deleteSession(String sessionId) async {
    await _sesiCol.doc(sessionId).delete();
  }
}
