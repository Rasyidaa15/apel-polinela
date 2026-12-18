import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/log_aktivitas_model.dart';

class LogService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _logCol =>
      _firestore.collection('log_aktivitas');

  /// Record admin data alteration to audit log
  Future<void> logAction({
    required String adminId,
    required String aksi,
    required String targetUser,
    required String keterangan,
  }) async {
    try {
      await _logCol.add({
        'admin_id': adminId,
        'aksi': aksi,
        'target_user': targetUser,
        'keterangan': keterangan,
        'created_at': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      // Do not block primary operations if audit log write fails
    }
  }

  /// Stream recent activity logs for admin dashboard
  Stream<List<LogAktivitasModel>> streamRecentLogs({int limit = 50}) {
    return _logCol
        .orderBy('created_at', descending: true)
        .limit(limit)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) => LogAktivitasModel.fromFirestore(doc)).toList();
    });
  }
}
