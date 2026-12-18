import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/constants/app_constants.dart';

class IzinModel {
  final String id;
  final String userId;
  final String namaUser;
  final String jenis; // 'izin' | 'sakit' | 'dinas_luar'
  final Timestamp tanggalMulai;
  final Timestamp tanggalSelesai;
  final String alasan;
  final String? lampiranUrl;
  final String status; // 'menunggu' | 'disetujui' | 'ditolak'
  final String? diputuskanOleh;
  final String? catatanAdmin;
  final Timestamp? diputuskanAt;
  final Timestamp createdAt;

  const IzinModel({
    required this.id,
    required this.userId,
    required this.namaUser,
    required this.jenis,
    required this.tanggalMulai,
    required this.tanggalSelesai,
    required this.alasan,
    this.lampiranUrl,
    this.status = AppConstants.izinMenunggu,
    this.diputuskanOleh,
    this.catatanAdmin,
    this.diputuskanAt,
    required this.createdAt,
  });

  bool get isMenunggu => status == AppConstants.izinMenunggu;
  bool get isDisetujui => status == AppConstants.izinDisetujui;
  bool get isDitolak => status == AppConstants.izinDitolak;

  factory IzinModel.fromFirestore(DocumentSnapshot<Map<String, dynamic>> snapshot) {
    final data = snapshot.data() ?? {};
    return IzinModel(
      id: snapshot.id,
      userId: data['user_id'] as String? ?? '',
      namaUser: data['nama_user'] as String? ?? '',
      jenis: data['jenis'] as String? ?? AppConstants.leaveTypeIzin,
      tanggalMulai: data['tanggal_mulai'] as Timestamp? ?? Timestamp.now(),
      tanggalSelesai: data['tanggal_selesai'] as Timestamp? ?? Timestamp.now(),
      alasan: data['alasan'] as String? ?? '',
      lampiranUrl: data['lampiran_url'] as String?,
      status: data['status'] as String? ?? AppConstants.izinMenunggu,
      diputuskanOleh: data['diputuskan_oleh'] as String?,
      catatanAdmin: data['catatan_admin'] as String?,
      diputuskanAt: data['diputuskan_at'] as Timestamp?,
      createdAt: data['created_at'] as Timestamp? ?? Timestamp.now(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'user_id': userId,
      'nama_user': namaUser,
      'jenis': jenis,
      'tanggal_mulai': tanggalMulai,
      'tanggal_selesai': tanggalSelesai,
      'alasan': alasan,
      'lampiran_url': lampiranUrl,
      'status': status,
      'diputuskan_oleh': diputuskanOleh,
      'catatan_admin': catatanAdmin,
      'diputuskan_at': diputuskanAt,
      'created_at': createdAt,
    };
  }

  IzinModel copyWith({
    String? id,
    String? userId,
    String? namaUser,
    String? jenis,
    Timestamp? tanggalMulai,
    Timestamp? tanggalSelesai,
    String? alasan,
    String? lampiranUrl,
    String? status,
    String? diputuskanOleh,
    String? catatanAdmin,
    Timestamp? diputuskanAt,
    Timestamp? createdAt,
  }) {
    return IzinModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      namaUser: namaUser ?? this.namaUser,
      jenis: jenis ?? this.jenis,
      tanggalMulai: tanggalMulai ?? this.tanggalMulai,
      tanggalSelesai: tanggalSelesai ?? this.tanggalSelesai,
      alasan: alasan ?? this.alasan,
      lampiranUrl: lampiranUrl ?? this.lampiranUrl,
      status: status ?? this.status,
      diputuskanOleh: diputuskanOleh ?? this.diputuskanOleh,
      catatanAdmin: catatanAdmin ?? this.catatanAdmin,
      diputuskanAt: diputuskanAt ?? this.diputuskanAt,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
