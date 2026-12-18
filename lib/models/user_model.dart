import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/constants/app_constants.dart';

class UserModel {
  final String uid;
  final String nama;
  final String nidnNip;
  final String email;
  final String role; // 'dosen' or 'admin'
  final String jurusan;
  final String statusAkun; // 'aktif' or 'nonaktif'
  final Timestamp? consentBiometrikAt;
  final String? faceId;
  final Timestamp? faceRegisteredAt;
  final String? deviceId;
  final Timestamp createdAt;

  const UserModel({
    required this.uid,
    required this.nama,
    required this.nidnNip,
    required this.email,
    required this.role,
    required this.jurusan,
    required this.statusAkun,
    this.consentBiometrikAt,
    this.faceId,
    this.faceRegisteredAt,
    this.deviceId,
    required this.createdAt,
  });

  bool get isAdmin => role == AppConstants.roleAdmin;
  bool get isDosen => role == AppConstants.roleDosen;
  bool get isActive => statusAkun == AppConstants.statusAktif;
  bool get isBiometricConsented => consentBiometrikAt != null;
  bool get isFaceRegistered => faceId != null && faceId!.isNotEmpty;
  bool get hasRegisteredDevice => deviceId != null && deviceId!.isNotEmpty;

  factory UserModel.fromFirestore(DocumentSnapshot<Map<String, dynamic>> snapshot) {
    final data = snapshot.data() ?? {};
    return UserModel(
      uid: snapshot.id,
      nama: data['nama'] as String? ?? '',
      nidnNip: data['nidn_nip'] as String? ?? '',
      email: data['email'] as String? ?? '',
      role: data['role'] as String? ?? AppConstants.roleDosen,
      jurusan: data['jurusan'] as String? ?? '',
      statusAkun: data['status_akun'] as String? ?? AppConstants.statusAktif,
      consentBiometrikAt: data['consent_biometrik_at'] as Timestamp?,
      faceId: data['face_id'] as String?,
      faceRegisteredAt: data['face_registered_at'] as Timestamp?,
      deviceId: data['device_id'] as String?,
      createdAt: data['created_at'] as Timestamp? ?? Timestamp.now(),
    );
  }

  factory UserModel.fromMap(Map<String, dynamic> data, String uid) {
    return UserModel(
      uid: uid,
      nama: data['nama'] as String? ?? '',
      nidnNip: data['nidn_nip'] as String? ?? '',
      email: data['email'] as String? ?? '',
      role: data['role'] as String? ?? AppConstants.roleDosen,
      jurusan: data['jurusan'] as String? ?? '',
      statusAkun: data['status_akun'] as String? ?? AppConstants.statusAktif,
      consentBiometrikAt: data['consent_biometrik_at'] as Timestamp?,
      faceId: data['face_id'] as String?,
      faceRegisteredAt: data['face_registered_at'] as Timestamp?,
      deviceId: data['device_id'] as String?,
      createdAt: data['created_at'] as Timestamp? ?? Timestamp.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'nama': nama,
      'nidn_nip': nidnNip,
      'email': email,
      'role': role,
      'jurusan': jurusan,
      'status_akun': statusAkun,
      'consent_biometrik_at': consentBiometrikAt,
      'face_id': faceId,
      'face_registered_at': faceRegisteredAt,
      'device_id': deviceId,
      'created_at': createdAt,
    };
  }

  UserModel copyWith({
    String? uid,
    String? nama,
    String? nidnNip,
    String? email,
    String? role,
    String? jurusan,
    String? statusAkun,
    Timestamp? consentBiometrikAt,
    String? faceId,
    Timestamp? faceRegisteredAt,
    String? deviceId,
    Timestamp? createdAt,
  }) {
    return UserModel(
      uid: uid ?? this.uid,
      nama: nama ?? this.nama,
      nidnNip: nidnNip ?? this.nidnNip,
      email: email ?? this.email,
      role: role ?? this.role,
      jurusan: jurusan ?? this.jurusan,
      statusAkun: statusAkun ?? this.statusAkun,
      consentBiometrikAt: consentBiometrikAt ?? this.consentBiometrikAt,
      faceId: faceId ?? this.faceId,
      faceRegisteredAt: faceRegisteredAt ?? this.faceRegisteredAt,
      deviceId: deviceId ?? this.deviceId,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
