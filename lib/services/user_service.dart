import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/constants/app_constants.dart';
import '../models/user_model.dart';

class UserService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _usersCol =>
      _firestore.collection('users');

  /// Create new user document on initial registration
  Future<void> createUser(UserModel user) async {
    await _usersCol.doc(user.uid).set(user.toMap());
  }

  /// Get user document by UID
  Future<UserModel?> getUser(String uid) async {
    final doc = await _usersCol.doc(uid).get();
    if (!doc.exists) return null;
    return UserModel.fromFirestore(doc);
  }

  /// Realtime stream of user document
  Stream<UserModel?> streamUser(String uid) {
    return _usersCol.doc(uid).snapshots().map((doc) {
      if (!doc.exists) return null;
      return UserModel.fromFirestore(doc);
    });
  }

  /// Record user's consent to biometric processing
  Future<void> saveBiometricConsent(String uid) async {
    await _usersCol.doc(uid).update({
      'consent_biometrik_at': FieldValue.serverTimestamp(),
    });
  }

  /// Save registered face template ID and binding device ID
  Future<void> saveFaceRegistration({
    required String uid,
    required String faceId,
    required String deviceId,
  }) async {
    await _usersCol.doc(uid).update({
      'face_id': faceId,
      'face_registered_at': FieldValue.serverTimestamp(),
      'device_id': deviceId,
    });
  }

  /// Admin action: Reset registered face ID
  Future<void> resetFace(String uid) async {
    await _usersCol.doc(uid).update({
      'face_id': FieldValue.delete(),
      'face_registered_at': FieldValue.delete(),
    });
  }

  /// Admin action: Reset registered device ID
  Future<void> resetDevice(String uid) async {
    await _usersCol.doc(uid).update({
      'device_id': FieldValue.delete(),
    });
  }

  /// Admin action: Reset both registered face ID and device ID in one update
  Future<void> resetFaceAndDevice(String uid) async {
    await _usersCol.doc(uid).update({
      'face_id': FieldValue.delete(),
      'face_registered_at': FieldValue.delete(),
      'device_id': FieldValue.delete(),
    });
  }

  /// Admin action: Update account status (e.g. "aktif" or "nonaktif")
  Future<void> updateAccountStatus(String uid, String status) async {
    await _usersCol.doc(uid).update({
      'status_akun': status,
    });
  }

  /// Stream list of all lecturers (dosen) for admin dashboard and monitoring
  Stream<List<UserModel>> streamAllDosen({String? filterJurusan}) {
    Query<Map<String, dynamic>> query =
        _usersCol.where('role', isEqualTo: AppConstants.roleDosen);

    if (filterJurusan != null && filterJurusan.isNotEmpty) {
      query = query.where('jurusan', isEqualTo: filterJurusan);
    }

    return query.snapshots().map((snapshot) {
      return snapshot.docs.map((doc) => UserModel.fromFirestore(doc)).toList();
    });
  }

  /// Fetch all lecturers once
  Future<List<UserModel>> getAllDosen({String? filterJurusan}) async {
    Query<Map<String, dynamic>> query =
        _usersCol.where('role', isEqualTo: AppConstants.roleDosen);

    if (filterJurusan != null && filterJurusan.isNotEmpty) {
      query = query.where('jurusan', isEqualTo: filterJurusan);
    }

    final snapshot = await query.get();
    return snapshot.docs.map((doc) => UserModel.fromFirestore(doc)).toList();
  }
}
