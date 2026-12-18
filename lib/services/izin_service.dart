import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import '../core/constants/app_constants.dart';
import '../models/izin_model.dart';

class IzinService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;

  CollectionReference<Map<String, dynamic>> get _izinCol =>
      _firestore.collection('izin');

  /// Upload leave attachment photo or document to Firebase Storage
  Future<String> uploadLampiran(File file, String userId) async {
    final originalName = file.path.split(Platform.pathSeparator).last;
    final fileName = '${DateTime.now().millisecondsSinceEpoch}_$originalName';
    final contentType = _resolveContentType(originalName);
    final ref = _storage.ref().child('izin_lampiran').child(userId).child(fileName);
    final uploadTask = await ref.putFile(
      file,
      SettableMetadata(contentType: contentType),
    );
    return await uploadTask.ref.getDownloadURL();
  }

  String _resolveContentType(String fileName) {
    final lower = fileName.toLowerCase();
    if (lower.endsWith('.pdf')) return 'application/pdf';
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.gif')) return 'image/gif';
    return 'image/jpeg';
  }

  /// Submit a new leave / permission request
  Future<String> submitIzin(IzinModel izin) async {
    final docRef = await _izinCol.add(izin.toMap());
    return docRef.id;
  }

  /// Stream leave requests submitted by a specific lecturer
  Stream<List<IzinModel>> streamUserIzin(String userId) {
    return _izinCol
        .where('user_id', isEqualTo: userId)
        .orderBy('created_at', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) => IzinModel.fromFirestore(doc)).toList();
    });
  }

  /// Stream all leave requests for admin (optionally filtered by status)
  Stream<List<IzinModel>> streamAllIzin({String? statusFilter}) {
    Query<Map<String, dynamic>> query = _izinCol.orderBy('created_at', descending: true);
    if (statusFilter != null && statusFilter.isNotEmpty) {
      query = _izinCol
          .where('status', isEqualTo: statusFilter)
          .orderBy('created_at', descending: true);
    }

    return query.snapshots().map((snapshot) {
      return snapshot.docs.map((doc) => IzinModel.fromFirestore(doc)).toList();
    });
  }

  /// Admin action: Approve or reject a leave request
  Future<void> updateIzinStatus({
    required String izinId,
    required String newStatus,
    required String adminUid,
    String? catatanAdmin,
  }) async {
    await _izinCol.doc(izinId).update({
      'status': newStatus,
      'diputuskan_oleh': adminUid,
      'catatan_admin': catatanAdmin,
      'diputuskan_at': FieldValue.serverTimestamp(),
    });
  }

  /// Get approved leave requests for a lecturer across a specific date or year
  Future<List<IzinModel>> getApprovedLeavesForUser(String userId) async {
    final snapshot = await _izinCol
        .where('user_id', isEqualTo: userId)
        .where('status', isEqualTo: AppConstants.izinDisetujui)
        .get();

    return snapshot.docs.map((doc) => IzinModel.fromFirestore(doc)).toList();
  }

  /// Get all approved leave requests for all lecturers (used for bulk alpha computation)
  Future<List<IzinModel>> getAllApprovedLeaves() async {
    final snapshot = await _izinCol
        .where('status', isEqualTo: AppConstants.izinDisetujui)
        .get();

    return snapshot.docs.map((doc) => IzinModel.fromFirestore(doc)).toList();
  }
}
