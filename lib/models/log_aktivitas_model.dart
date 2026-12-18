import 'package:cloud_firestore/cloud_firestore.dart';

class LogAktivitasModel {
  final String id;
  final String adminId;
  final String aksi;
  final String targetUser;
  final String keterangan;
  final Timestamp createdAt;

  const LogAktivitasModel({
    required this.id,
    required this.adminId,
    required this.aksi,
    required this.targetUser,
    required this.keterangan,
    required this.createdAt,
  });

  factory LogAktivitasModel.fromFirestore(DocumentSnapshot<Map<String, dynamic>> snapshot) {
    final data = snapshot.data() ?? {};
    return LogAktivitasModel(
      id: snapshot.id,
      adminId: data['admin_id'] as String? ?? '',
      aksi: data['aksi'] as String? ?? '',
      targetUser: data['target_user'] as String? ?? '',
      keterangan: data['keterangan'] as String? ?? '',
      createdAt: data['created_at'] as Timestamp? ?? Timestamp.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'admin_id': adminId,
      'aksi': aksi,
      'target_user': targetUser,
      'keterangan': keterangan,
      'created_at': createdAt,
    };
  }
}
